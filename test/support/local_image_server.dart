import 'dart:convert';
import 'dart:io';

/// Serves the fixture photography over a real loopback HTTP server.
///
/// `CachedNetworkImage` goes through `flutter_cache_manager`, which speaks
/// real HTTP and writes real files. Faking `HttpClient` proved brittle, so
/// the images are published on `127.0.0.1` and the fixture URLs point there.
class LocalImageServer {
  LocalImageServer._(this._server, this._files);

  final HttpServer _server;

  /// Local file name (e.g. `img1.webp`) to the path on disk.
  final Map<String, String> _files;

  String get origin => 'http://${_server.address.host}:${_server.port}';

  /// URL for a local fixture image name, e.g. `img1.webp`.
  String urlFor(String fileName) => '$origin/images/$fileName';

  static Future<LocalImageServer> start() async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final files = <String, String>{};
    for (final entity in Directory('tool/images').listSync()) {
      if (entity is File) files[entity.uri.pathSegments.last] = entity.path;
    }

    final instance = LocalImageServer._(server, files);
    unawaited(instance._serve());
    return instance;
  }

  Future<void> _serve() async {
    await for (final request in _server) {
      try {
        final segments = request.uri.pathSegments;
        if (segments.length < 2 || segments.first != 'images') {
          request.response.statusCode = HttpStatus.notFound;
          await request.response.close();
          continue;
        }

        final path = _files[segments[1]];
        if (path == null) {
          request.response.statusCode = HttpStatus.notFound;
          await request.response.close();
          continue;
        }

        final bytes = await File(path).readAsBytes();
        request.response.statusCode = HttpStatus.ok;
        request.response.headers
          ..contentType = ContentType.parse(_contentTypeFor(segments[1]))
          ..contentLength = bytes.length
          ..set(HttpHeaders.cacheControlHeader, 'max-age=86400');
        request.response.add(bytes);
        await request.response.close();
      } catch (_) {
        try {
          request.response.statusCode = HttpStatus.internalServerError;
          await request.response.close();
        } catch (_) {
          // The client may already be gone; nothing useful to do.
        }
      }
    }
  }

  static String _contentTypeFor(String fileName) {
    final lower = fileName.toLowerCase();
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.png')) return 'image/png';
    return 'image/jpeg';
  }

  Future<void> stop() async {
    await _server.close(force: true);
  }
}

/// Local stand-in for `dart:async`'s `unawaited`, kept here so the support
/// library has a single import surface.
void unawaited(Future<void> future) {
  // Intentionally empty: the server loop is intentionally long-lived.
}

/// Writes [data] to [path] as pretty JSON, for debugging fixture output.
void writeJsonFile(String path, Object data) {
  File(path)
      .writeAsStringSync(const JsonEncoder.withIndent('  ').convert(data));
}
