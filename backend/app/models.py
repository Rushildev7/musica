from __future__ import annotations

from typing import Literal, Optional

from pydantic import BaseModel, Field


class ArtistRef(BaseModel):
    id: Optional[str] = None
    name: str


class AlbumRef(BaseModel):
    id: Optional[str] = None
    name: str


class Track(BaseModel):
    video_id: str
    title: str
    artists: list[ArtistRef] = Field(default_factory=list)
    album: Optional[AlbumRef] = None
    duration_seconds: Optional[int] = None
    duration_text: Optional[str] = None
    thumbnail_url: Optional[str] = None
    is_explicit: bool = False
    result_type: str = "song"

    @property
    def artist_display(self) -> str:
        if not self.artists:
            return "Unknown Artist"
        return ", ".join(a.name for a in self.artists if a.name)


class HomeShelf(BaseModel):
    title: str
    items: list[Track] = Field(default_factory=list)


class HomeResponse(BaseModel):
    shelves: list[HomeShelf] = Field(default_factory=list)


class SearchResponse(BaseModel):
    query: str
    filter: str
    results: list[Track] = Field(default_factory=list)


class LyricsLine(BaseModel):
    text: str
    time_ms: Optional[int] = None


class LyricsResponse(BaseModel):
    video_id: str
    has_lyrics: bool
    is_synced: bool = False
    source: Optional[str] = None
    plain_text: Optional[str] = None
    lines: list[LyricsLine] = Field(default_factory=list)


class StreamInfo(BaseModel):
    video_id: str
    url: str
    proxy_url: str
    mime_type: str
    ext: str
    bitrate_kbps: Optional[int] = None
    duration_seconds: Optional[int] = None
    expires_at: float
    title: Optional[str] = None
    artist: Optional[str] = None
    thumbnail_url: Optional[str] = None


class QueueResponse(BaseModel):
    seed_video_id: str
    tracks: list[Track] = Field(default_factory=list)


class AlbumDetail(BaseModel):
    id: str
    title: str
    artists: list[ArtistRef] = Field(default_factory=list)
    year: Optional[str] = None
    thumbnail_url: Optional[str] = None
    track_count: int = 0
    tracks: list[Track] = Field(default_factory=list)


class ArtistSearchItem(BaseModel):
    id: str
    name: str
    subscribers: Optional[str] = None
    thumbnail_url: Optional[str] = None


class ArtistDetail(BaseModel):
    id: str
    name: str
    thumbnail_url: Optional[str] = None
    subscribers: Optional[str] = None
    views: Optional[str] = None
    monthly_listeners: Optional[str] = None
    description: Optional[str] = None
    top_tracks: list[Track] = Field(default_factory=list)
    singles: list["AlbumSummary"] = Field(default_factory=list)
    albums: list["AlbumSummary"] = Field(default_factory=list)
    videos: list[Track] = Field(default_factory=list)
    related_artists: list[ArtistSearchItem] = Field(default_factory=list)


class AlbumSummary(BaseModel):
    id: str
    title: str
    year: Optional[str] = None
    thumbnail_url: Optional[str] = None


class PlaylistSummary(BaseModel):
    id: str
    title: str
    count: Optional[str] = None
    thumbnail_url: Optional[str] = None


class PlaylistDetail(BaseModel):
    id: str
    title: str
    author: Optional[str] = None
    thumbnail_url: Optional[str] = None
    track_count: int = 0
    tracks: list[Track] = Field(default_factory=list)


class RadioTuneRequest(BaseModel):
    mood: str = "balanced"
    energy: float = Field(0.5, ge=0.0, le=1.0)
    familiarity: float = Field(0.5, ge=0.0, le=1.0)
    language: str = "any"
    seed_query: Optional[str] = None
    limit: int = Field(20, ge=5, le=40)


class ResolveLinesRequest(BaseModel):
    name: str = "Imported Playlist"
    lines: list[str] = Field(default_factory=list)


class TranslateLyricsRequest(BaseModel):
    lines: list[str] = Field(default_factory=list)
    target_lang: str = "en"


class TranslateLyricsResponse(BaseModel):
    target_lang: str
    translated_lines: list[str] = Field(default_factory=list)
    romanized_lines: list[str] = Field(default_factory=list)


QualityPreset = Literal["adaptive", "low", "medium", "high"]
