import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/track.dart';

class MusicaApiClient {
  final String baseUrl;
  final String ytMusicCookie;
  final http.Client _client;

  MusicaApiClient({
    required this.baseUrl,
    this.ytMusicCookie = '',
    http.Client? client,
  }) : _client = client ?? http.Client();

  Map<String, String> get _authHeaders => ytMusicCookie.trim().isNotEmpty
      ? {'X-YTMusic-Cookie': ytMusicCookie.trim()}
      : const {};

  String get _normalizedBase => baseUrl.trim().replaceAll(RegExp(r'/+$'), '');

  Uri _uri(String path, [Map<String, String>? query]) {
    return Uri.parse('$_normalizedBase$path').replace(queryParameters: query);
  }

  /// Direct HTTP Range-enabled audio proxy URL for ExoPlayer (Android) & AVPlayer (iOS).
  String audioProxyUrl(String videoId, {String quality = 'adaptive'}) {
    return _uri('/api/stream/$videoId/proxy', {'quality': quality}).toString();
  }

  Future<bool> checkHealth() async {
    try {
      final resp = await _client
          .get(_uri('/api/health'))
          .timeout(const Duration(seconds: 5));
      return resp.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<List<HomeShelf>> getHome({bool refresh = false, String? mood}) async {
    final params = <String, String>{};
    if (refresh) params['refresh'] = 'true';
    if (mood != null && mood.isNotEmpty && mood.toLowerCase() != 'all') {
      params['mood'] = mood.toLowerCase();
    }
    final resp = await _client
        .get(_uri('/api/home', params.isEmpty ? null : params))
        .timeout(const Duration(seconds: 25));
    if (resp.statusCode != 200) {
      throw Exception('Failed to load home (${resp.statusCode})');
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    final rawShelves = (data['shelves'] as List<dynamic>?) ?? const [];
    return rawShelves
        .whereType<Map<String, dynamic>>()
        .map(HomeShelf.fromJson)
        .toList();
  }

  Future<List<Track>> search(
    String query, {
    String filter = 'songs',
    int limit = 25,
  }) async {
    final resp = await _client
        .get(_uri('/api/search', {
          'q': query,
          'filter': filter,
          'limit': '$limit',
        }))
        .timeout(const Duration(seconds: 20));
    if (resp.statusCode != 200) {
      throw Exception('Search failed (${resp.statusCode})');
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    final rawResults = (data['results'] as List<dynamic>?) ?? const [];
    return rawResults
        .whereType<Map<String, dynamic>>()
        .map(Track.fromJson)
        .toList();
  }

  Future<List<Track>> getWatchQueue(String videoId, {int limit = 20}) async {
    final resp = await _client
        .get(_uri('/api/watch/$videoId', {'limit': '$limit'}))
        .timeout(const Duration(seconds: 15));
    if (resp.statusCode != 200) {
      return const [];
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    final rawTracks = (data['tracks'] as List<dynamic>?) ?? const [];
    return rawTracks
        .whereType<Map<String, dynamic>>()
        .map(Track.fromJson)
        .toList();
  }

  Future<LyricsData> getLyrics(String videoId) async {
    final resp = await _client
        .get(_uri('/api/lyrics/$videoId'))
        .timeout(const Duration(seconds: 15));
    if (resp.statusCode != 200) {
      return LyricsData(videoId: videoId, hasLyrics: false);
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    return LyricsData.fromJson(data);
  }

  Future<AlbumDetailData?> getAlbum(String browseId) async {
    final resp = await _client
        .get(_uri('/api/album/$browseId'))
        .timeout(const Duration(seconds: 15));
    if (resp.statusCode != 200) return null;
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    return AlbumDetailData.fromJson(data);
  }

  Future<ArtistDetailData?> getArtist(String browseId) async {
    final resp = await _client
        .get(_uri('/api/artist/$browseId'))
        .timeout(const Duration(seconds: 15));
    if (resp.statusCode != 200) return null;
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    return ArtistDetailData.fromJson(data);
  }

  Future<List<ArtistSearchItem>> searchArtists(
    String query, {
    int limit = 20,
  }) async {
    final resp = await _client
        .get(_uri('/api/search/artists', {'q': query, 'limit': '$limit'}))
        .timeout(const Duration(seconds: 20));
    if (resp.statusCode != 200) return const [];
    final data = jsonDecode(resp.body) as List<dynamic>;
    return data
        .whereType<Map<String, dynamic>>()
        .map(ArtistSearchItem.fromJson)
        .toList();
  }

  Future<List<PlaylistSummary>> getMyPlaylists() async {
    final resp = await _client
        .get(_uri('/api/me/playlists'), headers: _authHeaders)
        .timeout(const Duration(seconds: 20));
    if (resp.statusCode != 200) {
      throw Exception('Auth failed (${resp.statusCode})');
    }
    final data = jsonDecode(resp.body) as List<dynamic>;
    return data
        .whereType<Map<String, dynamic>>()
        .map(PlaylistSummary.fromJson)
        .toList();
  }

  Future<List<Track>> getMyLikedSongs({int limit = 100}) async {
    final resp = await _client
        .get(_uri('/api/me/liked', {'limit': '$limit'}), headers: _authHeaders)
        .timeout(const Duration(seconds: 25));
    if (resp.statusCode != 200) {
      throw Exception('Auth failed (${resp.statusCode})');
    }
    final data = jsonDecode(resp.body) as List<dynamic>;
    return data.whereType<Map<String, dynamic>>().map(Track.fromJson).toList();
  }

  Future<LocalPlaylist?> fetchPlaylistForImport(String playlistId) async {
    final resp = await _client
        .get(_uri('/api/playlist/$playlistId'))
        .timeout(const Duration(seconds: 20));
    if (resp.statusCode != 200) return null;
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    final rawTracks = (data['tracks'] as List<dynamic>?) ?? const [];
    return LocalPlaylist(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: (data['title'] as String?) ?? 'Imported Playlist',
      tracks: rawTracks
          .whereType<Map<String, dynamic>>()
          .map(Track.fromJson)
          .toList(),
      createdAt: DateTime.now(),
    );
  }

  Future<List<Track>> tuneRadio({
    required String mood,
    required double energy,
    required double familiarity,
    required String language,
    String? seedQuery,
    int limit = 20,
  }) async {
    final resp = await _client
        .post(
          _uri('/api/radio/tune'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'mood': mood,
            'energy': energy,
            'familiarity': familiarity,
            'language': language,
            'seed_query': seedQuery,
            'limit': limit,
          }),
        )
        .timeout(const Duration(seconds: 25));
    if (resp.statusCode != 200) return const [];
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    final rawTracks = (data['tracks'] as List<dynamic>?) ?? const [];
    return rawTracks
        .whereType<Map<String, dynamic>>()
        .map(Track.fromJson)
        .toList();
  }

  Future<LocalPlaylist?> resolveLinesPlaylist({
    required String name,
    required List<String> lines,
  }) async {
    final resp = await _client
        .post(
          _uri('/api/playlist/resolve-lines'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'name': name, 'lines': lines}),
        )
        .timeout(const Duration(seconds: 60));
    if (resp.statusCode != 200) return null;
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    final rawTracks = (data['tracks'] as List<dynamic>?) ?? const [];
    return LocalPlaylist(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: (data['title'] as String?) ?? name,
      tracks: rawTracks
          .whereType<Map<String, dynamic>>()
          .map(Track.fromJson)
          .toList(),
      createdAt: DateTime.now(),
    );
  }

  Future<({List<String> translated, List<String> romanized})> translateLyrics({
    required List<String> lines,
    String targetLang = 'en',
  }) async {
    final resp = await _client
        .post(
          _uri('/api/lyrics/translate'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'lines': lines, 'target_lang': targetLang}),
        )
        .timeout(const Duration(seconds: 15));
    if (resp.statusCode != 200) {
      return (translated: lines, romanized: const <String>[]);
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    final translated = ((data['translated_lines'] as List<dynamic>?) ?? const [])
        .map((e) => e.toString())
        .toList();
    final romanized = ((data['romanized_lines'] as List<dynamic>?) ?? const [])
        .map((e) => e.toString())
        .toList();
    return (translated: translated, romanized: romanized);
  }
}
