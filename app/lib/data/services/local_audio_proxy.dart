import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:http/http.dart' as http;

/// Lightweight in-app HTTP loopback proxy running on `127.0.0.1`.
///
/// YouTube's `googlevideo.com` returns `403 Forbidden` for open-ended
/// `Range: bytes=0-` or un-ranged `GET` requests, while accepting bounded
/// `Range: bytes=start-end` requests with `206 Partial Content`.
///
/// This proxy converts ExoPlayer/AVPlayer's open-ended requests into smooth
/// sequential 512 KB bounded upstream Range chunks — eliminating `403` errors
/// completely and enabling instant start + smooth seeking on Android & iOS.
class LocalAudioProxy {
  LocalAudioProxy._();

  static const int _chunkSize = 512 * 1024; // 512 KB per bounded Range request

  static HttpServer? _server;
  static int? _port;
  static final Map<
      String,
      ({
        String url,
        Map<String, String> headers,
        String mimeType,
        int? contentLength,
      })> _routes = {};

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
      unawaited(_handleChunkedProxy(req, target));
    }
  }

  static Future<void> _handleChunkedProxy(
    HttpRequest req,
    ({
      String url,
      Map<String, String> headers,
      String mimeType,
      int? contentLength,
    }) target,
  ) async {
    final client = http.Client();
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
        // Probe exact length with a tiny bounded Range request
        final probeReq = http.Request('GET', uri)
          ..headers.addAll(target.headers)
          ..headers['Range'] = 'bytes=0-1023';
        final probeResp = await client.send(probeReq);
        final cr = probeResp.headers['content-range']; // bytes 0-1023/2225287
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

      var offset = start;
      while (offset <= end) {
        final chunkEnd = math.min(offset + _chunkSize - 1, end);
        final chunkReq = http.Request('GET', uri)
          ..headers.addAll(target.headers)
          ..headers['Range'] = 'bytes=$offset-$chunkEnd';
        final chunkResp = await client.send(chunkReq);
        if (chunkResp.statusCode != 200 && chunkResp.statusCode != 206) {
          break;
        }
        await for (final bytes in chunkResp.stream) {
          req.response.add(bytes);
        }
        offset = chunkEnd + 1;
      }
      await req.response.close();
    } catch (_) {
      try {
        await req.response.close();
      } catch (_) {}
    } finally {
      client.close();
    }
  }
}
