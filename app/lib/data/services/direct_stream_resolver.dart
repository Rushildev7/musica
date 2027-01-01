import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'local_audio_proxy.dart';

class ResolvedStream {
  final String url;
  final int bitrateKbps;
  final String codecLabel;
  final String clientName;
  final Map<String, String> headers;
  final int? contentLength;

  const ResolvedStream({
    required this.url,
    required this.bitrateKbps,
    required this.codecLabel,
    required this.clientName,
    this.headers = const {},
    this.contentLength,
  });
}

class _ClientConfig {
  final String name;
  final String version;
  final String userAgent;

  const _ClientConfig({
    required this.name,
    required this.version,
    required this.userAgent,
  });
}

/// BitChord-inspired direct YouTube Music audio resolver:
/// - `IOS (20.10.4)` & `ANDROID (20.10.38)` InnerTube clients (verified to return
///   direct plaintext `url` fields without requiring signatureCipher JS deciphering)
/// - Remote override via Render `GET /api/config`
/// - Client refusal retirement (`onPlaybackRefused`) when a client returns 403
/// - Direct `clen` query parameter extraction (zero extra probe round-trip)
/// - Per-client `rangeBytesFor(url)` caps (1 MB standard, 512 KB narrow)
/// - Keyed by `videoId` (never by expiring URL)
class DirectStreamResolver {
  DirectStreamResolver._();

  static final http.Client _sharedClient = http.Client();
  static final Map<String, ({ResolvedStream stream, DateTime expiresAt})> _cache = {};
  static final Map<String, DateTime> _retiredClients = {};
  static DateTime? _configLoadedAt;

  static List<_ClientConfig> _innertubeClients = const [
    _ClientConfig(
      name: 'IOS',
      version: '20.10.4',
      userAgent:
          'com.google.ios.youtube/20.10.4 (iPhone16,2; U; CPU iOS 18_3_2 like Mac OS X;)',
    ),
    _ClientConfig(
      name: 'ANDROID',
      version: '20.10.38',
      userAgent:
          'com.google.android.youtube/20.10.38 (Linux; U; Android 14; en_US; Pixel 8) gzip',
    ),
  ];

  static List<String> _pipedInstances = const [
    'https://api.piped.private.coffee',
    'https://pipedapi.kavin.rocks',
    'https://pipedapi.tokhmi.xyz',
  ];

  /// Mirror of BitChord's `SmartBufferProtocol.contentLengthFromQuery`.
  static int? contentLengthFromQuery(String url) {
    final uri = Uri.tryParse(url);
    final clen = uri?.queryParameters['clen'];
    if (clen == null) return null;
    final parsed = int.tryParse(clen);
    return (parsed != null && parsed > 0) ? parsed : null;
  }

  /// Mirror of BitChord's `PlayerClient.rangeBytesFor(url)`.
  static int rangeBytesFor(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.host.endsWith('googlevideo.com')) {
      return LocalAudioProxy.chunkSizeBytes;
    }
    final client = uri.queryParameters['c']?.toUpperCase() ?? '';
    if (client == 'ANDROID_VR' || client.startsWith('TVHTML5_SIMPLY')) {
      return 512 * 1024;
    }
    return 1024 * 1024;
  }

  /// Retires a client temporarily after a 403 refusal so the next resolve
  /// immediately rotates to a healthier client (BitChord `onPlaybackRefused`).
  static void onPlaybackRefused(String url, int statusCode) {
    if (statusCode != 403 && statusCode != 410) return;
    final uri = Uri.tryParse(url);
    final client = uri?.queryParameters['c']?.toUpperCase();
    if (client != null && client.isNotEmpty) {
      _retiredClients[client] = DateTime.now().add(const Duration(minutes: 5));
    }
  }

  static void invalidateVideo(String videoId) {
    _cache.removeWhere((k, _) => k.startsWith('$videoId|'));
  }

  static bool _isRetired(String clientName) {
    final until = _retiredClients[clientName.toUpperCase()];
    if (until == null) return false;
    if (DateTime.now().isAfter(until)) {
      _retiredClients.remove(clientName.toUpperCase());
      return false;
    }
    return true;
  }

  /// Fetches remote InnerTube client versions & proxy chunk size from `/api/config`.
  static Future<void> refreshRemoteConfig(String backendBaseUrl) async {
    if (_configLoadedAt != null &&
        DateTime.now().difference(_configLoadedAt!).inHours < 6) {
      return;
    }
    try {
      final clean = backendBaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
      final resp = await _sharedClient
          .get(Uri.parse('$clean/api/config'))
          .timeout(const Duration(seconds: 6));
      if (resp.statusCode != 200) return;
      final data = jsonDecode(resp.body) as Map<String, dynamic>;

      final chunkBytes = data['chunk_size_bytes'];
      if (chunkBytes is int && chunkBytes >= 256 * 1024) {
        LocalAudioProxy.chunkSizeBytes =
            chunkBytes.clamp(256 * 1024, 1024 * 1024);
      }

      final rawClients = data['innertube_clients'];
      if (rawClients is List && rawClients.isNotEmpty) {
        final parsed = rawClients
            .whereType<Map<String, dynamic>>()
            .where((c) =>
                (c['name']?.toString() ?? '').isNotEmpty &&
                (c['version']?.toString() ?? '').isNotEmpty &&
                (c['user_agent']?.toString() ?? '').isNotEmpty)
            .map(
              (c) => _ClientConfig(
                name: c['name'].toString(),
                version: c['version'].toString(),
                userAgent: c['user_agent'].toString(),
              ),
            )
            .toList();
        if (parsed.isNotEmpty) {
          _innertubeClients = parsed;
        }
      }

      final rawPiped = data['piped_instances'];
      if (rawPiped is List && rawPiped.isNotEmpty) {
        final parsed = rawPiped
            .map((e) => e.toString().trim())
            .where((s) => s.startsWith('http'))
            .toList();
        if (parsed.isNotEmpty) {
          _pipedInstances = parsed;
        }
      }

      _configLoadedAt = DateTime.now();
    } catch (_) {}
  }

  static Future<ResolvedStream?> resolveAudioStream(
    String videoId, {
    String quality = 'adaptive',
    bool forceRefresh = false,
  }) async {
    final cacheKey = '$videoId|$quality';
    if (!forceRefresh) {
      final cached = _cache[cacheKey];
      if (cached != null && cached.expiresAt.isAfter(DateTime.now())) {
        return cached.stream;
      }
    }

    // Try healthy clients first, then retired ones as last resort
    final ordered = [
      ..._innertubeClients.where((c) => !_isRetired(c.name)),
      ..._innertubeClients.where((c) => _isRetired(c.name)),
    ];

    for (final client in ordered) {
      final resolved = await _tryInnerTubeClient(videoId, quality, client);
      if (resolved != null) {
        _cache[cacheKey] = (
          stream: resolved,
          expiresAt: DateTime.now().add(const Duration(minutes: 25)),
        );
        return resolved;
      }
    }

    final piped = await _tryPipedFallback(videoId, quality);
    if (piped != null) {
      _cache[cacheKey] = (
        stream: piped,
        expiresAt: DateTime.now().add(const Duration(minutes: 25)),
      );
      return piped;
    }

    return null;
  }

  static Future<ResolvedStream?> _tryInnerTubeClient(
    String videoId,
    String quality,
    _ClientConfig client,
  ) async {
    try {
      final resp = await _sharedClient
          .post(
            Uri.parse(
              'https://www.youtube.com/youtubei/v1/player?prettyPrint=false',
            ),
            headers: {
              'Content-Type': 'application/json',
              'User-Agent': client.userAgent,
            },
            body: jsonEncode({
              'videoId': videoId,
              'racyCheckOk': true,
              'contentCheckOk': true,
              'context': {
                'client': {
                  'clientName': client.name,
                  'clientVersion': client.version,
                  'hl': 'en',
                  'gl': 'US',
                },
              },
            }),
          )
          .timeout(const Duration(seconds: 7));

      if (resp.statusCode != 200) return null;
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final streamingData = data['streamingData'];
      if (streamingData is! Map<String, dynamic>) return null;

      final adaptive =
          (streamingData['adaptiveFormats'] as List<dynamic>?) ?? const [];
      final audioFormats = adaptive.whereType<Map<String, dynamic>>().where((f) {
        final mime = f['mimeType']?.toString() ?? '';
        final url = f['url']?.toString() ?? '';
        return mime.startsWith('audio/') && url.isNotEmpty;
      }).toList();

      if (audioFormats.isEmpty) return null;

      final mp4 = audioFormats
          .where((f) => (f['mimeType']?.toString() ?? '').contains('audio/mp4'))
          .toList()
        ..sort((a, b) => ((a['bitrate'] as num?) ?? 0)
            .compareTo((b['bitrate'] as num?) ?? 0));
      final candidates = mp4.isNotEmpty
          ? mp4
          : (audioFormats
            ..sort((a, b) => ((a['bitrate'] as num?) ?? 0)
                .compareTo((b['bitrate'] as num?) ?? 0)));

      final chosen = switch (quality) {
        'low' => candidates.first,
        'medium' => candidates[candidates.length ~/ 2],
        _ => candidates.last,
      };

      final url = chosen['url'].toString();
      final mime = chosen['mimeType']?.toString() ?? '';
      final bps = ((chosen['bitrate'] as num?) ?? 128000).toDouble();
      final kbps = (bps / 1000).round().clamp(32, 512);
      final clenRaw = chosen['contentLength'];
      final contentLength = (clenRaw is int
              ? clenRaw
              : int.tryParse(clenRaw?.toString() ?? '')) ??
          contentLengthFromQuery(url);

      return ResolvedStream(
        url: url,
        bitrateKbps: kbps,
        codecLabel: mime.contains('mp4') ? 'AAC' : 'Opus',
        clientName: client.name,
        headers: {'User-Agent': client.userAgent},
        contentLength: contentLength,
      );
    } catch (_) {
      return null;
    }
  }

  static Future<ResolvedStream?> _tryPipedFallback(
    String videoId,
    String quality,
  ) async {
    for (final host in _pipedInstances) {
      try {
        final resp = await _sharedClient
            .get(Uri.parse('$host/streams/$videoId'))
            .timeout(const Duration(seconds: 5));
        if (resp.statusCode != 200) continue;
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final rawStreams = (data['audioStreams'] as List<dynamic>?) ?? const [];
        final parsed = rawStreams.whereType<Map<String, dynamic>>().toList();
        if (parsed.isEmpty) continue;

        final m4a = parsed
            .where((s) => (s['mimeType']?.toString() ?? '').contains('mp4'))
            .toList()
          ..sort((a, b) => ((a['bitrate'] as num?) ?? 0)
              .compareTo((b['bitrate'] as num?) ?? 0));
        final candidates = m4a.isNotEmpty
            ? m4a
            : (parsed
              ..sort((a, b) => ((a['bitrate'] as num?) ?? 0)
                  .compareTo((b['bitrate'] as num?) ?? 0)));

        final chosen = switch (quality) {
          'low' => candidates.first,
          'medium' => candidates[candidates.length ~/ 2],
          _ => candidates.last,
        };
        final url = chosen['url']?.toString();
        if (url == null || url.isEmpty) continue;
        final bps = ((chosen['bitrate'] as num?) ?? 128000).toDouble();
        return ResolvedStream(
          url: url,
          bitrateKbps: (bps / 1000).round().clamp(32, 512),
          codecLabel: (chosen['mimeType']?.toString() ?? '').contains('mp4')
              ? 'AAC'
              : 'Opus',
          clientName: 'PIPED',
          contentLength: contentLengthFromQuery(url),
        );
      } catch (_) {
        continue;
      }
    }
    return null;
  }

  static Future<Directory> _downloadsDir() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/musica_downloads');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  static Future<String?> localFilePathIfExists(String videoId) async {
    final dir = await _downloadsDir();
    final file = File('${dir.path}/$videoId.m4a');
    if (await file.exists() && await file.length() > 1024) {
      return file.path;
    }
    return null;
  }

  static Future<String?> downloadTrackAudio(
    String videoId, {
    String quality = 'high',
    String? fallbackUrl,
  }) async {
    try {
      final stream = await resolveAudioStream(videoId, quality: quality);
      final targetUrl = stream?.url ?? fallbackUrl;
      if (targetUrl == null) return null;

      final total = stream?.contentLength ?? contentLengthFromQuery(targetUrl);
      if (total != null && total > 0) {
        final sink = BytesBuilder(copy: false);
        const chunk = 512 * 1024;
        var offset = 0;
        while (offset < total) {
          final end = (offset + chunk - 1 < total) ? offset + chunk - 1 : total - 1;
          final r = await _sharedClient
              .get(
                Uri.parse(targetUrl),
                headers: {
                  ...?stream?.headers,
                  'Range': 'bytes=$offset-$end',
                },
              )
              .timeout(const Duration(seconds: 20));
          if (r.statusCode != 200 && r.statusCode != 206) return null;
          sink.add(r.bodyBytes);
          offset = end + 1;
        }
        final dir = await _downloadsDir();
        final file = File('${dir.path}/$videoId.m4a');
        await file.writeAsBytes(sink.takeBytes(), flush: true);
        return file.path;
      }

      final resp = await _sharedClient
          .get(Uri.parse(targetUrl), headers: stream?.headers)
          .timeout(const Duration(seconds: 90));
      if (resp.statusCode != 200 || resp.bodyBytes.isEmpty) return null;

      final dir = await _downloadsDir();
      final file = File('${dir.path}/$videoId.m4a');
      await file.writeAsBytes(resp.bodyBytes, flush: true);
      return file.path;
    } catch (_) {
      return null;
    }
  }

  static Future<void> deleteDownloadedFile(String videoId) async {
    try {
      final dir = await _downloadsDir();
      final file = File('${dir.path}/$videoId.m4a');
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
  }
}
