import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

class ResolvedStream {
  final String url;
  final int bitrateKbps;
  final String codecLabel;

  const ResolvedStream({
    required this.url,
    required this.bitrateKbps,
    required this.codecLabel,
  });
}

/// Resolves playable YouTube Music audio streams directly from the user's phone IP
/// and handles real offline audio downloads into app documents storage.
class DirectStreamResolver {
  DirectStreamResolver._();

  static final YoutubeExplode _yt = YoutubeExplode();
  static final Map<String, ({ResolvedStream stream, DateTime expiresAt})> _cache = {};

  static Future<ResolvedStream?> resolveAudioStream(
    String videoId, {
    String quality = 'adaptive',
  }) async {
    final cacheKey = '$videoId|$quality';
    final cached = _cache[cacheKey];
    if (cached != null && cached.expiresAt.isAfter(DateTime.now())) {
      return cached.stream;
    }

    try {
      final manifest = await _yt.videos.streamsClient
          .getManifest(videoId)
          .timeout(const Duration(seconds: 12));
      final audioStreams = manifest.audioOnly.toList();
      if (audioStreams.isEmpty) return null;

      // Prefer m4a/mp4 for universal Android ExoPlayer + iOS AVPlayer compatibility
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
      final resolved = ResolvedStream(
        url: chosen.url.toString(),
        bitrateKbps: kbps > 0 ? kbps : 128,
        codecLabel: chosen.container == StreamContainer.mp4 ? 'AAC' : 'Opus',
      );
      _cache[cacheKey] = (
        stream: resolved,
        expiresAt: DateTime.now().add(const Duration(minutes: 25)),
      );
      return resolved;
    } catch (_) {
      return null;
    }
  }

  static Future<String?> resolveAudioUrl(
    String videoId, {
    String quality = 'adaptive',
  }) async {
    final s = await resolveAudioStream(videoId, quality: quality);
    return s?.url;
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

  /// Downloads actual audio bytes to local device storage for offline playback.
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
          .get(Uri.parse(targetUrl))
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
