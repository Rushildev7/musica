class ArtistRef {
  final String? id;
  final String name;

  const ArtistRef({this.id, required this.name});

  factory ArtistRef.fromJson(Map<String, dynamic> json) => ArtistRef(
        id: json['id'] as String?,
        name: (json['name'] as String?) ?? 'Unknown Artist',
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
      };
}

class AlbumRef {
  final String? id;
  final String name;

  const AlbumRef({this.id, required this.name});

  factory AlbumRef.fromJson(Map<String, dynamic> json) => AlbumRef(
        id: json['id'] as String?,
        name: (json['name'] as String?) ?? '',
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
      };
}

class Track {
  final String videoId;
  final String title;
  final List<ArtistRef> artists;
  final AlbumRef? album;
  final int? durationSeconds;
  final String? durationText;
  final String? thumbnailUrl;
  final bool isExplicit;
  final String resultType;

  const Track({
    required this.videoId,
    required this.title,
    this.artists = const [],
    this.album,
    this.durationSeconds,
    this.durationText,
    this.thumbnailUrl,
    this.isExplicit = false,
    this.resultType = 'song',
  });

  String get artistDisplay {
    if (artists.isEmpty) return 'Unknown Artist';
    return artists.map((a) => a.name).where((n) => n.isNotEmpty).join(', ');
  }

  String get primaryArtistName =>
      artists.isNotEmpty && artists.first.name.isNotEmpty
          ? artists.first.name
          : 'Unknown Artist';

  String get formattedDuration {
    if (durationText != null && durationText!.isNotEmpty) return durationText!;
    final total = durationSeconds;
    if (total == null || total <= 0) return '--:--';
    final minutes = total ~/ 60;
    final seconds = total % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  factory Track.fromJson(Map<String, dynamic> json) {
    final rawArtists = (json['artists'] as List<dynamic>?) ?? const [];
    final rawAlbum = json['album'];
    return Track(
      videoId: (json['video_id'] as String?) ?? '',
      title: (json['title'] as String?) ?? 'Untitled',
      artists: rawArtists
          .whereType<Map<String, dynamic>>()
          .map(ArtistRef.fromJson)
          .toList(),
      album: rawAlbum is Map<String, dynamic> ? AlbumRef.fromJson(rawAlbum) : null,
      durationSeconds: json['duration_seconds'] as int?,
      durationText: json['duration_text'] as String?,
      thumbnailUrl: json['thumbnail_url'] as String?,
      isExplicit: (json['is_explicit'] as bool?) ?? false,
      resultType: (json['result_type'] as String?) ?? 'song',
    );
  }

  Map<String, dynamic> toJson() => {
        'video_id': videoId,
        'title': title,
        'artists': artists.map((a) => a.toJson()).toList(),
        'album': album?.toJson(),
        'duration_seconds': durationSeconds,
        'duration_text': durationText,
        'thumbnail_url': thumbnailUrl,
        'is_explicit': isExplicit,
        'result_type': resultType,
      };
}

class HomeShelf {
  final String title;
  final List<Track> items;

  const HomeShelf({required this.title, required this.items});

  factory HomeShelf.fromJson(Map<String, dynamic> json) => HomeShelf(
        title: (json['title'] as String?) ?? 'Recommended',
        items: ((json['items'] as List<dynamic>?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(Track.fromJson)
            .toList(),
      );
}

class LyricsLine {
  final String text;
  final int? timeMs;

  const LyricsLine({required this.text, this.timeMs});

  factory LyricsLine.fromJson(Map<String, dynamic> json) => LyricsLine(
        text: (json['text'] as String?) ?? '',
        timeMs: json['time_ms'] as int?,
      );
}

class LyricsData {
  final String videoId;
  final bool hasLyrics;
  final bool isSynced;
  final String? source;
  final String? plainText;
  final List<LyricsLine> lines;

  const LyricsData({
    required this.videoId,
    required this.hasLyrics,
    this.isSynced = false,
    this.source,
    this.plainText,
    this.lines = const [],
  });

  factory LyricsData.fromJson(Map<String, dynamic> json) => LyricsData(
        videoId: (json['video_id'] as String?) ?? '',
        hasLyrics: (json['has_lyrics'] as bool?) ?? false,
        isSynced: (json['is_synced'] as bool?) ?? false,
        source: json['source'] as String?,
        plainText: json['plain_text'] as String?,
        lines: ((json['lines'] as List<dynamic>?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(LyricsLine.fromJson)
            .toList(),
      );
}

class LocalPlaylist {
  final String id;
  final String name;
  final List<Track> tracks;
  final DateTime createdAt;

  const LocalPlaylist({
    required this.id,
    required this.name,
    required this.tracks,
    required this.createdAt,
  });

  String? get coverUrl => tracks.isNotEmpty ? tracks.first.thumbnailUrl : null;

  LocalPlaylist copyWith({String? name, List<Track>? tracks}) => LocalPlaylist(
        id: id,
        name: name ?? this.name,
        tracks: tracks ?? this.tracks,
        createdAt: createdAt,
      );

  factory LocalPlaylist.fromJson(Map<String, dynamic> json) => LocalPlaylist(
        id: (json['id'] as String?) ?? '',
        name: (json['name'] as String?) ?? 'Playlist',
        tracks: ((json['tracks'] as List<dynamic>?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(Track.fromJson)
            .toList(),
        createdAt: DateTime.tryParse((json['created_at'] as String?) ?? '') ??
            DateTime.now(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'tracks': tracks.map((t) => t.toJson()).toList(),
        'created_at': createdAt.toIso8601String(),
      };
}

class SavedAlbum {
  final String id;
  final String title;
  final String artist;
  final String? thumbnailUrl;
  final List<Track> tracks;

  const SavedAlbum({
    required this.id,
    required this.title,
    required this.artist,
    this.thumbnailUrl,
    this.tracks = const [],
  });

  factory SavedAlbum.fromJson(Map<String, dynamic> json) => SavedAlbum(
        id: (json['id'] as String?) ?? '',
        title: (json['title'] as String?) ?? 'Album',
        artist: (json['artist'] as String?) ?? 'Unknown Artist',
        thumbnailUrl: json['thumbnail_url'] as String?,
        tracks: ((json['tracks'] as List<dynamic>?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(Track.fromJson)
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'artist': artist,
        'thumbnail_url': thumbnailUrl,
        'tracks': tracks.map((t) => t.toJson()).toList(),
      };
}

class FollowedArtist {
  final String id;
  final String name;
  final String? thumbnailUrl;

  const FollowedArtist({
    required this.id,
    required this.name,
    this.thumbnailUrl,
  });

  factory FollowedArtist.fromJson(Map<String, dynamic> json) => FollowedArtist(
        id: (json['id'] as String?) ?? '',
        name: (json['name'] as String?) ?? 'Artist',
        thumbnailUrl: json['thumbnail_url'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'thumbnail_url': thumbnailUrl,
      };
}

/// Recorded play event used to compute real Replay statistics.
class PlayRecord {
  final Track track;
  final DateTime playedAt;
  final int listenedSeconds;

  const PlayRecord({
    required this.track,
    required this.playedAt,
    required this.listenedSeconds,
  });

  factory PlayRecord.fromJson(Map<String, dynamic> json) => PlayRecord(
        track: Track.fromJson(json['track'] as Map<String, dynamic>),
        playedAt: DateTime.tryParse((json['played_at'] as String?) ?? '') ??
            DateTime.now(),
        listenedSeconds: (json['listened_seconds'] as int?) ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'track': track.toJson(),
        'played_at': playedAt.toIso8601String(),
        'listened_seconds': listenedSeconds,
      };
}

class AlbumDetailData {
  final String id;
  final String title;
  final List<ArtistRef> artists;
  final String? year;
  final String? thumbnailUrl;
  final List<Track> tracks;

  const AlbumDetailData({
    required this.id,
    required this.title,
    this.artists = const [],
    this.year,
    this.thumbnailUrl,
    this.tracks = const [],
  });

  String get artistDisplay => artists.isEmpty
      ? 'Unknown Artist'
      : artists.map((a) => a.name).join(', ');

  factory AlbumDetailData.fromJson(Map<String, dynamic> json) =>
      AlbumDetailData(
        id: (json['id'] as String?) ?? '',
        title: (json['title'] as String?) ?? 'Album',
        artists: ((json['artists'] as List<dynamic>?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(ArtistRef.fromJson)
            .toList(),
        year: json['year'] as String?,
        thumbnailUrl: json['thumbnail_url'] as String?,
        tracks: ((json['tracks'] as List<dynamic>?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(Track.fromJson)
            .toList(),
      );
}

class ArtistSearchItem {
  final String id;
  final String name;
  final String? subscribers;
  final String? thumbnailUrl;

  const ArtistSearchItem({
    required this.id,
    required this.name,
    this.subscribers,
    this.thumbnailUrl,
  });

  factory ArtistSearchItem.fromJson(Map<String, dynamic> json) =>
      ArtistSearchItem(
        id: (json['id'] as String?) ?? '',
        name: (json['name'] as String?) ?? 'Artist',
        subscribers: json['subscribers'] as String?,
        thumbnailUrl: json['thumbnail_url'] as String?,
      );
}

class AlbumSummary {
  final String id;
  final String title;
  final String? year;
  final String? thumbnailUrl;

  const AlbumSummary({
    required this.id,
    required this.title,
    this.year,
    this.thumbnailUrl,
  });

  factory AlbumSummary.fromJson(Map<String, dynamic> json) => AlbumSummary(
        id: (json['id'] as String?) ?? '',
        title: (json['title'] as String?) ?? 'Album',
        year: json['year'] as String?,
        thumbnailUrl: json['thumbnail_url'] as String?,
      );
}

class PlaylistSummary {
  final String id;
  final String title;
  final String? count;
  final String? thumbnailUrl;

  const PlaylistSummary({
    required this.id,
    required this.title,
    this.count,
    this.thumbnailUrl,
  });

  factory PlaylistSummary.fromJson(Map<String, dynamic> json) =>
      PlaylistSummary(
        id: (json['id'] as String?) ?? '',
        title: (json['title'] as String?) ?? 'Playlist',
        count: json['count'] as String?,
        thumbnailUrl: json['thumbnail_url'] as String?,
      );
}

class ArtistDetailData {
  final String id;
  final String name;
  final String? thumbnailUrl;
  final String? subscribers;
  final String? views;
  final String? monthlyListeners;
  final String? description;
  final List<Track> topTracks;
  final List<AlbumSummary> singles;
  final List<AlbumSummary> albums;
  final List<Track> videos;
  final List<ArtistSearchItem> relatedArtists;

  const ArtistDetailData({
    required this.id,
    required this.name,
    this.thumbnailUrl,
    this.subscribers,
    this.views,
    this.monthlyListeners,
    this.description,
    this.topTracks = const [],
    this.singles = const [],
    this.albums = const [],
    this.videos = const [],
    this.relatedArtists = const [],
  });

  factory ArtistDetailData.fromJson(Map<String, dynamic> json) =>
      ArtistDetailData(
        id: (json['id'] as String?) ?? '',
        name: (json['name'] as String?) ?? 'Artist',
        thumbnailUrl: json['thumbnail_url'] as String?,
        subscribers: json['subscribers'] as String?,
        views: json['views'] as String?,
        monthlyListeners: json['monthly_listeners'] as String?,
        description: json['description'] as String?,
        topTracks: ((json['top_tracks'] as List<dynamic>?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(Track.fromJson)
            .toList(),
        singles: ((json['singles'] as List<dynamic>?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(AlbumSummary.fromJson)
            .toList(),
        albums: ((json['albums'] as List<dynamic>?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(AlbumSummary.fromJson)
            .toList(),
        videos: ((json['videos'] as List<dynamic>?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(Track.fromJson)
            .toList(),
        relatedArtists: ((json['related_artists'] as List<dynamic>?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(ArtistSearchItem.fromJson)
            .toList(),
      );
}

class SpatialAudioOption {
  final String id;
  final String label;
  final String shortTag;
  /// 5-band acoustic DSP gain offsets (dB) applied via AndroidEqualizer so each
  /// Spatial/Sound mode produces a genuinely distinct sonic signature.
  final List<double> dspGainsDb;

  const SpatialAudioOption({
    required this.id,
    required this.label,
    required this.shortTag,
    required this.dspGainsDb,
  });

  static const List<SpatialAudioOption> all = [
    SpatialAudioOption(
      id: 'stereo',
      label: 'Stereo',
      shortTag: 'Stereo',
      dspGainsDb: [0, 0, 0, 0, 0],
    ),
    SpatialAudioOption(
      id: 'dolby_atmos',
      label: 'Dolby Atmos',
      shortTag: 'Dolby Atmos',
      dspGainsDb: [4.0, 1.5, -1.0, 2.5, 4.5],
    ),
    SpatialAudioOption(
      id: 'dolby_resonance',
      label: 'Dolby Resonance',
      shortTag: 'Resonance',
      dspGainsDb: [5.0, 3.0, 1.0, 0.5, 2.0],
    ),
    SpatialAudioOption(
      id: 'dirac_live',
      label: 'DIRAC LIVE',
      shortTag: 'DIRAC LIVE',
      dspGainsDb: [1.0, 0.0, 1.5, 2.0, 1.5],
    ),
    SpatialAudioOption(
      id: 'dts_x',
      label: 'dts:X',
      shortTag: 'dts:X',
      dspGainsDb: [5.5, 2.0, -0.5, 3.0, 5.0],
    ),
    SpatialAudioOption(
      id: 'meridian',
      label: 'MERIDIAN',
      shortTag: 'Meridian',
      dspGainsDb: [1.5, 1.0, 2.5, 2.5, 2.0],
    ),
    SpatialAudioOption(
      id: 'thx',
      label: 'THX',
      shortTag: 'THX',
      dspGainsDb: [6.0, 2.5, 0.0, 1.5, 2.5],
    ),
    SpatialAudioOption(
      id: 'hrtf',
      label: 'HRTF',
      shortTag: 'HRTF',
      dspGainsDb: [2.0, 0.5, 2.0, 4.0, 3.5],
    ),
  ];

  static SpatialAudioOption byId(String id) =>
      all.firstWhere((e) => e.id == id, orElse: () => all[1]);
}
