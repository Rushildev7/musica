import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/theme/artwork_palette.dart';
import '../data/models/track.dart';
import '../data/repositories/local_library.dart';
import '../data/services/api_client.dart';
import '../data/services/audio_disk_cache.dart';
import '../data/services/audio_handler.dart';
import '../data/services/direct_stream_resolver.dart';
import '../data/services/local_audio_proxy.dart';

final sharedPrefsProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('sharedPrefsProvider must be overridden in main()');
});

final audioHandlerProvider = Provider<MusicaAudioHandler>((ref) {
  throw UnimplementedError('audioHandlerProvider must be overridden in main()');
});

final localStorageProvider = Provider<LocalLibraryStorage>((ref) {
  return LocalLibraryStorage(ref.watch(sharedPrefsProvider));
});

// ---------------- Settings ----------------

class AppSettings {
  final String backendUrl;
  final String audioQuality; // adaptive, low, medium, high
  final String spatialMode; // stereo, dolby_atmos, etc.
  final bool lifelikeFirstSeconds;
  final String lyricsProvider; // ytmusic, synced, plain
  final double blurIntensity;
  final int crossfadeSeconds;
  final bool eqEnabled;
  final String eqPreset;
  final List<double> eqBands;
  final String ytMusicCookie;
  final int cacheBudgetMb;

  bool get isYtMusicLoggedIn => ytMusicCookie.trim().isNotEmpty;

  const AppSettings({
    required this.backendUrl,
    required this.audioQuality,
    required this.spatialMode,
    required this.lifelikeFirstSeconds,
    required this.lyricsProvider,
    required this.blurIntensity,
    this.crossfadeSeconds = 0,
    this.eqEnabled = false,
    this.eqPreset = 'Flat',
    this.eqBands = const [0, 0, 0, 0, 0],
    this.ytMusicCookie = '',
    this.cacheBudgetMb = 512,
  });

  static const Map<String, List<double>> eqPresets = {
    'Flat': [0, 0, 0, 0, 0],
    'Bass Boost': [6, 4, 0, -1, 0],
    'Vocal': [-2, 0, 4, 3, 1],
    'Electronic': [5, 3, -1, 2, 4],
    'Hip-Hop': [5, 4, 0, 1, 3],
    'Rock': [4, 2, -1, 2, 4],
    'Late Night': [3, 1, -2, -2, -1],
  };

  int get displayBitrateKbps => switch (audioQuality) {
        'low' => 70,
        'medium' => 130,
        'high' => 256,
        _ => 142,
      };

  AppSettings copyWith({
    String? backendUrl,
    String? audioQuality,
    String? spatialMode,
    bool? lifelikeFirstSeconds,
    String? lyricsProvider,
    double? blurIntensity,
    int? crossfadeSeconds,
    bool? eqEnabled,
    String? eqPreset,
    List<double>? eqBands,
    String? ytMusicCookie,
    int? cacheBudgetMb,
  }) =>
      AppSettings(
        backendUrl: backendUrl ?? this.backendUrl,
        audioQuality: audioQuality ?? this.audioQuality,
        spatialMode: spatialMode ?? this.spatialMode,
        lifelikeFirstSeconds: lifelikeFirstSeconds ?? this.lifelikeFirstSeconds,
        lyricsProvider: lyricsProvider ?? this.lyricsProvider,
        blurIntensity: blurIntensity ?? this.blurIntensity,
        crossfadeSeconds: crossfadeSeconds ?? this.crossfadeSeconds,
        eqEnabled: eqEnabled ?? this.eqEnabled,
        eqPreset: eqPreset ?? this.eqPreset,
        eqBands: eqBands ?? this.eqBands,
        ytMusicCookie: ytMusicCookie ?? this.ytMusicCookie,
        cacheBudgetMb: cacheBudgetMb ?? this.cacheBudgetMb,
      );
}

class SettingsNotifier extends StateNotifier<AppSettings> {
  final LocalLibraryStorage _storage;

  SettingsNotifier(this._storage)
      : super(
          AppSettings(
            backendUrl: _storage.loadBackendUrl(),
            audioQuality: _storage.loadQuality(),
            spatialMode: _storage.loadSpatialMode(),
            lifelikeFirstSeconds: _storage.loadLifelikeFirstSeconds(),
            lyricsProvider: _storage.loadLyricsProvider(),
            blurIntensity: _storage.loadBlurIntensity(),
            crossfadeSeconds: _storage.loadCrossfadeSeconds(),
            eqEnabled: _storage.loadEqEnabled(),
            eqPreset: _storage.loadEqPreset(),
            eqBands: _storage.loadEqBands(),
            ytMusicCookie: _storage.loadYtMusicCookie(),
            cacheBudgetMb: _storage.loadCacheBudgetMb(),
          ),
        ) {
    AudioDiskCache.maxBytes = state.cacheBudgetMb * 1024 * 1024;
  }

  Future<void> setBackendUrl(String url) async {
    final cleaned = url.trim().replaceAll(RegExp(r'/+$'), '');
    await _storage.saveBackendUrl(cleaned);
    state = state.copyWith(backendUrl: cleaned);
  }

  Future<void> setAudioQuality(String quality) async {
    await _storage.saveQuality(quality);
    state = state.copyWith(audioQuality: quality);
  }

  Future<void> setSpatialMode(String mode) async {
    await _storage.saveSpatialMode(mode);
    state = state.copyWith(spatialMode: mode);
  }

  Future<void> setLifelikeFirstSeconds(bool enabled) async {
    await _storage.saveLifelikeFirstSeconds(enabled);
    state = state.copyWith(lifelikeFirstSeconds: enabled);
  }

  Future<void> setLyricsProvider(String provider) async {
    await _storage.saveLyricsProvider(provider);
    state = state.copyWith(lyricsProvider: provider);
  }

  Future<void> setBlurIntensity(double intensity) async {
    await _storage.saveBlurIntensity(intensity);
    state = state.copyWith(blurIntensity: intensity);
  }

  Future<void> setCrossfadeSeconds(int seconds) async {
    final clamped = seconds.clamp(0, 12);
    await _storage.saveCrossfadeSeconds(clamped);
    state = state.copyWith(crossfadeSeconds: clamped);
  }

  Future<void> setEqEnabled(bool enabled) async {
    await _storage.saveEqEnabled(enabled);
    state = state.copyWith(eqEnabled: enabled);
  }

  Future<void> setEqPreset(String preset) async {
    final gains = AppSettings.eqPresets[preset] ?? const [0, 0, 0, 0, 0];
    await _storage.saveEqPreset(preset);
    await _storage.saveEqBands(gains);
    state = state.copyWith(eqPreset: preset, eqBands: gains);
  }

  Future<void> setEqBand(int index, double gainDb) async {
    final updated = List<double>.from(state.eqBands);
    if (index < 0 || index >= updated.length) return;
    updated[index] = gainDb.clamp(-10.0, 10.0);
    await _storage.saveEqPreset('Custom');
    await _storage.saveEqBands(updated);
    state = state.copyWith(eqPreset: 'Custom', eqBands: updated);
  }

  Future<void> setYtMusicCookie(String cookie) async {
    final cleaned = cookie.trim();
    await _storage.saveYtMusicCookie(cleaned);
    state = state.copyWith(ytMusicCookie: cleaned);
  }

  Future<void> setCacheBudgetMb(int mb) async {
    final clamped = mb.clamp(128, 4096);
    await _storage.saveCacheBudgetMb(clamped);
    AudioDiskCache.maxBytes = clamped * 1024 * 1024;
    state = state.copyWith(cacheBudgetMb: clamped);
  }
}

final settingsProvider =
    StateNotifierProvider<SettingsNotifier, AppSettings>((ref) {
  return SettingsNotifier(ref.watch(localStorageProvider));
});

final apiClientProvider = Provider<MusicaApiClient>((ref) {
  final settings = ref.watch(settingsProvider);
  return MusicaApiClient(
    baseUrl: settings.backendUrl,
    ytMusicCookie: settings.ytMusicCookie,
  );
});

// ---------------- Local Library & Play History ----------------

class LibraryState {
  final List<Track> liked;
  final List<Track> disliked;
  final List<Track> downloaded;
  final List<Track> recent;
  final List<LocalPlaylist> playlists;
  final List<SavedAlbum> likedAlbums;
  final List<FollowedArtist> followedArtists;
  final List<PlayRecord> playHistory;

  const LibraryState({
    this.liked = const [],
    this.disliked = const [],
    this.downloaded = const [],
    this.recent = const [],
    this.playlists = const [],
    this.likedAlbums = const [],
    this.followedArtists = const [],
    this.playHistory = const [],
  });

  bool isLiked(String videoId) => liked.any((t) => t.videoId == videoId);
  bool isDisliked(String videoId) => disliked.any((t) => t.videoId == videoId);
  bool isDownloaded(String videoId) =>
      downloaded.any((t) => t.videoId == videoId);
  bool isAlbumLiked(String albumId) => likedAlbums.any((a) => a.id == albumId);
  bool isArtistFollowed(String artistIdOrName) => followedArtists.any(
        (a) => a.id == artistIdOrName || a.name.toLowerCase() == artistIdOrName.toLowerCase(),
      );

  LibraryState copyWith({
    List<Track>? liked,
    List<Track>? disliked,
    List<Track>? downloaded,
    List<Track>? recent,
    List<LocalPlaylist>? playlists,
    List<SavedAlbum>? likedAlbums,
    List<FollowedArtist>? followedArtists,
    List<PlayRecord>? playHistory,
  }) =>
      LibraryState(
        liked: liked ?? this.liked,
        disliked: disliked ?? this.disliked,
        downloaded: downloaded ?? this.downloaded,
        recent: recent ?? this.recent,
        playlists: playlists ?? this.playlists,
        likedAlbums: likedAlbums ?? this.likedAlbums,
        followedArtists: followedArtists ?? this.followedArtists,
        playHistory: playHistory ?? this.playHistory,
      );
}

class LibraryNotifier extends StateNotifier<LibraryState> {
  final LocalLibraryStorage _storage;

  LibraryNotifier(this._storage)
      : super(
          LibraryState(
            liked: _storage.loadLiked(),
            disliked: _storage.loadDisliked(),
            downloaded: _storage.loadDownloaded(),
            recent: _storage.loadRecent(),
            playlists: _storage.loadPlaylists(),
            likedAlbums: _storage.loadLikedAlbums(),
            followedArtists: _storage.loadFollowedArtists(),
            playHistory: _storage.loadPlayHistory(),
          ),
        );

  Future<void> toggleLike(Track track) async {
    final exists = state.isLiked(track.videoId);
    final updated = exists
        ? state.liked.where((t) => t.videoId != track.videoId).toList()
        : [track, ...state.liked];
    final updatedDisliked = !exists
        ? state.disliked.where((t) => t.videoId != track.videoId).toList()
        : state.disliked;
    state = state.copyWith(liked: updated, disliked: updatedDisliked);
    await _storage.saveLiked(updated);
    await _storage.saveDisliked(updatedDisliked);
  }

  Future<void> toggleDislike(Track track) async {
    final exists = state.isDisliked(track.videoId);
    final updated = exists
        ? state.disliked.where((t) => t.videoId != track.videoId).toList()
        : [track, ...state.disliked];
    final updatedLiked = !exists
        ? state.liked.where((t) => t.videoId != track.videoId).toList()
        : state.liked;
    state = state.copyWith(disliked: updated, liked: updatedLiked);
    await _storage.saveDisliked(updated);
    await _storage.saveLiked(updatedLiked);
  }

  Future<bool> toggleDownload(Track track, {String? fallbackUrl}) async {
    final exists = state.isDownloaded(track.videoId);
    if (exists) {
      await DirectStreamResolver.deleteDownloadedFile(track.videoId);
      final updated =
          state.downloaded.where((t) => t.videoId != track.videoId).toList();
      state = state.copyWith(downloaded: updated);
      await _storage.saveDownloaded(updated);
      return false;
    }
    final localPath = await DirectStreamResolver.downloadTrackAudio(
      track.videoId,
      fallbackUrl: fallbackUrl,
    );
    if (localPath == null) return false;
    final updated = [track, ...state.downloaded];
    state = state.copyWith(downloaded: updated);
    await _storage.saveDownloaded(updated);
    return true;
  }

  Future<void> toggleLikeAlbum(SavedAlbum album) async {
    final exists = state.isAlbumLiked(album.id);
    final updated = exists
        ? state.likedAlbums.where((a) => a.id != album.id).toList()
        : [album, ...state.likedAlbums];
    state = state.copyWith(likedAlbums: updated);
    await _storage.saveLikedAlbums(updated);
  }

  Future<void> toggleFollowArtist(FollowedArtist artist) async {
    final exists = state.isArtistFollowed(artist.id.isNotEmpty ? artist.id : artist.name);
    final updated = exists
        ? state.followedArtists
            .where((a) => a.id != artist.id && a.name.toLowerCase() != artist.name.toLowerCase())
            .toList()
        : [artist, ...state.followedArtists];
    state = state.copyWith(followedArtists: updated);
    await _storage.saveFollowedArtists(updated);
  }

  Future<void> recordRecent(Track track) async {
    final updated = [
      track,
      ...state.recent.where((t) => t.videoId != track.videoId),
    ].take(50).toList();
    state = state.copyWith(recent: updated);
    await _storage.saveRecent(updated);
  }

  Future<void> recordPlay(Track track, {int listenedSeconds = 30}) async {
    final record = PlayRecord(
      track: track,
      playedAt: DateTime.now(),
      listenedSeconds: listenedSeconds > 0 ? listenedSeconds : (track.durationSeconds ?? 180),
    );
    final updated = [record, ...state.playHistory].take(500).toList();
    state = state.copyWith(playHistory: updated);
    await _storage.savePlayHistory(updated);
  }

  Future<void> createPlaylist(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final playlist = LocalPlaylist(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: trimmed,
      tracks: const [],
      createdAt: DateTime.now(),
    );
    final updated = [playlist, ...state.playlists];
    state = state.copyWith(playlists: updated);
    await _storage.savePlaylists(updated);
  }

  Future<void> addPlaylist(LocalPlaylist playlist) async {
    final updated = [playlist, ...state.playlists];
    state = state.copyWith(playlists: updated);
    await _storage.savePlaylists(updated);
  }

  Future<void> deletePlaylist(String playlistId) async {
    final updated = state.playlists.where((p) => p.id != playlistId).toList();
    state = state.copyWith(playlists: updated);
    await _storage.savePlaylists(updated);
  }

  Future<void> addTrackToPlaylist(String playlistId, Track track) async {
    final updated = state.playlists.map((p) {
      if (p.id != playlistId) return p;
      if (p.tracks.any((t) => t.videoId == track.videoId)) return p;
      return p.copyWith(tracks: [...p.tracks, track]);
    }).toList();
    state = state.copyWith(playlists: updated);
    await _storage.savePlaylists(updated);
  }

  Future<void> removeTrackFromPlaylist(String playlistId, String videoId) async {
    final updated = state.playlists.map((p) {
      if (p.id != playlistId) return p;
      return p.copyWith(
        tracks: p.tracks.where((t) => t.videoId != videoId).toList(),
      );
    }).toList();
    state = state.copyWith(playlists: updated);
    await _storage.savePlaylists(updated);
  }

  Future<int> removeDuplicatesFromPlaylist(String playlistId) async {
    var removed = 0;
    final updated = state.playlists.map((p) {
      if (p.id != playlistId) return p;
      final seenIds = <String>{};
      final seenKeys = <String>{};
      final unique = <Track>[];
      for (final t in p.tracks) {
        final key = '${t.title.toLowerCase().trim()}|${t.primaryArtistName.toLowerCase().trim()}';
        if (seenIds.contains(t.videoId) || seenKeys.contains(key)) {
          removed++;
          continue;
        }
        seenIds.add(t.videoId);
        seenKeys.add(key);
        unique.add(t);
      }
      return p.copyWith(tracks: unique);
    }).toList();
    state = state.copyWith(playlists: updated);
    await _storage.savePlaylists(updated);
    return removed;
  }

  void reloadFromStorage() {
    state = LibraryState(
      liked: _storage.loadLiked(),
      disliked: _storage.loadDisliked(),
      downloaded: _storage.loadDownloaded(),
      recent: _storage.loadRecent(),
      playlists: _storage.loadPlaylists(),
      likedAlbums: _storage.loadLikedAlbums(),
      followedArtists: _storage.loadFollowedArtists(),
      playHistory: _storage.loadPlayHistory(),
    );
  }
}

final libraryProvider =
    StateNotifierProvider<LibraryNotifier, LibraryState>((ref) {
  return LibraryNotifier(ref.watch(localStorageProvider));
});

// ---------------- Replay Statistics ----------------

enum ReplayPeriod { week, month, year, all }

class RankedTrack {
  final Track track;
  final int plays;
  const RankedTrack(this.track, this.plays);
}

class RankedArtist {
  final String name;
  final String? thumbnailUrl;
  final int plays;
  const RankedArtist(this.name, this.thumbnailUrl, this.plays);
}

class ReplayStats {
  final int totalMinutes;
  final int totalPlays;
  final List<RankedTrack> topSongs;
  final List<RankedArtist> topArtists;

  const ReplayStats({
    required this.totalMinutes,
    required this.totalPlays,
    required this.topSongs,
    required this.topArtists,
  });

  Track? get topSong => topSongs.isNotEmpty ? topSongs.first.track : null;
  RankedArtist? get topArtist => topArtists.isNotEmpty ? topArtists.first : null;
}

ReplayStats computeReplayStats(List<PlayRecord> history, ReplayPeriod period) {
  final now = DateTime.now();
  final cutoff = switch (period) {
    ReplayPeriod.week => now.subtract(const Duration(days: 7)),
    ReplayPeriod.month => now.subtract(const Duration(days: 30)),
    ReplayPeriod.year => now.subtract(const Duration(days: 365)),
    ReplayPeriod.all => DateTime.fromMillisecondsSinceEpoch(0),
  };

  final filtered = history.where((r) => r.playedAt.isAfter(cutoff)).toList();
  var totalSeconds = 0;
  final songCounts = <String, (Track, int)>{};
  final artistCounts = <String, (String, String?, int)>{};

  for (final rec in filtered) {
    totalSeconds += rec.listenedSeconds;
    final vid = rec.track.videoId;
    final prevSong = songCounts[vid];
    songCounts[vid] = (rec.track, (prevSong?.$2 ?? 0) + 1);

    final artistName = rec.track.primaryArtistName;
    final key = artistName.toLowerCase();
    final prevArtist = artistCounts[key];
    artistCounts[key] = (
      artistName,
      prevArtist?.$2 ?? rec.track.thumbnailUrl,
      (prevArtist?.$3 ?? 0) + 1,
    );
  }

  final topSongs = songCounts.values
      .map((e) => RankedTrack(e.$1, e.$2))
      .toList()
    ..sort((a, b) => b.plays.compareTo(a.plays));

  final topArtists = artistCounts.values
      .map((e) => RankedArtist(e.$1, e.$2, e.$3))
      .toList()
    ..sort((a, b) => b.plays.compareTo(a.plays));

  return ReplayStats(
    totalMinutes: (totalSeconds / 60).round(),
    totalPlays: filtered.length,
    topSongs: topSongs.take(15).toList(),
    topArtists: topArtists.take(10).toList(),
  );
}

final replayStatsProvider =
    Provider.family<ReplayStats, ReplayPeriod>((ref, period) {
  final history = ref.watch(libraryProvider.select((s) => s.playHistory));
  return computeReplayStats(history, period);
});

// ---------------- Playback & Queue ----------------

class PlaybackStateModel {
  final Track? currentTrack;
  final String sourceLabel;
  final List<Track> queue;
  final int currentIndex;
  final bool isPlaying;
  final bool isLoading;
  final bool shuffle;
  final LoopMode loopMode;
  final Duration position;
  final Duration duration;
  final double volume;
  final double speed;
  final double pitch;
  final bool spatialActive;
  final DateTime? sleepTimerEnd;
  final bool sleepAfterTrack;
  final int? activeBitrateKbps;
  final String? activeCodecLabel;
  final String? activeClientName;
  final bool playingOffline;
  final String? errorMessage;

  const PlaybackStateModel({
    this.currentTrack,
    this.sourceLabel = 'Listen Now',
    this.queue = const [],
    this.currentIndex = -1,
    this.isPlaying = false,
    this.isLoading = false,
    this.shuffle = false,
    this.loopMode = LoopMode.off,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.volume = 0.85,
    this.speed = 1.0,
    this.pitch = 1.0,
    this.spatialActive = true,
    this.sleepTimerEnd,
    this.sleepAfterTrack = false,
    this.activeBitrateKbps,
    this.activeCodecLabel,
    this.activeClientName,
    this.playingOffline = false,
    this.errorMessage,
  });

  double get progress {
    final total = duration.inMilliseconds;
    if (total <= 0) return 0;
    return (position.inMilliseconds / total).clamp(0.0, 1.0);
  }

  PlaybackStateModel copyWith({
    Track? currentTrack,
    String? sourceLabel,
    List<Track>? queue,
    int? currentIndex,
    bool? isPlaying,
    bool? isLoading,
    bool? shuffle,
    LoopMode? loopMode,
    Duration? position,
    Duration? duration,
    double? volume,
    double? speed,
    double? pitch,
    bool? spatialActive,
    DateTime? sleepTimerEnd,
    bool clearSleepTimer = false,
    bool? sleepAfterTrack,
    int? activeBitrateKbps,
    String? activeCodecLabel,
    String? activeClientName,
    bool? playingOffline,
    String? errorMessage,
    bool clearError = false,
  }) =>
      PlaybackStateModel(
        currentTrack: currentTrack ?? this.currentTrack,
        sourceLabel: sourceLabel ?? this.sourceLabel,
        queue: queue ?? this.queue,
        currentIndex: currentIndex ?? this.currentIndex,
        isPlaying: isPlaying ?? this.isPlaying,
        isLoading: isLoading ?? this.isLoading,
        shuffle: shuffle ?? this.shuffle,
        loopMode: loopMode ?? this.loopMode,
        position: position ?? this.position,
        duration: duration ?? this.duration,
        volume: volume ?? this.volume,
        speed: speed ?? this.speed,
        pitch: pitch ?? this.pitch,
        spatialActive: spatialActive ?? this.spatialActive,
        sleepTimerEnd:
            clearSleepTimer ? null : (sleepTimerEnd ?? this.sleepTimerEnd),
        sleepAfterTrack: sleepAfterTrack ?? this.sleepAfterTrack,
        activeBitrateKbps: activeBitrateKbps ?? this.activeBitrateKbps,
        activeCodecLabel: activeCodecLabel ?? this.activeCodecLabel,
        activeClientName: activeClientName ?? this.activeClientName,
        playingOffline: playingOffline ?? this.playingOffline,
        errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      );
}

class PlaybackController extends StateNotifier<PlaybackStateModel> {
  final Ref _ref;
  final MusicaAudioHandler _handler;
  Timer? _sleepTimer;
  final Set<String> _shufflePlayedIds = {};
  final math.Random _rng = math.Random();
  bool _crossfadingOut = false;
  int _playRequestSeq = 0;
  String? _autoRetriedVideoId;
  bool _recoveringMidStream = false;

  PlaybackController(this._ref, this._handler)
      : super(const PlaybackStateModel()) {
    _handler.onSkipToNext = skipNext;
    _handler.onSkipToPrevious = skipPrevious;
    _handler.player.playerStateStream.listen((ps) {
      final proc = ps.processingState;
      final loading =
          proc == ProcessingState.loading || proc == ProcessingState.buffering;
      state = state.copyWith(
        isPlaying: ps.playing,
        isLoading: loading,
      );
      if (proc == ProcessingState.completed) {
        _onTrackCompleted();
      }
    });
    _handler.player.positionStream.listen((pos) {
      final actualPlaying = _handler.player.playing;
      final actualLoading =
          _handler.player.processingState == ProcessingState.loading ||
              _handler.player.processingState == ProcessingState.buffering;
      state = state.copyWith(
        position: pos,
        isPlaying: actualPlaying,
        isLoading: actualLoading,
      );
      _maybeTriggerCrossfade(pos);
    });
    _handler.player.durationStream.listen((dur) {
      if (dur != null) state = state.copyWith(duration: dur);
    });
    _handler.player.playbackEventStream.listen(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {
        unawaited(_handleMidStreamError(error));
      },
    );
  }

  Future<void> _handleMidStreamError(Object error) async {
    final track = state.currentTrack;
    if (track == null || _recoveringMidStream) return;
    if (_autoRetriedVideoId == track.videoId) {
      state = state.copyWith(
        isLoading: false,
        isPlaying: false,
        errorMessage: 'Playback interrupted. Tap play to retry.',
      );
      return;
    }

    _recoveringMidStream = true;
    _autoRetriedVideoId = track.videoId;
    final resumePos = state.position;
    final seq = _playRequestSeq;

    try {
      // 1. Always prefer an already-downloaded or fully-cached local file
      // (zero network requests, instant seek & resume, immune to HTTP 403).
      final localPath =
          await DirectStreamResolver.localFilePathIfExists(track.videoId) ??
          await AudioDiskCache.getCompletePath(track.videoId);
      if (seq != _playRequestSeq || state.currentTrack?.videoId != track.videoId) {
        return;
      }
      if (localPath != null) {
        await _handler.playUrl(
          track: track,
          url: localPath,
          isLocalFile: true,
          initialPosition:
              resumePos > const Duration(seconds: 1) ? resumePos : null,
        );
        state = state.copyWith(
          playingOffline: true,
          isLoading: false,
          activeClientName:
              localPath.contains('musica_downloads') ? 'OFFLINE' : 'CACHE',
          clearError: true,
        );
        return;
      }

      DirectStreamResolver.invalidateVideo(track.videoId);
      final settings = _ref.read(settingsProvider);
      final direct = await DirectStreamResolver.resolveAudioStream(
        track.videoId,
        quality: settings.audioQuality,
        forceRefresh: true,
      );
      if (seq != _playRequestSeq || state.currentTrack?.videoId != track.videoId) {
        return;
      }
      if (direct == null) {
        state = state.copyWith(
          isLoading: false,
          isPlaying: false,
          errorMessage: 'Stream lost. Tap play to retry.',
        );
        return;
      }
      final proxyUrl = await LocalAudioProxy.registerStream(
        key: '${track.videoId}_${settings.audioQuality}_r',
        videoId: track.videoId,
        upstreamUrl: direct.url,
        headers: direct.headers,
        mimeType: direct.codecLabel == 'AAC' ? 'audio/mp4' : 'audio/webm',
        contentLength: direct.contentLength,
      );
      await _handler.playUrl(
        track: track,
        url: proxyUrl,
        isLocalFile: false,
        initialPosition:
            resumePos > const Duration(seconds: 1) ? resumePos : null,
      );
      state = state.copyWith(
        activeBitrateKbps: direct.bitrateKbps,
        activeCodecLabel: direct.codecLabel,
        activeClientName: direct.clientName,
        playingOffline: false,
        isLoading: false,
        clearError: true,
      );
    } catch (_) {
      if (seq == _playRequestSeq) {
        state = state.copyWith(
          isLoading: false,
          isPlaying: false,
          errorMessage: 'Stream lost. Tap play to retry.',
        );
      }
    } finally {
      _recoveringMidStream = false;
    }
  }

  @override
  void dispose() {
    _sleepTimer?.cancel();
    super.dispose();
  }

  Future<void> playTrack(
    Track track, {
    List<Track>? queue,
    String? sourceLabel,
    bool fetchRelated = true,
  }) async {
    final seq = ++_playRequestSeq;
    _autoRetriedVideoId = null;
    final newQueue =
        queue != null && queue.isNotEmpty ? List<Track>.from(queue) : [track];
    final idx = newQueue.indexWhere((t) => t.videoId == track.videoId);
    final resolvedIdx = idx >= 0 ? idx : 0;

    state = state.copyWith(
      currentTrack: track,
      sourceLabel: sourceLabel ?? state.sourceLabel,
      queue: newQueue,
      currentIndex: resolvedIdx,
      isLoading: true,
      position: Duration.zero,
      duration: Duration(seconds: track.durationSeconds ?? 0),
      clearError: true,
    );

    final lib = _ref.read(libraryProvider.notifier);
    lib.recordRecent(track);
    lib.recordPlay(track, listenedSeconds: track.durationSeconds ?? 180);

    final api = _ref.read(apiClientProvider);
    final settings = _ref.read(settingsProvider);
    final quality = settings.audioQuality;

    // 1. Check real offline downloaded audio file or LRU disk cache first!
    final offlinePath =
        await DirectStreamResolver.localFilePathIfExists(track.videoId) ??
        await AudioDiskCache.getCompletePath(track.videoId);
    if (seq != _playRequestSeq) return; // superseded by newer tap

    String playableUrl;
    bool isLocal = false;
    int? bitrateKbps;
    String? codecLabel;
    String? clientName;
    Map<String, String>? streamHeaders;

    if (offlinePath != null) {
      playableUrl = offlinePath;
      isLocal = true;
      codecLabel = offlinePath.contains('musica_downloads') ? 'Offline' : 'Cached';
      clientName = codecLabel.toUpperCase();
    } else {
      unawaited(DirectStreamResolver.refreshRemoteConfig(settings.backendUrl));
      final direct = await DirectStreamResolver.resolveAudioStream(
        track.videoId,
        quality: quality,
      );
      if (seq != _playRequestSeq) return;

      if (direct != null) {
        bitrateKbps = direct.bitrateKbps;
        codecLabel = direct.codecLabel;
        clientName = direct.clientName;
        playableUrl = await LocalAudioProxy.registerStream(
          key: '${track.videoId}_$quality',
          videoId: track.videoId,
          upstreamUrl: direct.url,
          headers: direct.headers,
          mimeType: direct.codecLabel == 'AAC' ? 'audio/mp4' : 'audio/webm',
          contentLength: direct.contentLength,
        );
        streamHeaders = null;
      } else {
        playableUrl = api.audioProxyUrl(track.videoId, quality: quality);
        codecLabel = 'Proxy';
        clientName = 'RENDER';
      }
    }

    if (seq != _playRequestSeq) return;

    state = state.copyWith(
      activeBitrateKbps: bitrateKbps ?? settings.displayBitrateKbps,
      activeCodecLabel: codecLabel,
      activeClientName: clientName,
      playingOffline: isLocal,
    );

    try {
      final targetVol = state.volume;
      if (settings.crossfadeSeconds > 0) {
        await _handler.setVolume(0.05);
      }
      await _handler
          .playUrl(
            track: track,
            url: playableUrl,
            isLocalFile: isLocal,
            headers: streamHeaders,
          )
          .timeout(const Duration(seconds: 14));
      if (seq != _playRequestSeq) return;
      unawaited(applyEqualizerNow());
      await _handler.setSpeed(state.speed);
      await _handler.setPitch(state.pitch);
      if (settings.crossfadeSeconds > 0) {
        unawaited(_fadeVolumeTo(targetVol, const Duration(milliseconds: 900)));
      } else {
        await _handler.setVolume(targetVol);
      }
      _crossfadingOut = false;
      _shufflePlayedIds.add(track.videoId);
      state = state.copyWith(
        isPlaying: true,
        isLoading: false,
        clearError: true,
      );
      unawaited(_prefetchNextInQueue());
    } catch (_) {
      if (seq != _playRequestSeq) return;
      state = state.copyWith(
        isLoading: false,
        isPlaying: false,
        errorMessage: 'Stream failed. Tap play to retry.',
      );
    }

    if (fetchRelated && newQueue.length <= 1) {
      final related = await api.getWatchQueue(track.videoId, limit: 18);
      if (related.isNotEmpty && state.currentTrack?.videoId == track.videoId) {
        state = state.copyWith(queue: [track, ...related], currentIndex: 0);
      }
    }
  }

  Future<void> startRadio(Track seed) async {
    final api = _ref.read(apiClientProvider);
    final related = await api.getWatchQueue(seed.videoId, limit: 24);
    await playTrack(
      seed,
      queue: [seed, ...related],
      sourceLabel: '${seed.primaryArtistName} Radio',
      fetchRelated: false,
    );
  }

  Future<void> togglePlayPause() async {
    final track = state.currentTrack;
    if (track == null) return;
    // Always read ground truth from the native player instead of cached state.
    if (_handler.player.processingState == ProcessingState.idle) {
      _autoRetriedVideoId = null;
      await _handleMidStreamError(Exception('Manual resume after idle'));
      return;
    }
    if (_handler.player.playing) {
      state = state.copyWith(isPlaying: false, isLoading: false);
      await _handler.pause();
    } else {
      state = state.copyWith(isPlaying: true, clearError: true);
      await _handler.play();
    }
  }

  Future<void> seek(Duration position) => _handler.seek(position);

  Future<void> setVolume(double v) async {
    final clamped = v.clamp(0.0, 1.0);
    state = state.copyWith(volume: clamped);
    await _handler.setVolume(clamped);
  }

  Future<void> setSpeed(double s) async {
    final clamped = s.clamp(0.5, 2.0);
    state = state.copyWith(speed: clamped);
    await _handler.setSpeed(clamped);
  }

  Future<void> setPitch(double p) async {
    final clamped = p.clamp(0.5, 2.0);
    state = state.copyWith(pitch: clamped);
    await _handler.setPitch(clamped);
  }

  void setSpatialActive(bool active) {
    state = state.copyWith(spatialActive: active);
  }

  void setSleepTimer(Duration? duration, {bool afterTrack = false}) {
    _sleepTimer?.cancel();
    if (afterTrack) {
      state = state.copyWith(sleepAfterTrack: true, clearSleepTimer: true);
      return;
    }
    if (duration == null) {
      state = state.copyWith(sleepAfterTrack: false, clearSleepTimer: true);
      return;
    }
    final end = DateTime.now().add(duration);
    state = state.copyWith(sleepTimerEnd: end, sleepAfterTrack: false);
    _sleepTimer = Timer(duration, () async {
      await _handler.pause();
      state = state.copyWith(clearSleepTimer: true, sleepAfterTrack: false);
    });
  }

  Future<void> _prefetchNextInQueue() async {
    final nextIdx = state.currentIndex + 1;
    if (nextIdx >= state.queue.length) return;
    final nextTrack = state.queue[nextIdx];
    final cached = await AudioDiskCache.getCompletePath(nextTrack.videoId);
    if (cached != null) return;
    final quality = _ref.read(settingsProvider).audioQuality;
    final direct = await DirectStreamResolver.resolveAudioStream(
      nextTrack.videoId,
      quality: quality,
    );
    if (direct == null) return;
    await LocalAudioProxy.prefetchOpening(
      key: '${nextTrack.videoId}_$quality',
      videoId: nextTrack.videoId,
      upstreamUrl: direct.url,
      headers: direct.headers,
      contentLength: direct.contentLength,
    );
  }

  Future<void> _fadeVolumeTo(double target, Duration duration) async {
    const steps = 10;
    final startVol = _handler.player.volume;
    final stepDelay = Duration(milliseconds: (duration.inMilliseconds / steps).round());
    for (var i = 1; i <= steps; i++) {
      final t = i / steps;
      final v = startVol + (target - startVol) * t;
      await _handler.setVolume(v.clamp(0.0, 1.0));
      await Future<void>.delayed(stepDelay);
    }
  }

  void _maybeTriggerCrossfade(Duration pos) {
    final fadeSecs = _ref.read(settingsProvider).crossfadeSeconds;
    if (fadeSecs <= 0 || _crossfadingOut || !state.isPlaying) return;
    final remaining = state.duration - pos;
    if (state.duration.inSeconds > fadeSecs + 4 &&
        remaining.inSeconds > 0 &&
        remaining.inSeconds <= fadeSecs) {
      _crossfadingOut = true;
      unawaited(
        _fadeVolumeTo(0.05, Duration(seconds: fadeSecs.clamp(1, 4))).then((_) {
          if (_crossfadingOut) skipNext();
        }),
      );
    }
  }

  /// Combines user 5-band EQ + active Spatial Audio DSP profile + Lifelike Audio air boost.
  Future<void> applyEqualizerNow() async {
    final s = _ref.read(settingsProvider);
    final spatial = SpatialAudioOption.byId(s.spatialMode);
    final useSpatial = state.spatialActive && s.spatialMode != 'stereo';
    final shouldEnable = s.eqEnabled || useSpatial || s.lifelikeFirstSeconds;
    final combined = List<double>.generate(5, (i) {
      var gain = s.eqEnabled && i < s.eqBands.length ? s.eqBands[i] : 0.0;
      if (useSpatial && i < spatial.dspGainsDb.length) {
        gain += spatial.dspGainsDb[i];
      }
      if (s.lifelikeFirstSeconds && (i == 3 || i == 4)) {
        gain += 1.0;
      }
      return gain.clamp(-10.0, 10.0);
    });
    await _handler.applyEqualizer(enabled: shouldEnable, gainsDb: combined);
  }

  Future<void> skipNext() async {
    if (state.queue.isEmpty) return;
    if (state.shuffle && state.queue.length > 1) {
      // True Fisher-Yates non-repeating shuffle bag
      var candidates = state.queue
          .where((t) => !_shufflePlayedIds.contains(t.videoId))
          .toList();
      if (candidates.isEmpty) {
        _shufflePlayedIds
          ..clear()
          ..add(state.currentTrack?.videoId ?? '');
        candidates = state.queue
            .where((t) => t.videoId != state.currentTrack?.videoId)
            .toList();
      }
      final next = candidates[_rng.nextInt(candidates.length)];
      await playTrack(next, queue: state.queue, fetchRelated: false);
      return;
    }
    final nextIdx = state.currentIndex + 1;
    if (nextIdx < state.queue.length) {
      await playTrack(
        state.queue[nextIdx],
        queue: state.queue,
        fetchRelated: false,
      );
    } else if (state.loopMode == LoopMode.all) {
      await playTrack(
        state.queue.first,
        queue: state.queue,
        fetchRelated: false,
      );
    }
  }

  Future<void> skipPrevious() async {
    if (state.position.inSeconds > 3) {
      await seek(Duration.zero);
      return;
    }
    if (state.queue.isEmpty) return;
    final prevIdx = state.currentIndex - 1;
    if (prevIdx >= 0) {
      await playTrack(
        state.queue[prevIdx],
        queue: state.queue,
        fetchRelated: false,
      );
    } else {
      await seek(Duration.zero);
    }
  }

  void toggleShuffle() {
    state = state.copyWith(shuffle: !state.shuffle);
  }

  void cycleLoopMode() {
    final next = switch (state.loopMode) {
      LoopMode.off => LoopMode.all,
      LoopMode.all => LoopMode.one,
      LoopMode.one => LoopMode.off,
    };
    state = state.copyWith(loopMode: next);
  }

  void playNext(Track track) {
    final updated = List<Track>.from(state.queue)
      ..removeWhere((t) => t.videoId == track.videoId);
    final insertAt = (state.currentIndex + 1).clamp(0, updated.length);
    updated.insert(insertAt, track);
    state = state.copyWith(queue: updated);
  }

  void addToQueue(Track track) {
    if (state.queue.any((t) => t.videoId == track.videoId)) return;
    state = state.copyWith(queue: [...state.queue, track]);
  }

  void reorderQueue(int oldIndex, int newIndex) {
    final updated = List<Track>.from(state.queue);
    if (newIndex > oldIndex) newIndex -= 1;
    final item = updated.removeAt(oldIndex);
    updated.insert(newIndex, item);
    final currentId = state.currentTrack?.videoId;
    final newIdx = currentId != null
        ? updated.indexWhere((t) => t.videoId == currentId)
        : state.currentIndex;
    state = state.copyWith(queue: updated, currentIndex: newIdx);
  }

  Future<void> _onTrackCompleted() async {
    if (state.sleepAfterTrack) {
      state = state.copyWith(sleepAfterTrack: false);
      await _handler.pause();
      return;
    }
    if (state.loopMode == LoopMode.one) {
      await seek(Duration.zero);
      await _handler.play();
      return;
    }
    await skipNext();
  }
}

final playbackProvider =
    StateNotifierProvider<PlaybackController, PlaybackStateModel>((ref) {
  return PlaybackController(ref, ref.watch(audioHandlerProvider));
});

// ---------------- Dynamic Artwork Colors ----------------

final artworkColorsProvider = FutureProvider<ArtworkColors>((ref) async {
  final thumb = ref.watch(
    playbackProvider.select((s) => s.currentTrack?.thumbnailUrl),
  );
  return ArtworkPaletteExtractor.extract(thumb);
});

// ---------------- Home (Mood-filtered), Lyrics ----------------

final homeMoodProvider = StateProvider<String>((ref) => 'All');

final homeShelvesProvider = FutureProvider<List<HomeShelf>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final mood = ref.watch(homeMoodProvider);
  return api.getHome(mood: mood);
});

final lyricsProvider =
    FutureProvider.family<LyricsData, String>((ref, videoId) async {
  final api = ref.watch(apiClientProvider);
  return api.getLyrics(videoId);
});
