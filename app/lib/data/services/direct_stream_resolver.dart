import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

class ResolvedStream {
  final String url;
  final int bitrateKbps;
  final String codecLabel;
  final Map<String, String> headers;

  const ResolvedStream({
    required this.url,
    required this.bitrateKbps,
    required this.codecLabel,
    this.headers = const {},
  });
}

/// Multi-layer client-side audio resolver running directly from the phone's IP:
/// 1. `youtube_explode_dart` 3.x (Android/iOS native YT extraction, fast & residential IP)
/// 2. Public Piped API fallback (if YouTube rotates cipher)
/// Also manages real offline `.m4a` audio downloads in app storage.
class DirectStreamResolver {
  DirectStreamResolver._();

  static final YoutubeExplode _yt = YoutubeExplode();
  static final Map<String, ({ResolvedStream stream, DateTime expiresAt})> _cache = {};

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

    // Layer 1: youtube_explode_dart 3.x (direct from device residential/mobile IP)
    final exploded = await _tryYoutubeExplode(videoId, quality);
    if (exploded != null) {
      _cache[cacheKey] = (
        stream: exploded,
        expiresAt: DateTime.now().add(const Duration(minutes: 25)),
      );
      return exploded;
    }

    // Layer 2: Public Piped instances fallback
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

  static Future<ResolvedStream?> _tryYoutubeExplode(
    String videoId,
    String quality,
  ) async {
    try {
      final manifest = await _yt.videos.streamsClient
          .getManifest(
            videoId,
            ytClients: [
              YoutubeApiClient.ios,
              YoutubeApiClient.androidVr,
              YoutubeApiClient.android,
            ],
          )
          .timeout(const Duration(seconds: 10));

      final audioStreams = manifest.audioOnly.toList();
      if (audioStreams.isEmpty) return null;

      // Prefer m4a/mp4 for universal ExoPlayer + AVPlayer compatibility
      final mp4Streams = audioStreams
          .where((s) => s.container == StreamContainer.mp4)
          .toList()
        ..sort((a, b) => a.bitrate.bitsPerSecond.compareTo(b.bitrate.bitsPerSecond));
      final candidates = mp4Streams.isNotEmpty
          ? mp4Streams
          : (audioStreams
            ..sort((a, b) => a.bitrate.bitsPerSecond.compareTo(b.bitrate.bitsPerSecond)));

      AudioOnlyStreamInfo chosen;
      switch (quality) {
        case 'low':
          chosen = candidates.first;
        case 'medium':
          chosen = candidates[candidates.length ~/ 2];
        default:
          chosen = candidates.last;
      }

      final kbps = (chosen.bitrate.bitsPerSecond / 1000).round();
      return ResolvedStream(
        url: chosen.url.toString(),
        bitrateKbps: kbps > 0 ? kbps : 128,
        codecLabel: chosen.container == StreamContainer.mp4 ? 'AAC' : 'Opus',
        headers: const {
          'User-Agent':
              'com.google.ios.youtube/19.29.1 (iPhone16,2; U; CPU iOS 17_5_1 like Mac OS X;)',
        },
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
            .timeout(const Duration(seconds: 6));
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
