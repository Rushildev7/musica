from __future__ import annotations

import asyncio
import logging
import time
from typing import Any, Optional

import yt_dlp

from .models import QualityPreset, StreamInfo

logger = logging.getLogger("musica.stream")


_QUALITY_FORMAT_MAP: dict[QualityPreset, str] = {
    "adaptive": "bestaudio[ext=m4a]/bestaudio[acodec=opus]/bestaudio",
    "low": "bestaudio[ext=m4a][abr<=96]/bestaudio[abr<=96]/bestaudio[ext=m4a]/bestaudio",
    "medium": "bestaudio[ext=m4a][abr<=160]/bestaudio[abr<=160]/bestaudio[ext=m4a]/bestaudio",
    "high": "bestaudio[ext=m4a]/bestaudio[acodec=opus]/bestaudio",
}


class StreamResolver:
    """Resolves playable audio-only streams for YouTube Music video IDs with TTL caching."""

    def __init__(self, ttl_seconds: int = 1800) -> None:
        self._ttl_seconds = ttl_seconds
        self._cache: dict[tuple[str, QualityPreset], StreamInfo] = {}
        self._lock = asyncio.Lock()

    def _extract_sync(
        self,
        video_id: str,
        quality: QualityPreset,
        cookie_header: Optional[str] = None,
    ) -> dict[str, Any]:
        fmt = _QUALITY_FORMAT_MAP.get(quality, _QUALITY_FORMAT_MAP["high"])
        url = f"https://music.youtube.com/watch?v={video_id}"

        # Try multiple YouTube player clients to avoid datacenter bot checks
        client_attempts = [
            ["android_music", "android"],
            ["ios", "ios_music"],
            ["tv_embedded"],
            ["web_music", "web"],
        ]
        last_error: Optional[Exception] = None
        for clients in client_attempts:
            ydl_opts: dict[str, Any] = {
                "format": fmt,
                "quiet": True,
                "no_warnings": True,
                "noplaylist": True,
                "skip_download": True,
                "extract_flat": False,
                "extractor_args": {"youtube": {"player_client": clients}},
            }
            if cookie_header:
                ydl_opts["http_headers"] = {"Cookie": cookie_header}
            try:
                with yt_dlp.YoutubeDL(ydl_opts) as ydl:
                    info = ydl.extract_info(url, download=False)
                    if info and info.get("url"):
                        return info
            except Exception as exc:
                last_error = exc
                logger.warning("yt-dlp client %s failed for %s: %s", clients, video_id, exc)
                continue
        raise RuntimeError(f"All yt-dlp clients failed for {video_id}: {last_error}")

    async def resolve(
        self,
        video_id: str,
        quality: QualityPreset = "high",
        base_url: str = "",
        force_refresh: bool = False,
        cookie_header: Optional[str] = None,
    ) -> StreamInfo:
        key = (video_id, quality)
        now = time.time()

        if not force_refresh and not cookie_header:
            cached = self._cache.get(key)
            if cached and cached.expires_at > now + 60:
                return cached

        async with self._lock:
            if not force_refresh and not cookie_header:
                cached = self._cache.get(key)
                if cached and cached.expires_at > now + 60:
                    return cached

            info = await asyncio.to_thread(
                self._extract_sync, video_id, quality, cookie_header
            )
            stream_url: Optional[str] = info.get("url")
            if not stream_url:
                raise RuntimeError(f"Could not resolve audio stream URL for {video_id}")

            ext = info.get("ext") or "m4a"
            mime_map = {
                "m4a": "audio/mp4",
                "mp4": "audio/mp4",
                "webm": "audio/webm",
                "opus": "audio/ogg; codecs=opus",
                "ogg": "audio/ogg",
                "mp3": "audio/mpeg",
            }
            mime_type = mime_map.get(ext, "audio/mp4")
            abr = info.get("abr")
            bitrate_kbps = int(abr) if abr else None
            expires_at = now + self._ttl_seconds

            proxy_base = base_url.rstrip("/")
            proxy_url = f"{proxy_base}/api/stream/{video_id}/proxy?quality={quality}"

            resolved = StreamInfo(
                video_id=video_id,
                url=stream_url,
                proxy_url=proxy_url,
                mime_type=mime_type,
                ext=ext,
                bitrate_kbps=bitrate_kbps,
                duration_seconds=info.get("duration"),
                expires_at=expires_at,
                title=info.get("title"),
                artist=info.get("artist") or info.get("uploader"),
                thumbnail_url=info.get("thumbnail"),
            )
            self._cache[key] = resolved
            return resolved
