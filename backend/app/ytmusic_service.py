from __future__ import annotations

import logging
import re
import time
from typing import Any, Optional

from ytmusicapi import YTMusic

from .models import (
    AlbumDetail,
    AlbumRef,
    AlbumSummary,
    ArtistDetail,
    ArtistRef,
    ArtistSearchItem,
    HomeResponse,
    HomeShelf,
    LyricsLine,
    LyricsResponse,
    PlaylistDetail,
    PlaylistSummary,
    QueueResponse,
    SearchResponse,
    Track,
)

logger = logging.getLogger("musica.ytmusic")


def _parse_duration_to_seconds(duration_text: Optional[str]) -> Optional[int]:
    if not duration_text:
        return None
    parts = duration_text.strip().split(":")
    try:
        nums = [int(p) for p in parts]
    except ValueError:
        return None
    if len(nums) == 2:
        return nums[0] * 60 + nums[1]
    if len(nums) == 3:
        return nums[0] * 3600 + nums[1] * 60 + nums[2]
    return None


def _pick_best_thumbnail(thumbnails: Optional[list[dict[str, Any]]]) -> Optional[str]:
    if not thumbnails:
        return None
    best = max(thumbnails, key=lambda t: (t.get("width") or 0) * (t.get("height") or 0))
    url: Optional[str] = best.get("url")
    if not url:
        return None
    # Upscale Googleusercontent artwork URLs (lh3.*, yt3.*, ggpht) for crisp blurred backdrops
    if "googleusercontent.com" in url or "yt3.ggpht.com" in url:
        url = re.sub(r"=w\d+-h\d+", "=w720-h720", url)
    return url


def _normalize_track(raw: dict[str, Any], fallback_type: str = "song") -> Optional[Track]:
    video_id = raw.get("videoId")
    if not video_id:
        return None

    title = raw.get("title") or "Untitled"

    artists: list[ArtistRef] = []
    for a in raw.get("artists") or []:
        if isinstance(a, dict) and a.get("name"):
            artists.append(ArtistRef(id=a.get("id"), name=a["name"]))
    if not artists and isinstance(raw.get("author"), str):
        artists.append(ArtistRef(name=raw["author"]))

    album_raw = raw.get("album")
    album = None
    if isinstance(album_raw, dict) and album_raw.get("name"):
        album = AlbumRef(id=album_raw.get("id"), name=album_raw["name"])
    elif isinstance(album_raw, str) and album_raw:
        album = AlbumRef(name=album_raw)

    duration_text = raw.get("duration") or raw.get("length")
    duration_seconds = raw.get("duration_seconds")
    if duration_seconds is None:
        duration_seconds = _parse_duration_to_seconds(duration_text)

    thumbnails = raw.get("thumbnails") or raw.get("thumbnail")
    if isinstance(thumbnails, dict):
        thumbnails = thumbnails.get("thumbnails")

    return Track(
        video_id=video_id,
        title=title,
        artists=artists,
        album=album,
        duration_seconds=duration_seconds,
        duration_text=duration_text,
        thumbnail_url=_pick_best_thumbnail(thumbnails),
        is_explicit=bool(raw.get("isExplicit", False)),
        result_type=raw.get("resultType") or fallback_type,
    )


class YTMusicService:
    def __init__(self) -> None:
        self._client = YTMusic()
        self._home_cache: tuple[float, HomeResponse] | None = None
        self._home_ttl_seconds = 600

    def search(self, query: str, search_filter: str = "songs", limit: int = 25) -> SearchResponse:
        valid_filters = {"songs", "videos", "albums", "artists"}
        effective_filter = search_filter if search_filter in valid_filters else "songs"

        # ytmusicapi returns playable videoIds directly for songs and videos.
        api_filter = effective_filter if effective_filter in {"songs", "videos"} else "songs"
        raw_results = self._client.search(query, filter=api_filter, limit=limit)
        tracks: list[Track] = []
        for item in raw_results:
            t = _normalize_track(item, fallback_type=effective_filter.rstrip("s"))
            if t is not None:
                tracks.append(t)
            if len(tracks) >= limit:
                break

        return SearchResponse(query=query, filter=effective_filter, results=tracks)

    def get_home(self, force_refresh: bool = False, mood: Optional[str] = None) -> HomeResponse:
        mood_key = (mood or "").strip().lower()
        if mood_key and mood_key != "all":
            mood_queries: dict[str, list[tuple[str, str]]] = {
                "relax": [
                    ("Unwind & relax", "relaxing acoustic songs"),
                    ("Soft vibes", "calm indie chill music"),
                    ("Peaceful instrumental", "peaceful piano ambient music"),
                ],
                "sleep": [
                    ("Deep sleep", "sleep ambient music calm"),
                    ("Midnight lullabies", "soft night songs sleep"),
                    ("Rainy night lofi", "sleep lofi beats"),
                ],
                "energize": [
                    ("High energy hits", "upbeat energetic pop hip hop"),
                    ("Power workout", "workout hype songs"),
                    ("Feel good bangers", "party dance hits"),
                ],
                "focus": [
                    ("Deep focus", "focus instrumental beats study"),
                    ("Lo-fi flow", "lofi hip hop study beats"),
                    ("Minimal electronics", "ambient electronic focus music"),
                ],
                "chill": [
                    ("Chillout mix", "chill r&b indie vibes"),
                    ("Late night drive", "late night drive music"),
                    ("Sunset grooves", "mellow sunset chill songs"),
                ],
                "workout": [
                    ("Beast mode", "gym workout phonk hip hop"),
                    ("Cardio tempo", "fast tempo workout edm"),
                    ("Run the track", "running motivation songs"),
                ],
            }
            shelves: list[HomeShelf] = []
            for shelf_title, q in mood_queries.get(mood_key, [(mood.title(), f"{mood_key} music")]):
                try:
                    res = self.search(q, search_filter="songs", limit=14)
                    if res.results:
                        shelves.append(HomeShelf(title=shelf_title, items=res.results))
                except Exception as exc:
                    logger.warning("Mood shelf '%s' failed: %s", shelf_title, exc)
            return HomeResponse(shelves=shelves)

        now = time.time()
        if (
            not force_refresh
            and self._home_cache is not None
            and now - self._home_cache[0] < self._home_ttl_seconds
        ):
            return self._home_cache[1]

        shelves: list[HomeShelf] = []
        try:
            raw_home = self._client.get_home(limit=8)
            for section in raw_home:
                title = section.get("title") or "Recommended"
                items: list[Track] = []
                for content in section.get("contents") or []:
                    track = _normalize_track(content)
                    if track is not None:
                        items.append(track)
                if items:
                    shelves.append(HomeShelf(title=title, items=items))
        except Exception as exc:
            logger.warning("get_home failed, falling back to search shelves: %s", exc)

        # Ensure home screen feels full with playable tracks even if YT regional home has mostly playlists
        if len(shelves) < 3:
            fallback_queries = [
                ("Quick picks", "popular songs"),
                ("Trending now", "top hits music"),
                ("Late night chill", "lofi chill beats"),
            ]
            existing_titles = {s.title.lower() for s in shelves}
            for shelf_title, q in fallback_queries:
                if len(shelves) >= 4:
                    break
                if shelf_title.lower() in existing_titles:
                    continue
                try:
                    res = self.search(q, search_filter="songs", limit=12)
                    if res.results:
                        shelves.append(HomeShelf(title=shelf_title, items=res.results))
                except Exception as exc:
                    logger.warning("Fallback shelf '%s' failed: %s", shelf_title, exc)

        response = HomeResponse(shelves=shelves)
        self._home_cache = (now, response)
        return response

    def get_watch_queue(self, video_id: str, limit: int = 20) -> QueueResponse:
        playlist = self._client.get_watch_playlist(videoId=video_id, limit=limit)
        tracks: list[Track] = []
        for item in playlist.get("tracks") or []:
            track = _normalize_track(item)
            if track is not None and track.video_id != video_id:
                tracks.append(track)
        return QueueResponse(seed_video_id=video_id, tracks=tracks)

    def get_lyrics(self, video_id: str) -> LyricsResponse:
        playlist = self._client.get_watch_playlist(videoId=video_id, limit=1)
        lyrics_id = playlist.get("lyrics")
        if not lyrics_id:
            return LyricsResponse(video_id=video_id, has_lyrics=False)

        raw = self._client.get_lyrics(lyrics_id, timestamps=True)
        if not raw:
            return LyricsResponse(video_id=video_id, has_lyrics=False)

        source = raw.get("source")
        has_timestamps = bool(raw.get("hasTimestamps"))
        lyrics_data = raw.get("lyrics")

        if has_timestamps and isinstance(lyrics_data, list):
            lines: list[LyricsLine] = []
            plain_parts: list[str] = []
            for line in lyrics_data:
                if hasattr(line, "text"):
                    text = line.text
                    start_ms = getattr(line, "start_time", None)
                elif isinstance(line, dict):
                    text = line.get("text", "")
                    start_ms = line.get("start_time")
                else:
                    continue
                if text:
                    lines.append(LyricsLine(text=text, time_ms=start_ms))
                    plain_parts.append(text)
            if lines:
                return LyricsResponse(
                    video_id=video_id,
                    has_lyrics=True,
                    is_synced=True,
                    source=source,
                    plain_text="\n".join(plain_parts),
                    lines=lines,
                )

        if isinstance(lyrics_data, str) and lyrics_data.strip():
            lines = [
                LyricsLine(text=line)
                for line in lyrics_data.splitlines()
                if line.strip() != ""
            ]
            return LyricsResponse(
                video_id=video_id,
                has_lyrics=True,
                is_synced=False,
                source=source,
                plain_text=lyrics_data,
                lines=lines,
            )

        return LyricsResponse(video_id=video_id, has_lyrics=False)

    def get_album(self, browse_id: str) -> AlbumDetail:
        raw = self._client.get_album(browse_id)
        artists = [
            ArtistRef(id=a.get("id"), name=a["name"])
            for a in (raw.get("artists") or [])
            if isinstance(a, dict) and a.get("name")
        ]
        thumb = _pick_best_thumbnail(raw.get("thumbnails"))
        tracks: list[Track] = []
        for item in raw.get("tracks") or []:
            t = _normalize_track(item)
            if t is not None:
                if not t.thumbnail_url:
                    t.thumbnail_url = thumb
                tracks.append(t)

        return AlbumDetail(
            id=browse_id,
            title=raw.get("title") or "Album",
            artists=artists,
            year=str(raw.get("year")) if raw.get("year") else None,
            thumbnail_url=thumb,
            track_count=len(tracks),
            tracks=tracks,
        )

    def _make_client(self, cookie_header: Optional[str] = None) -> YTMusic:
        if cookie_header and cookie_header.strip():
            # Build a per-request authenticated YTMusic client using user's cookie
            headers = {
                "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36",
                "Accept": "*/*",
                "Accept-Language": "en-US,en;q=0.9",
                "Content-Type": "application/json",
                "Origin": "https://music.youtube.com",
                "Cookie": cookie_header.strip(),
            }
            return YTMusic(auth=headers)
        return self._client

    def search_artists(self, query: str, limit: int = 20) -> list[ArtistSearchItem]:
        raw = self._client.search(query, filter="artists", limit=limit)
        items: list[ArtistSearchItem] = []
        seen: set[str] = set()
        for entry in raw:
            browse_id = entry.get("browseId")
            if not browse_id or browse_id in seen:
                continue
            seen.add(browse_id)
            name = entry.get("artist") or entry.get("title") or "Artist"
            items.append(
                ArtistSearchItem(
                    id=browse_id,
                    name=name,
                    subscribers=entry.get("subscribers"),
                    thumbnail_url=_pick_best_thumbnail(entry.get("thumbnails")),
                )
            )
            if len(items) >= limit:
                break
        return items

    def get_user_playlists(self, cookie_header: str, limit: int = 50) -> list[PlaylistSummary]:
        client = self._make_client(cookie_header)
        raw = client.get_library_playlists(limit=limit)
        out: list[PlaylistSummary] = []
        for p in raw or []:
            pid = p.get("playlistId")
            if not pid:
                continue
            out.append(
                PlaylistSummary(
                    id=pid,
                    title=p.get("title") or "Playlist",
                    count=str(p.get("count")) if p.get("count") is not None else None,
                    thumbnail_url=_pick_best_thumbnail(p.get("thumbnails")),
                )
            )
        return out

    def get_user_liked_songs(self, cookie_header: str, limit: int = 100) -> list[Track]:
        client = self._make_client(cookie_header)
        raw = client.get_liked_songs(limit=limit)
        tracks: list[Track] = []
        for item in (raw.get("tracks") or []):
            t = _normalize_track(item)
            if t is not None:
                tracks.append(t)
        return tracks

    def get_artist(self, browse_id: str) -> ArtistDetail:
        raw = self._client.get_artist(browse_id)
        thumb = _pick_best_thumbnail(raw.get("thumbnails"))
        top_tracks: list[Track] = []
        songs_section = raw.get("songs") or {}
        for item in (songs_section.get("results") or []):
            t = _normalize_track(item)
            if t is not None:
                if not t.thumbnail_url:
                    t.thumbnail_url = thumb
                top_tracks.append(t)

        def _parse_releases(section_key: str) -> list[AlbumSummary]:
            out: list[AlbumSummary] = []
            sec = raw.get(section_key) or {}
            for a in (sec.get("results") or []):
                aid = a.get("browseId")
                if not aid:
                    continue
                out.append(
                    AlbumSummary(
                        id=aid,
                        title=a.get("title") or "Release",
                        year=str(a.get("year")) if a.get("year") else None,
                        thumbnail_url=_pick_best_thumbnail(a.get("thumbnails")),
                    )
                )
            return out

        videos: list[Track] = []
        videos_section = raw.get("videos") or {}
        for item in (videos_section.get("results") or []):
            t = _normalize_track(item, fallback_type="video")
            if t is not None:
                videos.append(t)

        related_artists: list[ArtistSearchItem] = []
        related_section = raw.get("related") or {}
        for r in (related_section.get("results") or []):
            rid = r.get("browseId")
            if not rid:
                continue
            related_artists.append(
                ArtistSearchItem(
                    id=rid,
                    name=r.get("title") or r.get("artist") or "Artist",
                    subscribers=r.get("subscribers"),
                    thumbnail_url=_pick_best_thumbnail(r.get("thumbnails")),
                )
            )

        return ArtistDetail(
            id=browse_id,
            name=raw.get("name") or "Artist",
            thumbnail_url=thumb,
            subscribers=raw.get("subscribers"),
            views=raw.get("views"),
            monthly_listeners=raw.get("monthlyListeners"),
            description=raw.get("description"),
            top_tracks=top_tracks,
            singles=_parse_releases("singles"),
            albums=_parse_releases("albums"),
            videos=videos,
            related_artists=related_artists,
        )

    def get_playlist(self, playlist_id: str, limit: int = 100) -> PlaylistDetail:
        raw = self._client.get_playlist(playlist_id, limit=limit)
        thumb = _pick_best_thumbnail(raw.get("thumbnails"))
        author_raw = raw.get("author")
        author = author_raw.get("name") if isinstance(author_raw, dict) else (str(author_raw) if author_raw else None)
        tracks: list[Track] = []
        for item in raw.get("tracks") or []:
            t = _normalize_track(item)
            if t is not None:
                if not t.thumbnail_url:
                    t.thumbnail_url = thumb
                tracks.append(t)
        return PlaylistDetail(
            id=playlist_id,
            title=raw.get("title") or "Imported Playlist",
            author=author,
            thumbnail_url=thumb,
            track_count=len(tracks),
            tracks=tracks,
        )

    def tune_radio(
        self,
        mood: str = "balanced",
        energy: float = 0.5,
        familiarity: float = 0.5,
        language: str = "any",
        seed_query: Optional[str] = None,
        limit: int = 20,
    ) -> QueueResponse:
        parts: list[str] = []
        if seed_query and seed_query.strip():
            parts.append(seed_query.strip())
        if language and language.lower() != "any":
            parts.append(language.strip())
        if mood and mood.lower() != "balanced":
            parts.append(mood.strip())

        if energy >= 0.72:
            parts.append("upbeat high energy hype")
        elif energy <= 0.32:
            parts.append("calm soft ambient slow")

        if familiarity >= 0.7:
            parts.append("top hits popular")
        elif familiarity <= 0.3:
            parts.append("underrated indie deep cuts")

        query = " ".join(parts).strip() or "popular music mix"
        res = self.search(query, search_filter="songs", limit=limit)

        seen: set[str] = set()
        tracks: list[Track] = []
        for t in res.results:
            if t.video_id not in seen:
                seen.add(t.video_id)
                tracks.append(t)

        return QueueResponse(seed_video_id=f"tuned:{query}", tracks=tracks)

    def resolve_lines_to_playlist(self, name: str, lines: list[str]) -> PlaylistDetail:
        tracks: list[Track] = []
        seen: set[str] = set()
        for raw_line in lines[:60]:
            cleaned = raw_line.strip().strip('"')
            if not cleaned:
                continue
            # Skip CSV header row if present
            low = cleaned.lower()
            if low.startswith("title,") or low.startswith("track name,") or low.startswith("song,"):
                continue
            # Convert CSV commas into spaces for clean YT Music search
            query = re.sub(r"\s*,\s*", " ", cleaned)[:100]
            try:
                res = self.search(query, search_filter="songs", limit=1)
                if res.results:
                    t = res.results[0]
                    if t.video_id not in seen:
                        seen.add(t.video_id)
                        tracks.append(t)
            except Exception as exc:
                logger.warning("Failed to resolve line '%s': %s", query, exc)

        thumb = tracks[0].thumbnail_url if tracks else None
        return PlaylistDetail(
            id=f"csv_{int(time.time())}",
            title=name.strip() or "Imported Playlist",
            author="Imported from CSV",
            thumbnail_url=thumb,
            track_count=len(tracks),
            tracks=tracks,
        )
