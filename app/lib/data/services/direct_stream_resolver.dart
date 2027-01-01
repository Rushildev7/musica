import 'package:youtube_explode_dart/youtube_explode_dart.dart';

/// Resolves playable YouTube Music audio streams directly from the user's phone IP.
/// Avoids cloud datacenter bot checks and starts playback much faster than proxying.
class DirectStreamResolver {
  DirectStreamResolver._();

  static final YoutubeExplode _yt = YoutubeExplode();
  static final Map<String, ({String url, DateTime expiresAt})> _cache = {};

  static Future<String?> resolveAudioUrl(
    String videoId, {
    String quality = 'adaptive',
  }) async {
    final cacheKey = '$videoId|$quality';
    final cached = _cache[cacheKey];
    if (cached != null && cached.expiresAt.isAfter(DateTime.now())) {
      return cached.url;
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

      final url = chosen.url.toString();
      _cache[cacheKey] = (
        url: url,
        expiresAt: DateTime.now().add(const Duration(minutes: 25)),
      );
      return url;
    } catch (_) {
      return null;
    }
  }
}
