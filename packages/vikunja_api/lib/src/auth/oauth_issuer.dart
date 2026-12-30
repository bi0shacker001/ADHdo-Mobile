import 'package:vikunja_domain/vikunja_domain.dart';

/// The web frontend a sign-in opens: the advertised `frontend_url`, or the
/// server root without one, or when an https server advertises an http one.
/// Never downgrades an https server's sign-in page, e.g. for a stale
/// `service.publicurl` behind a TLS proxy. Upgrading the advertised URL
/// instead could hit a port without TLS.
Uri oauthFrontendFor(ServerConnection connection) {
  final advertised = connection.info.frontendUrl;
  return advertised == null ||
          (connection.rootUri.isScheme('https') &&
              !advertised.isScheme('https'))
      ? connection.rootUri
      : advertised;
}

/// The issuer the callback of a sign-in at [connection] must name in `iss`,
/// exactly as `/info` reported it, or null when the browser session must not
/// be shared with the sign-in (the legacy, ephemeral way).
///
/// Only when the server reports an `oauth_issuer` that is an absolute https
/// URL without user info, query or fragment, equal to the discovered
/// connection root up to one trailing slash, and the sign-in page that
/// actually opens ([oauthFrontendFor]) is that same root.
String? oauthSharedSessionIssuer(ServerConnection connection) {
  final issuer = connection.info.oauthIssuer;
  if (issuer == null) return null;
  final issuerUri = Uri.tryParse(issuer);
  if (issuerUri == null ||
      !_isPlainHttps(issuerUri) ||
      !_sameLocation(issuerUri, connection.rootUri) ||
      !_isPlainHttps(connection.rootUri)) {
    return null;
  }
  final frontend = oauthFrontendFor(connection);
  if (!_isPlainHttps(frontend) || !_sameLocation(frontend, issuerUri)) {
    return null;
  }
  return issuer;
}

bool _isPlainHttps(Uri uri) =>
    uri.isAbsolute &&
    uri.scheme == 'https' &&
    uri.host.isNotEmpty &&
    uri.userInfo.isEmpty &&
    !uri.authority.contains('@') &&
    !uri.hasQuery &&
    !uri.hasFragment;

// Scheme, host and effective port, and a path equal up to one trailing
// slash. Uri lower-cases scheme and host.
bool _sameLocation(Uri a, Uri b) =>
    a.scheme == b.scheme &&
    a.host == b.host &&
    a.port == b.port &&
    _withoutTrailingSlash(a.path) == _withoutTrailingSlash(b.path);

String _withoutTrailingSlash(String path) =>
    path.endsWith('/') ? path.substring(0, path.length - 1) : path;
