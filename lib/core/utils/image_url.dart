import '../api/api_endpoints.dart';

/// Host of the API origin. Image URLs pointing at this host over plain
/// `http://` are upgraded to `https://`.
final String _apiHost = Uri.parse(ApiEndpoints.baseUrl).host;

/// Origin (scheme + host) of the API, used to prefix relative image paths.
final Uri _apiOrigin = Uri.parse(ApiEndpoints.baseUrl).replace(
  path: '',
  query: null,
  fragment: null,
);

/// Resolves an image URL coming from API data into a loadable URL.
///
/// - Absolute `http://` URLs whose host equals the API host are upgraded to
///   `https://`.
/// - Absolute `https://` URLs are returned unchanged.
/// - Absolute `http://` URLs for any other host are returned unchanged (their
///   hosts are expected to be listed in the security report).
/// - Relative paths are prefixed with the API origin over `https://`.
/// - Null/blank input returns [fallback].
String resolveImageUrl(String? url, {String fallback = ''}) {
  if (url == null || url.trim().isEmpty) return fallback;
  final trimmed = url.trim();

  final uri = Uri.tryParse(trimmed);
  final isAbsolute = uri != null && uri.hasScheme && uri.host.isNotEmpty;

  if (!isAbsolute) {
    final cleanPath = trimmed.startsWith('/') ? trimmed : '/$trimmed';
    return _apiOrigin.replace(path: cleanPath).toString();
  }

  if (uri.scheme == 'http' && uri.host == _apiHost) {
    return uri.replace(scheme: 'https').toString();
  }

  return trimmed;
}
