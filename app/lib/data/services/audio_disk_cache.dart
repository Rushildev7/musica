import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Auto-managed LRU on-disk audio cache modeled after BitChord's `AudioCache`
/// and `DynamicLruCacheEvictor`.
///
/// Keyed by `videoId` (never by expiring `googlevideo.com` URLs) so seeking,
/// replaying, and read-ahead preloading are instant and zero-network.
class AudioDiskCache {
  AudioDiskCache._();

  static const int defaultMaxBytes = 512 * 1024 * 1024; // 512 MB (~150 tracks)
  static int maxBytes = defaultMaxBytes;

  static Directory? _dir;

  static Future<Directory> _cacheDir() async {
    if (_dir != null && await _dir!.exists()) return _dir!;
    final tmp = await getTemporaryDirectory();
    final dir = Directory('${tmp.path}/musica_audio_cache');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    _dir = dir;
    return dir;
  }

  static Future<File> _fileFor(String videoId) async {
    final dir = await _cacheDir();
    return File('${dir.path}/$videoId.m4a');
  }

  /// Returns a complete cached audio file if present on disk, touching its mtime
  /// for LRU freshness.
  static Future<String?> getCompletePath(String videoId) async {
    try {
      final f = await _fileFor(videoId);
      if (await f.exists() && await f.length() > 32 * 1024) {
        // Touch modification time asynchronously for LRU tracking
        try {
          await f.setLastModified(DateTime.now());
        } catch (_) {}
        return f.path;
      }
    } catch (_) {}
    return null;
  }

  static Future<void> putBytes(String videoId, List<int> bytes) async {
    if (bytes.length < 32 * 1024) return;
    try {
      final f = await _fileFor(videoId);
      await f.writeAsBytes(bytes, flush: true);
      await _evictIfNeeded();
    } catch (_) {}
  }

  static Future<int> totalBytes() async {
    try {
      final dir = await _cacheDir();
      var total = 0;
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is File) {
          total += await entity.length();
        }
      }
      return total;
    } catch (_) {
      return 0;
    }
  }

  static Future<void> clearCache() async {
    try {
      final dir = await _cacheDir();
      if (await dir.exists()) {
        await for (final entity in dir.list(followLinks: false)) {
          if (entity is File) {
            await entity.delete();
          }
        }
      }
    } catch (_) {}
  }

  static Future<void> _evictIfNeeded() async {
    try {
      final dir = await _cacheDir();
      final entries = <({File file, int size, DateTime modified})>[];
      var total = 0;
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is File) {
          final stat = await entity.stat();
          entries.add((file: entity, size: stat.size, modified: stat.modified));
          total += stat.size;
        }
      }
      if (total <= maxBytes) return;
      entries.sort((a, b) => a.modified.compareTo(b.modified)); // oldest first
      for (final entry in entries) {
        if (total <= maxBytes) break;
        try {
          await entry.file.delete();
          total -= entry.size;
        } catch (_) {}
      }
    } catch (_) {}
  }
}
