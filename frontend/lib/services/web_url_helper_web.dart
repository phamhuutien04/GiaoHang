// ignore: deprecated_member_use
import 'dart:html' as html;

void clearBrowserQueryParams() {
  try {
    final uri = Uri.base;
    if (uri.queryParameters.containsKey('googleToken') ||
        uri.queryParameters.containsKey('googleError') ||
        uri.queryParameters.containsKey('googleLinked') ||
        uri.queryParameters.containsKey('googleLinkError') ||
        uri.queryParameters.containsKey('token')) {
      final cleanPath = uri.path.isEmpty ? '/' : uri.path;
      html.window.history.replaceState(null, '', cleanPath);
    }
  } catch (_) {}
}
