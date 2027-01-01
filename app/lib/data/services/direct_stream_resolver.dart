import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

class ResolvedStream {
  final String url;
  final int bitrateKbps;
  final String codecLabel;
  final Map<String, String> headers;
  final int? contentLength;

  const ResolvedStream({
    required this.url,
    required this.bitrateKbps,
    required this.codecLabel,
    this.headers = const {},
    this.contentLength,
  });
}

/// Ultra-fast direct client-side YouTube Music audio resolver.
/// Calls YouTube's InnerTube `/youtubei/v1/player` API directly from the phone's IP:
/// 1. ANDROID client (`20.10.38`) — returns direct playable m4a/opus URLs in <1s
/// 2. IOS client (`20.10.4`) — instant secondary fallback
/// 3. Public Piped API fallback
/// Also manages real offline `.m4a` audio downloads in app documents storage.
class DirectStreamResolver {
  DirectStreamResolver._();

  static final Map<String, ({ResolvedStream stream, DateTime expiresAt})> _cache = {};

  static const _innertubeClients = [
    (
      name: 'IOS',
      version: '20.10.4',
      userAgent:
          'com.google.ios.youtube/20.10.4 (iPhone16,2; U; CPU iOS 18_3_2 like Mac OS X;)',
    ),
    (
      name: 'ANDROID',
      version: '20.10.38',
      userAgent:
          'com.google.android.youtube/20.10.38 (Linux; U; Android 15) gzip',
    ),
  ];

  static const _pipedInstances = [
    'https://api.piped.private.coffee',
    'https://pipedapi.kavin.rocks',
    'https://pipedapi.tokhmi.xyz',
  ];

  static Future<ResolvedStream?> resolveAudioStream(
    String videoId, {
    String quality = 'adaptive',
  }) async {
    final cacheKey = '$videoId|$quality';
    final cached = _cache[cacheKey];
    if (cached != null && cached.expiresAt.isAfter(DateTime.now())) {
      return cached.stream;
    }

    // Layer 1 & 2: Direct InnerTube ANDROID & IOS clients (super fast, zero proxy)
    for (final client in _innertubeClients) {
      final resolved = await _tryInnerTubeClient(videoId, quality, client);
      if (resolved != null) {
        _cache[cacheKey] = (
          stream: resolved,
          expiresAt: DateTime.now().add(const Duration(minutes: 25)),
        );
        return resolved;
      }
    }

    // Layer 3: Public Piped API fallback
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
    ({String name, String version, String userAgent}) client,
  ) async {
    try {
      final resp = await http
          .post(
            Uri.parse('https://www.youtube.com/youtubei/v1/player?prettyPrint=false'),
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
      final audioFormats = adaptive
          .whereType<Map<String, dynamic>>()
          .where((f) {
            final mime = f['mimeType']?.toString() ?? '';
            final url = f['url']?.toString() ?? '';
            return mime.startsWith('audio/') && url.isNotEmpty;
          })
          .toList();

      if (audioFormats.isEmpty) return null;

      // Prefer audio/mp4 (m4a/AAC) for universal Android ExoPlayer + iOS AVPlayer support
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
      final contentLength = clenRaw is int
          ? clenRaw
          : int.tryParse(clenRaw?.toString() ?? '');

      return ResolvedStream(
        url: url,
        bitrateKbps: kbps,
        codecLabel: mime.contains('mp4') ? 'AAC' : 'Opus',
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
        final resp = await http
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

      final resp = await http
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
