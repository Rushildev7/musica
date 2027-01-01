import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'audio_disk_cache.dart';
import 'direct_stream_resolver.dart';

/// BitChord-inspired streaming pass-through loopback proxy running on `127.0.0.1`.
///
/// Fixes glitchy playback & startup stalls by:
/// 1. **Streaming bytes immediately as they arrive** (never buffering a whole chunk
///    with `toBytes()` before sending byte 0 to ExoPlayer/AVPlayer).
/// 2. **Per-client bounded Range caps** (`1024 KB` for IOS/ANDROID, `512 KB` for
///    narrow clients) so `googlevideo.com` serves at line rate without `403`s.
/// 3. **Missing-tail retries** (mirrors BitChord `MAX_EMPTY_RANGES`).
/// 4. **Client refusal reporting** (`DirectStreamResolver.onPlaybackRefused`).
/// 5. **In-memory LRU chunk cache + background disk cache persistence** keyed by
///    `videoId` + **read-ahead queue prefetching**.
class LocalAudioProxy {
  LocalAudioProxy._();

  static int chunkSizeBytes = 768 * 1024;
  static const int _maxCachedChunks = 24;
  static const int _maxEmptyRanges = 3;
  static const int _maxChunkRetries = 3;

  static HttpServer? _server;
  static int? _port;
  static final http.Client _sharedClient = http.Client();

  static final Map<
      String,
      ({
        String videoId,
        String url,
        Map<String, String> headers,
        String mimeType,
        int? contentLength,
        int maxChunkBytes,
      })> _routes = {};

  static final LinkedHashMap<String, Uint8List> _chunkCache = LinkedHashMap();
  static final Set<String> _prefetching = {};

  static Future<String> registerStream({
    required String key,
    required String videoId,
    required String upstreamUrl,
    required Map<String, String> headers,
    String mimeType = 'audio/mp4',
    int? contentLength,
  }) async {
    await _ensureStarted();
    _routes[key] = (
      videoId: videoId,
      url: upstreamUrl,
      headers: headers,
      mimeType: mimeType,
      contentLength:
          contentLength ?? DirectStreamResolver.contentLengthFromQuery(upstreamUrl),
      maxChunkBytes: math.min(
        chunkSizeBytes,
        DirectStreamResolver.rangeBytesFor(upstreamUrl),
      ),
    );
    return 'http://127.0.0.1:$_port/audio/$key';
  }

  /// BitChord-style read-ahead: warms up the opening chunk of the next track in
  /// the queue so track transitions are instantaneous.
  static Future<void> prefetchOpening({
    required String key,
    required String videoId,
    required String upstreamUrl,
    required Map<String, String> headers,
    int? contentLength,
  }) async {
    final cacheKey = '$key|0';
    if (_chunkCache.keys.any((k) => k.startsWith('$key|0-')) ||
        _prefetching.contains(cacheKey)) {
      return;
    }
    _prefetching.add(cacheKey);
    try {
      final total = contentLength ??
          DirectStreamResolver.contentLengthFromQuery(upstreamUrl);
      final end = total != null && total > 0
          ? math.min(chunkSizeBytes - 1, total - 1)
          : (512 * 1024 - 1);
      final req = http.Request('GET', Uri.parse(upstreamUrl))
        ..headers.addAll(headers)
        ..headers['Range'] = 'bytes=0-$end';
      final resp =
          await _sharedClient.send(req).timeout(const Duration(seconds: 8));
      if (resp.statusCode == 200 || resp.statusCode == 206) {
        final bytes = await resp.stream.toBytes();
        if (bytes.isNotEmpty) {
          _putCache('$key|0-$end', bytes);
        }
      } else {
        DirectStreamResolver.onPlaybackRefused(upstreamUrl, resp.statusCode);
        await resp.stream.drain<void>();
      }
    } catch (_) {
    } finally {
      _prefetching.remove(cacheKey);
    }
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
      unawaited(_handleStreamingProxy(req, key, target));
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
      _chunkCache[cacheKey] = data;
    }
    return data;
  }

  static Future<void> _handleStreamingProxy(
    HttpRequest req,
    String routeKey,
    ({
      String videoId,
      String url,
      Map<String, String> headers,
      String mimeType,
      int? contentLength,
      int maxChunkBytes,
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
            .timeout(const Duration(seconds: 6));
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
      req.response.bufferOutput = false;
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

      final chunkSize = target.maxChunkBytes.clamp(256 * 1024, 1024 * 1024);
      final shouldPersistWhole = start == 0 && end == totalLength - 1 && totalLength <= 20 * 1024 * 1024;
      final wholeTrackBuffer = shouldPersistWhole ? BytesBuilder(copy: false) : null;

      var offset = start;
      var emptyRetries = 0;
      var clientDisconnected = false;

      while (offset <= end && !clientDisconnected) {
        final chunkEnd = math.min(offset + chunkSize - 1, end);
        final cacheKey = '$routeKey|$offset-$chunkEnd';
        final cached = _getCache(cacheKey);

        if (cached != null) {
          try {
            req.response.add(cached);
            await req.response.flush();
          } catch (_) {
            clientDisconnected = true;
            break;
          }
          wholeTrackBuffer?.add(cached);
          offset = chunkEnd + 1;
          emptyRetries = 0;
          continue;
        }

        // Retry transient upstream timeouts / resets from exact byte offset.
        var chunkCompleted = false;
        final chunkBuf = BytesBuilder(copy: false);
        final expectedChunkLen = chunkEnd - offset + 1;

        for (var attempt = 0; attempt < _maxChunkRetries && !clientDisconnected; attempt++) {
          if (attempt > 0) {
            await Future<void>.delayed(Duration(milliseconds: 150 * attempt));
          }
          if (offset > chunkEnd) {
            chunkCompleted = true;
            break;
          }

          var receivedThisAttempt = 0;
          try {
            final chunkReq = http.Request('GET', uri)
              ..headers.addAll(target.headers)
              ..headers['Range'] = 'bytes=$offset-$chunkEnd';
            final chunkResp = await _sharedClient
                .send(chunkReq)
                .timeout(const Duration(seconds: 12));

            if (chunkResp.statusCode != 200 && chunkResp.statusCode != 206) {
              debugPrint(
                '[MusicaProxy] REFUSED $routeKey bytes=$offset-$chunkEnd HTTP ${chunkResp.statusCode}',
              );
              DirectStreamResolver.onPlaybackRefused(
                target.url,
                chunkResp.statusCode,
              );
              await chunkResp.stream.drain<void>();
              if (chunkResp.statusCode == 403 || chunkResp.statusCode == 410) {
                break; // Refused permanently for this URL
              }
              continue;
            }

            // Pass-through streaming: forward every byte immediately as it arrives!
            await for (final data in chunkResp.stream) {
              try {
                req.response.add(data);
              } catch (_) {
                clientDisconnected = true;
                break;
              }
              chunkBuf.add(data);
              wholeTrackBuffer?.add(data);
              receivedThisAttempt += data.length;
              offset += data.length;
            }
            if (!clientDisconnected) {
              await req.response.flush();
            }

            if (receivedThisAttempt == 0) {
              debugPrint(
                '[MusicaProxy] EMPTY $routeKey bytes=$offset-$chunkEnd attempt=$attempt',
              );
              emptyRetries++;
              if (emptyRetries >= _maxEmptyRanges) break;
              continue;
            }
            emptyRetries = 0;

            if (offset > chunkEnd) {
              chunkCompleted = true;
              break;
            }
          } catch (e) {
            debugPrint(
              '[MusicaProxy] ERR $routeKey offset=$offset attempt=$attempt err=$e disconnected=$clientDisconnected',
            );
            if (clientDisconnected) break;
            // Otherwise retry from updated `offset` on next loop iteration.
          }
        }

        if (clientDisconnected) break;

        if (chunkCompleted && chunkBuf.length == expectedChunkLen) {
          _putCache(cacheKey, chunkBuf.takeBytes());
        } else if (!chunkCompleted && offset <= chunkEnd) {
          debugPrint(
            '[MusicaProxy] ABORT $routeKey offset=$offset/$end',
          );
          // Could not complete this chunk even after retries; abort cleanly.
          break;
        }
      }

      if (!clientDisconnected &&
          wholeTrackBuffer != null &&
          wholeTrackBuffer.length == totalLength) {
        unawaited(
          AudioDiskCache.putBytes(target.videoId, wholeTrackBuffer.takeBytes()),
        );
      }

      await req.response.close();
    } catch (_) {
      try {
        await req.response.close();
      } catch (_) {}
    }
  }
}
