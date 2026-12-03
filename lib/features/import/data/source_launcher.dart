import 'package:url_launcher/url_launcher.dart';

typedef UrlLaunch = Future<bool> Function(Uri uri, {LaunchMode mode});

/// Ouvre la publication d'origine. Android propose Instagram si l'application
/// est installée, sinon le navigateur.
class SourceLauncher {
  SourceLauncher._();

  static Future<bool> open(
    String url, {
    UrlLaunch? launch,
  }) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null || !(uri.isScheme('https') || uri.isScheme('http'))) {
      return false;
    }
    final opener = launch ?? _defaultLaunch;
    try {
      final opened = await opener(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (opened) return true;
    } catch (_) {}
    try {
      return await opener(uri, mode: LaunchMode.platformDefault);
    } catch (_) {
      return false;
    }
  }

  static Future<bool> _defaultLaunch(Uri uri, {LaunchMode mode = LaunchMode.platformDefault}) {
    return launchUrl(uri, mode: mode);
  }
}
