from __future__ import annotations

import logging
import os
from typing import AsyncIterator

import httpx
from fastapi import FastAPI, Header, HTTPException, Query, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import StreamingResponse

from .models import (
    AlbumDetail,
    ArtistDetail,
    ArtistSearchItem,
    HomeResponse,
    LyricsResponse,
    PlaylistDetail,
    PlaylistSummary,
    QualityPreset,
    QueueResponse,
    RadioTuneRequest,
    ResolveLinesRequest,
    SearchResponse,
    StreamInfo,
    Track,
    TranslateLyricsRequest,
    TranslateLyricsResponse,
)
from .stream_resolver import StreamResolver
from .ytmusic_service import YTMusicService

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger("musica.api")

app = FastAPI(
    title="Musica Companion API",
    description="Companion backend proxy for Musica (Android & iOS) wrapping YouTube Music search, metadata, lyrics, and audio stream resolution.",
    version="0.1.0",
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

ytmusic = YTMusicService()
streams = StreamResolver(ttl_seconds=1800)


@app.get("/api/health")
async def health() -> dict[str, str]:
    return {"status": "ok", "service": "musica-backend", "version": "0.1.0"}


@app.get("/api/config")
async def get_client_config() -> dict[str, object]:
    """Remote playback configuration so InnerTube client versions & chunking
    can be updated on Render without rebuilding or reinstalling the APK."""
    # YouTube googlevideo.com rejects Range chunks > 1024 KB with 403 Forbidden
    chunk_kb = int(os.getenv("MUSICA_CHUNK_KB", "768"))
    return {
        "version": 1,
        "chunk_size_bytes": max(256, min(chunk_kb, 1024)) * 1024,
        "innertube_clients": [
            {
                "name": os.getenv("MUSICA_PRIMARY_CLIENT", "VISIONOS"),
                "version": os.getenv("MUSICA_PRIMARY_CLIENT_VERSION", "1.02"),
                "user_agent": os.getenv(
                    "MUSICA_PRIMARY_UA",
                    "Mozilla/5.0 (Macintosh; Intel Mac OS X 15_7_3) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 Safari/605.1.15",
                ),
                "client_id": "101",
                "origin": "https://www.youtube.com",
                "device_make": "Apple",
                "device_model": "RealityDevice17,1",
                "os_name": "visionOS",
                "os_version": "26.5.23O471",
                "send_playback_context": True,
            },
            {
                "name": os.getenv("MUSICA_SECONDARY_CLIENT", "IOS"),
                "version": os.getenv("MUSICA_SECONDARY_CLIENT_VERSION", "20.10.4"),
                "user_agent": os.getenv(
                    "MUSICA_SECONDARY_UA",
                    "com.google.ios.youtube/20.10.4 (iPhone16,2; U; CPU iOS 18_3_2 like Mac OS X;)",
                ),
            },
            {
                "name": os.getenv("MUSICA_TERTIARY_CLIENT", "ANDROID"),
                "version": os.getenv("MUSICA_TERTIARY_CLIENT_VERSION", "20.10.38"),
                "user_agent": os.getenv(
                    "MUSICA_TERTIARY_UA",
                    "com.google.android.youtube/20.10.38 (Linux; U; Android 14; en_US; Pixel 8) gzip",
                ),
            },
        ],
        "piped_instances": [
            "https://api.piped.private.coffee",
            "https://pipedapi.kavin.rocks",
            "https://pipedapi.tokhmi.xyz",
        ],
    }


@app.get("/api/home", response_model=HomeResponse)
async def get_home(refresh: bool = False, mood: str | None = None) -> HomeResponse:
    try:
        return ytmusic.get_home(force_refresh=refresh, mood=mood)
    except Exception as exc:
        logger.exception("Failed to load home shelves")
        raise HTTPException(status_code=502, detail=f"Home fetch failed: {exc}") from exc


@app.get("/api/search", response_model=SearchResponse)
async def search(
    q: str = Query(..., min_length=1, max_length=120),
    filter: str = Query("songs"),
    limit: int = Query(25, ge=1, le=50),
) -> SearchResponse:
    try:
        return ytmusic.search(q.strip(), search_filter=filter, limit=limit)
    except Exception as exc:
        logger.exception("Search failed for query=%s", q)
        raise HTTPException(status_code=502, detail=f"Search failed: {exc}") from exc


@app.get("/api/watch/{video_id}", response_model=QueueResponse)
async def get_watch_queue(video_id: str, limit: int = Query(20, ge=1, le=50)) -> QueueResponse:
    try:
        return ytmusic.get_watch_queue(video_id, limit=limit)
    except Exception as exc:
        logger.exception("Watch queue failed for video_id=%s", video_id)
        raise HTTPException(status_code=502, detail=f"Queue fetch failed: {exc}") from exc


@app.get("/api/lyrics/{video_id}", response_model=LyricsResponse)
async def get_lyrics(video_id: str) -> LyricsResponse:
    try:
        return ytmusic.get_lyrics(video_id)
    except Exception as exc:
        logger.exception("Lyrics failed for video_id=%s", video_id)
        raise HTTPException(status_code=502, detail=f"Lyrics fetch failed: {exc}") from exc


@app.get("/api/album/{browse_id}", response_model=AlbumDetail)
async def get_album(browse_id: str) -> AlbumDetail:
    try:
        return ytmusic.get_album(browse_id)
    except Exception as exc:
        logger.exception("Album failed for browse_id=%s", browse_id)
        raise HTTPException(status_code=502, detail=f"Album fetch failed: {exc}") from exc


@app.get("/api/search/artists", response_model=list[ArtistSearchItem])
async def search_artists(
    q: str = Query(..., min_length=1, max_length=120),
    limit: int = Query(20, ge=1, le=40),
) -> list[ArtistSearchItem]:
    try:
        return ytmusic.search_artists(q.strip(), limit=limit)
    except Exception as exc:
        logger.exception("Artist search failed for query=%s", q)
        raise HTTPException(status_code=502, detail=f"Artist search failed: {exc}") from exc


@app.get("/api/me/playlists", response_model=list[PlaylistSummary])
async def get_my_playlists(
    x_ytmusic_cookie: str | None = Header(default=None),
) -> list[PlaylistSummary]:
    if not x_ytmusic_cookie or not x_ytmusic_cookie.strip():
        raise HTTPException(status_code=401, detail="Missing X-YTMusic-Cookie header")
    try:
        return ytmusic.get_user_playlists(x_ytmusic_cookie)
    except Exception as exc:
        logger.exception("Failed to load user playlists")
        raise HTTPException(status_code=401, detail=f"Auth or playlist fetch failed: {exc}") from exc


@app.get("/api/me/liked", response_model=list[Track])
async def get_my_liked(
    x_ytmusic_cookie: str | None = Header(default=None),
    limit: int = Query(100, ge=1, le=200),
) -> list[Track]:
    if not x_ytmusic_cookie or not x_ytmusic_cookie.strip():
        raise HTTPException(status_code=401, detail="Missing X-YTMusic-Cookie header")
    try:
        return ytmusic.get_user_liked_songs(x_ytmusic_cookie, limit=limit)
    except Exception as exc:
        logger.exception("Failed to load user liked songs")
        raise HTTPException(status_code=401, detail=f"Auth or liked fetch failed: {exc}") from exc


@app.get("/api/artist/{browse_id}", response_model=ArtistDetail)
async def get_artist(browse_id: str) -> ArtistDetail:
    try:
        return ytmusic.get_artist(browse_id)
    except Exception as exc:
        logger.exception("Artist failed for browse_id=%s", browse_id)
        raise HTTPException(status_code=502, detail=f"Artist fetch failed: {exc}") from exc


@app.get("/api/playlist/{playlist_id}", response_model=PlaylistDetail)
async def get_playlist(playlist_id: str, limit: int = Query(100, ge=1, le=200)) -> PlaylistDetail:
    try:
        return ytmusic.get_playlist(playlist_id, limit=limit)
    except Exception as exc:
        logger.exception("Playlist failed for playlist_id=%s", playlist_id)
        raise HTTPException(status_code=502, detail=f"Playlist fetch failed: {exc}") from exc


@app.post("/api/radio/tune", response_model=QueueResponse)
async def tune_radio(payload: RadioTuneRequest) -> QueueResponse:
    try:
        return ytmusic.tune_radio(
            mood=payload.mood,
            energy=payload.energy,
            familiarity=payload.familiarity,
            language=payload.language,
            seed_query=payload.seed_query,
            limit=payload.limit,
        )
    except Exception as exc:
        logger.exception("Radio tune failed")
        raise HTTPException(status_code=502, detail=f"Radio tune failed: {exc}") from exc


@app.post("/api/playlist/resolve-lines", response_model=PlaylistDetail)
async def resolve_playlist_lines(payload: ResolveLinesRequest) -> PlaylistDetail:
    try:
        return ytmusic.resolve_lines_to_playlist(payload.name, payload.lines)
    except Exception as exc:
        logger.exception("Playlist resolve-lines failed")
        raise HTTPException(status_code=502, detail=f"Resolve failed: {exc}") from exc


@app.post("/api/lyrics/translate", response_model=TranslateLyricsResponse)
async def translate_lyrics(payload: TranslateLyricsRequest) -> TranslateLyricsResponse:
    if not payload.lines:
        return TranslateLyricsResponse(target_lang=payload.target_lang)

    joined = "\n".join(payload.lines[:120])
    try:
        async with httpx.AsyncClient(timeout=12.0) as client:
            resp = await client.get(
                "https://translate.googleapis.com/translate_a/single",
                params={
                    "client": "gtx",
                    "sl": "auto",
                    "tl": payload.target_lang,
                    "dt": ["t", "rm"],
                    "q": joined,
                },
            )
            if resp.status_code != 200:
                return TranslateLyricsResponse(
                    target_lang=payload.target_lang,
                    translated_lines=payload.lines,
                )
            data = resp.json()
            segments = data[0] if isinstance(data, list) and data else []
            translated_chunks: list[str] = []
            roman_chunks: list[str] = []
            for seg in segments:
                if not isinstance(seg, list):
                    continue
                if seg and seg[0]:
                    translated_chunks.append(str(seg[0]))
                if len(seg) >= 4 and seg[3]:
                    roman_chunks.append(str(seg[3]))
            translated_full = "".join(translated_chunks)
            translated_lines = translated_full.split("\n")
            romanized_full = "".join(roman_chunks)
            romanized_lines = romanized_full.split("\n") if romanized_full else []
            return TranslateLyricsResponse(
                target_lang=payload.target_lang,
                translated_lines=translated_lines,
                romanized_lines=romanized_lines,
            )
    except Exception as exc:
        logger.warning("Lyrics translation fallback: %s", exc)
        return TranslateLyricsResponse(
            target_lang=payload.target_lang,
            translated_lines=payload.lines,
        )


@app.get("/api/stream/{video_id}", response_model=StreamInfo)
async def get_stream_info(
    video_id: str,
    request: Request,
    quality: QualityPreset = Query("adaptive"),
    refresh: bool = False,
    x_ytmusic_cookie: str | None = Header(default=None),
) -> StreamInfo:
    base_url = str(request.base_url).rstrip("/")
    try:
        return await streams.resolve(
            video_id=video_id,
            quality=quality,
            base_url=base_url,
            force_refresh=refresh,
            cookie_header=x_ytmusic_cookie,
        )
    except Exception as exc:
        logger.exception("Stream resolution failed for video_id=%s", video_id)
        raise HTTPException(status_code=502, detail=f"Stream resolution failed: {exc}") from exc


@app.get("/api/stream/{video_id}/proxy")
async def proxy_audio_stream(
    video_id: str,
    request: Request,
    quality: QualityPreset = Query("adaptive"),
    x_ytmusic_cookie: str | None = Header(default=None),
) -> StreamingResponse:
    """Streams audio bytes with HTTP Range support so ExoPlayer (Android) & AVPlayer (iOS) can seek smoothly."""
    base_url = str(request.base_url).rstrip("/")
    try:
        stream_info = await streams.resolve(
            video_id=video_id,
            quality=quality,
            base_url=base_url,
            cookie_header=x_ytmusic_cookie,
        )
    except Exception as exc:
        logger.exception("Stream proxy resolution failed for video_id=%s", video_id)
        raise HTTPException(status_code=502, detail=f"Stream resolution failed: {exc}") from exc

    headers: dict[str, str] = {}
    range_header = request.headers.get("range")
    if range_header:
        headers["Range"] = range_header

    client = httpx.AsyncClient(follow_redirects=True, timeout=httpx.Timeout(30.0, read=None))
    upstream_req = client.build_request("GET", stream_info.url, headers=headers)
    upstream_resp = await client.send(upstream_req, stream=True)

    # Retry once with a fresh stream URL if upstream expired early
    if upstream_resp.status_code in (403, 410):
        await upstream_resp.aclose()
        stream_info = await streams.resolve(
            video_id=video_id,
            quality=quality,
            base_url=base_url,
            force_refresh=True,
        )
        upstream_req = client.build_request("GET", stream_info.url, headers=headers)
        upstream_resp = await client.send(upstream_req, stream=True)

    response_headers: dict[str, str] = {
        "Accept-Ranges": upstream_resp.headers.get("accept-ranges", "bytes"),
        "Cache-Control": "no-store",
    }
    for key in ("content-length", "content-range"):
        if key in upstream_resp.headers:
            response_headers[key.title()] = upstream_resp.headers[key]

    media_type = upstream_resp.headers.get("content-type", stream_info.mime_type)

    async def body_iterator() -> AsyncIterator[bytes]:
        try:
            async for chunk in upstream_resp.aiter_bytes(chunk_size=65536):
                yield chunk
        finally:
            await upstream_resp.aclose()
            await client.aclose()

    return StreamingResponse(
        body_iterator(),
        status_code=upstream_resp.status_code,
        media_type=media_type,
        headers=response_headers,
    )
