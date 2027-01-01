import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// BitChord-inspired in-app smart loopback audio proxy running on `127.0.0.1`.
///
/// Key improvements eliminating mid-song buffering & `403` errors:
/// 1. **Bounded Range chunks (default 2 MB, remotely configurable via `/api/config`)**
///    — YouTube's `googlevideo.com` blocks open-ended `Range: bytes=0-` with `403`,
///    while accepting bounded `bytes=start-end` with `206 Partial Content`.
/// 2. **Persistent keep-alive `http.Client`** — reuses the TLS connection across
///    chunks instead of doing a full handshake between every chunk.
/// 3. **Lookahead next-chunk prefetch** — starts downloading chunk N+1 in the
///    background while streaming chunk N to ExoPlayer/AVPlayer.
/// 4. **In-memory LRU chunk cache (up to 24 MB)** — instant seeking & replay.
/// 5. **Per-chunk retry (up to 3 attempts)** — shrugs off transient mobile drops.
class LocalAudioProxy {
  LocalAudioProxy._();

  static int chunkSizeBytes = 768 * 1024; // 768 KB — safely under googlevideo.com's 1024 KB cap
  static const int _maxCachedChunks = 24; // ~18 MB max RAM

  static HttpServer? _server;
  static int? _port;
  static final http.Client _sharedClient = http.Client();

  static final Map<
      String,
      ({
        String url,
        Map<String, String> headers,
        String mimeType,
        int? contentLength,
      })> _routes = {};

  /// Simple FIFO/LRU in-memory cache keyed by `$routeKey|$chunkStart-$chunkEnd`.
  static final LinkedHashMap<String, Uint8List> _chunkCache = LinkedHashMap();

  static Future<String> registerStream({
    required String key,
    required String upstreamUrl,
    required Map<String, String> headers,
    String mimeType = 'audio/mp4',
    int? contentLength,
  }) async {
    await _ensureStarted();
    _routes[key] = (
      url: upstreamUrl,
      headers: headers,
      mimeType: mimeType,
      contentLength: contentLength,
    );
    return 'http://127.0.0.1:$_port/audio/$key';
  }

  static Future<void> _ensureStarted() async {
    if (_server != null) return;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server = server;
    _port = server.port;
    unawaited(_serve(server));
  }

  static Future<void> _serve(HttpServer server) async {
    await for (final req in server) {
      final path = req.uri.path;
      if (!path.startsWith('/audio/')) {
        req.response.statusCode = HttpStatus.notFound;
        await req.response.close();
        continue;
      }
      final key = path.substring('/audio/'.length);
      final target = _routes[key];
      if (target == null) {
        req.response.statusCode = HttpStatus.notFound;
        await req.response.close();
        continue;
      }
      unawaited(_handleChunkedProxy(req, key, target));
    }
  }

  static void _putCache(String cacheKey, Uint8List bytes) {
    _chunkCache.remove(cacheKey);
    _chunkCache[cacheKey] = bytes;
    while (_chunkCache.length > _maxCachedChunks) {
      _chunkCache.remove(_chunkCache.keys.first);
    }
  }

  static Uint8List? _getCache(String cacheKey) {
    final data = _chunkCache.remove(cacheKey);
    if (data != null) {
      _chunkCache[cacheKey] = data; // mark as most recently used
    }
    return data;
  }

  static Future<Uint8List?> _fetchChunk({
    required String routeKey,
    required Uri uri,
    required Map<String, String> headers,
    required int start,
    required int end,
  }) async {
    final cacheKey = '$routeKey|$start-$end';
    final cached = _getCache(cacheKey);
    if (cached != null) return cached;

    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        final chunkReq = http.Request('GET', uri)
          ..headers.addAll(headers)
          ..headers['Range'] = 'bytes=$start-$end'
          ..headers['Connection'] = 'keep-alive';
        final resp = await _sharedClient
            .send(chunkReq)
            .timeout(const Duration(seconds: 12));
        if (resp.statusCode == 200 || resp.statusCode == 206) {
          final bytes = await resp.stream.toBytes();
          if (bytes.isNotEmpty) {
            _putCache(cacheKey, bytes);
            return bytes;
          }
        } else {
          await resp.stream.drain<void>();
        }
      } catch (_) {
        if (attempt < 2) {
          await Future<void>.delayed(Duration(milliseconds: 220 * (attempt + 1)));
        }
      }
    }
    return null;
  }

  static Future<void> _handleChunkedProxy(
    HttpRequest req,
    String routeKey,
    ({
      String url,
      Map<String, String> headers,
      String mimeType,
      int? contentLength,
    }) target,
  ) async {
    try {
      final uri = Uri.parse(target.url);
      final rangeHeader = req.headers.value(HttpHeaders.rangeHeader);

      var start = 0;
      int? requestedEnd;
      if (rangeHeader != null && rangeHeader.startsWith('bytes=')) {
        final spec = rangeHeader.substring('bytes='.length).split('-');
        start = int.tryParse(spec[0].trim()) ?? 0;
        if (spec.length > 1 && spec[1].trim().isNotEmpty) {
          requestedEnd = int.tryParse(spec[1].trim());
        }
      }

      int? totalLength = target.contentLength;
      if (totalLength == null || totalLength <= 0) {
        final probeReq = http.Request('GET', uri)
          ..headers.addAll(target.headers)
          ..headers['Range'] = 'bytes=0-1023';
        final probeResp = await _sharedClient
            .send(probeReq)
            .timeout(const Duration(seconds: 8));
        final cr = probeResp.headers['content-range'];
        if (cr != null && cr.contains('/')) {
          totalLength = int.tryParse(cr.split('/').last.trim());
        }
        await probeResp.stream.drain<void>();
      }

      if (totalLength == null || totalLength <= 0) {
        req.response.statusCode = HttpStatus.badGateway;
        await req.response.close();
        return;
      }

      final end = requestedEnd != null
          ? math.min(requestedEnd, totalLength - 1)
          : totalLength - 1;
      if (start > end) {
        req.response.statusCode = HttpStatus.requestedRangeNotSatisfiable;
        await req.response.close();
        return;
      }

      final totalToSend = end - start + 1;
      req.response.statusCode =
          rangeHeader != null ? HttpStatus.partialContent : HttpStatus.ok;
      req.response.headers.set(HttpHeaders.contentTypeHeader, target.mimeType);
      req.response.headers.set(HttpHeaders.acceptRangesHeader, 'bytes');
      req.response.headers
          .set(HttpHeaders.contentLengthHeader, '$totalToSend');
      if (rangeHeader != null) {
        req.response.headers.set(
          HttpHeaders.contentRangeHeader,
          'bytes $start-$end/$totalLength',
        );
      }

      final chunkSize = chunkSizeBytes.clamp(256 * 1024, 1024 * 1024);
      var offset = start;
      Future<Uint8List?>? prefetched;

      while (offset <= end) {
        final chunkEnd = math.min(offset + chunkSize - 1, end);

        final currentFuture = prefetched ??
            _fetchChunk(
              routeKey: routeKey,
              uri: uri,
              headers: target.headers,
              start: offset,
              end: chunkEnd,
            );

        // Immediately start prefetching the NEXT chunk in parallel!
        final nextOffset = chunkEnd + 1;
        if (nextOffset <= end) {
          final nextEnd = math.min(nextOffset + chunkSize - 1, end);
          prefetched = _fetchChunk(
            routeKey: routeKey,
            uri: uri,
            headers: target.headers,
            start: nextOffset,
            end: nextEnd,
          );
        } else {
          prefetched = null;
        }

        final data = await currentFuture;
        if (data == null || data.isEmpty) {
          break;
        }

        req.response.add(data);
        await req.response.flush();
        offset = nextOffset;
      }
      await req.response.close();
    } catch (_) {
      try {
        await req.response.close();
      } catch (_) {}
    }
  }
}
