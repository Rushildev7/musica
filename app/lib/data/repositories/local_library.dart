import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/config/app_config.dart';
import '../models/track.dart';

/// Persists local library state (favorites, dislikes, downloads, playlists, stats, settings).
class LocalLibraryStorage {
  static const _likedKey = 'musica_liked_tracks_v1';
  static const _dislikedKey = 'musica_disliked_tracks_v1';
  static const _downloadedKey = 'musica_downloaded_tracks_v1';
  static const _playlistsKey = 'musica_playlists_v1';
  static const _albumsKey = 'musica_liked_albums_v1';
  static const _artistsKey = 'musica_followed_artists_v1';
  static const _recentKey = 'musica_recent_tracks_v1';
  static const _playHistoryKey = 'musica_play_history_v1';
  static const _backendUrlKey = 'musica_backend_url_v1';
  static const _qualityKey = 'musica_audio_quality_v1';
  static const _spatialKey = 'musica_spatial_mode_v1';
  static const _lifelikeKey = 'musica_lifelike_first_secs_v1';
  static const _lyricsProviderKey = 'musica_lyrics_provider_v1';
  static const _blurKey = 'musica_blur_intensity_v1';
  static const _crossfadeKey = 'musica_crossfade_seconds_v1';
  static const _eqEnabledKey = 'musica_eq_enabled_v1';
  static const _eqPresetKey = 'musica_eq_preset_v1';
  static const _eqBandsKey = 'musica_eq_bands_v1';
  static const _ytCookieKey = 'musica_ytmusic_cookie_v1';
  static const _cacheBudgetKey = 'musica_cache_budget_mb_v1';

  final SharedPreferences _prefs;

  LocalLibraryStorage(this._prefs);

  List<Track> loadLiked() => _loadTrackList(_likedKey);
  Future<void> saveLiked(List<Track> tracks) => _saveTrackList(_likedKey, tracks);

  List<Track> loadDisliked() => _loadTrackList(_dislikedKey);
  Future<void> saveDisliked(List<Track> tracks) =>
      _saveTrackList(_dislikedKey, tracks);

  List<Track> loadDownloaded() => _loadTrackList(_downloadedKey);
  Future<void> saveDownloaded(List<Track> tracks) =>
      _saveTrackList(_downloadedKey, tracks);

  List<Track> loadRecent() => _loadTrackList(_recentKey);
  Future<void> saveRecent(List<Track> tracks) =>
      _saveTrackList(_recentKey, tracks.take(50).toList());

  List<LocalPlaylist> loadPlaylists() => _loadList(_playlistsKey, LocalPlaylist.fromJson);
  Future<void> savePlaylists(List<LocalPlaylist> items) =>
      _saveList(_playlistsKey, items, (p) => p.toJson());

  List<SavedAlbum> loadLikedAlbums() => _loadList(_albumsKey, SavedAlbum.fromJson);
  Future<void> saveLikedAlbums(List<SavedAlbum> items) =>
      _saveList(_albumsKey, items, (a) => a.toJson());

  List<FollowedArtist> loadFollowedArtists() =>
      _loadList(_artistsKey, FollowedArtist.fromJson);
  Future<void> saveFollowedArtists(List<FollowedArtist> items) =>
      _saveList(_artistsKey, items, (a) => a.toJson());

  List<PlayRecord> loadPlayHistory() => _loadList(_playHistoryKey, PlayRecord.fromJson);
  Future<void> savePlayHistory(List<PlayRecord> items) =>
      _saveList(_playHistoryKey, items.take(500).toList(), (r) => r.toJson());

  String loadBackendUrl() =>
      _prefs.getString(_backendUrlKey) ?? AppConfig.defaultBackendUrl;
  Future<void> saveBackendUrl(String url) =>
      _prefs.setString(_backendUrlKey, url.trim());

  String loadQuality() => _prefs.getString(_qualityKey) ?? 'adaptive';
  Future<void> saveQuality(String quality) =>
      _prefs.setString(_qualityKey, quality);

  String loadSpatialMode() => _prefs.getString(_spatialKey) ?? 'dolby_atmos';
  Future<void> saveSpatialMode(String mode) =>
      _prefs.setString(_spatialKey, mode);

  bool loadLifelikeFirstSeconds() => _prefs.getBool(_lifelikeKey) ?? true;
  Future<void> saveLifelikeFirstSeconds(bool val) =>
      _prefs.setBool(_lifelikeKey, val);

  String loadLyricsProvider() => _prefs.getString(_lyricsProviderKey) ?? 'ytmusic';
  Future<void> saveLyricsProvider(String provider) =>
      _prefs.setString(_lyricsProviderKey, provider);

  double loadBlurIntensity() => _prefs.getDouble(_blurKey) ?? 1.0;
  Future<void> saveBlurIntensity(double value) =>
      _prefs.setDouble(_blurKey, value.clamp(0.2, 1.8));

  int loadCrossfadeSeconds() => _prefs.getInt(_crossfadeKey) ?? 0;
  Future<void> saveCrossfadeSeconds(int seconds) =>
      _prefs.setInt(_crossfadeKey, seconds.clamp(0, 12));

  bool loadEqEnabled() => _prefs.getBool(_eqEnabledKey) ?? false;
  Future<void> saveEqEnabled(bool enabled) =>
      _prefs.setBool(_eqEnabledKey, enabled);

  String loadEqPreset() => _prefs.getString(_eqPresetKey) ?? 'Flat';
  Future<void> saveEqPreset(String preset) =>
      _prefs.setString(_eqPresetKey, preset);

  List<double> loadEqBands() {
    final raw = _prefs.getString(_eqBandsKey);
    if (raw == null || raw.isEmpty) return const [0, 0, 0, 0, 0];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list.map((e) => (e as num).toDouble()).take(5).toList();
    } catch (_) {
      return const [0, 0, 0, 0, 0];
    }
  }

  Future<void> saveEqBands(List<double> bands) =>
      _prefs.setString(_eqBandsKey, jsonEncode(bands));

  String loadYtMusicCookie() => _prefs.getString(_ytCookieKey) ?? '';
  Future<void> saveYtMusicCookie(String cookie) =>
      _prefs.setString(_ytCookieKey, cookie.trim());

  int loadCacheBudgetMb() => _prefs.getInt(_cacheBudgetKey) ?? 512;
  Future<void> saveCacheBudgetMb(int mb) =>
      _prefs.setInt(_cacheBudgetKey, mb.clamp(128, 4096));

  String exportBackupJson() {
    final payload = {
      'app': 'musica',
      'version': 1,
      'exported_at': DateTime.now().toIso8601String(),
      'liked': loadLiked().map((t) => t.toJson()).toList(),
      'disliked': loadDisliked().map((t) => t.toJson()).toList(),
      'downloaded': loadDownloaded().map((t) => t.toJson()).toList(),
      'recent': loadRecent().map((t) => t.toJson()).toList(),
      'playlists': loadPlaylists().map((p) => p.toJson()).toList(),
      'liked_albums': loadLikedAlbums().map((a) => a.toJson()).toList(),
      'followed_artists': loadFollowedArtists().map((a) => a.toJson()).toList(),
      'play_history': loadPlayHistory().map((r) => r.toJson()).toList(),
      'settings': {
        'audio_quality': loadQuality(),
        'spatial_mode': loadSpatialMode(),
        'lifelike_first_seconds': loadLifelikeFirstSeconds(),
        'lyrics_provider': loadLyricsProvider(),
        'blur_intensity': loadBlurIntensity(),
        'crossfade_seconds': loadCrossfadeSeconds(),
        'eq_enabled': loadEqEnabled(),
        'eq_preset': loadEqPreset(),
        'eq_bands': loadEqBands(),
      },
    };
    return jsonEncode(payload);
  }

  Future<bool> importBackupJson(String raw) async {
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      if (data['liked'] is List) {
        final items = (data['liked'] as List)
            .whereType<Map<String, dynamic>>()
            .map(Track.fromJson)
            .toList();
        await saveLiked(items);
      }
      if (data['playlists'] is List) {
        final items = (data['playlists'] as List)
            .whereType<Map<String, dynamic>>()
            .map(LocalPlaylist.fromJson)
            .toList();
        await savePlaylists(items);
      }
      if (data['play_history'] is List) {
        final items = (data['play_history'] as List)
            .whereType<Map<String, dynamic>>()
            .map(PlayRecord.fromJson)
            .toList();
        await savePlayHistory(items);
      }
      if (data['followed_artists'] is List) {
        final items = (data['followed_artists'] as List)
            .whereType<Map<String, dynamic>>()
            .map(FollowedArtist.fromJson)
            .toList();
        await saveFollowedArtists(items);
      }
      if (data['liked_albums'] is List) {
        final items = (data['liked_albums'] as List)
            .whereType<Map<String, dynamic>>()
            .map(SavedAlbum.fromJson)
            .toList();
        await saveLikedAlbums(items);
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  List<Track> _loadTrackList(String key) => _loadList(key, Track.fromJson);
  Future<void> _saveTrackList(String key, List<Track> tracks) =>
      _saveList(key, tracks, (t) => t.toJson());

  List<T> _loadList<T>(
    String key,
    T Function(Map<String, dynamic>) fromJson,
  ) {
    final raw = _prefs.getString(key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list.whereType<Map<String, dynamic>>().map(fromJson).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _saveList<T>(
    String key,
    List<T> items,
    Map<String, dynamic> Function(T) toJson,
  ) async {
    final encoded = jsonEncode(items.map(toJson).toList());
    await _prefs.setString(key, encoded);
  }
}
