class InstagramSharedContent {
  const InstagramSharedContent({
    required this.sourceUrl,
    this.shortcode,
    required this.isReel,
    this.sharedText,
  });

  final String sourceUrl;
  final String? shortcode;
  final bool isReel;
  final String? sharedText;

  bool get isImportablePost =>
      isReel || (shortcode != null && shortcode!.isNotEmpty && _isPostUrl(sourceUrl));
}

bool _isPostUrl(String url) {
  final path = Uri.tryParse(url)?.path ?? url;
  return InstagramShareParser._postPath.hasMatch(path);
}

class InstagramShareParser {
  InstagramShareParser._();

  static final _urlInText = RegExp(
    r'https?://(?:www\.)?(?:instagram\.com|instagr\.am)/[^\s<>"\)]+',
    caseSensitive: false,
  );

  static final _reelPath = RegExp(
    r'^/(?:reel|reels)/([A-Za-z0-9_-]+)/?$',
    caseSensitive: false,
  );

  static final _postPath = RegExp(
    r'^/p/([A-Za-z0-9_-]+)/?$',
    caseSensitive: false,
  );

  static final _trailingPunctuation = RegExp(r'[.,;:!?)>\]]+$');

  static bool isInstagramHost(String host) {
    final h = host.toLowerCase();
    return h == 'instagram.com' ||
        h == 'www.instagram.com' ||
        h == 'instagr.am' ||
        h == 'www.instagr.am';
  }

  static bool isInstagramUrl(String url) {
    final cleaned = url.trim();
    if (cleaned.isEmpty) return false;
    final uri = Uri.tryParse(cleaned);
    if (uri == null || uri.host.isEmpty) {
      final extracted = extractInstagramUrl(cleaned);
      return extracted != null;
    }
    return isInstagramHost(uri.host);
  }

  static bool isInstagramReelUrl(String url) {
    final cleaned = cleanInstagramUrl(url);
    if (cleaned == null) return false;
    final path = Uri.parse(cleaned).path;
    return _reelPath.hasMatch(path);
  }

  static String? extractShortcode(String url) {
    final cleaned = cleanInstagramUrl(url) ?? url.trim();
    final uri = Uri.tryParse(cleaned);
    if (uri == null) return null;
    final reel = _reelPath.firstMatch(uri.path);
    if (reel != null) return reel.group(1);
    final post = _postPath.firstMatch(uri.path);
    return post?.group(1);
  }

  static String? extractInstagramUrl(String text) {
    final matches = _urlInText
        .allMatches(text)
        .map((m) => m.group(0)!)
        .map(_trimTrailingPunctuation)
        .toList();
    if (matches.isEmpty) return null;

    String? reel;
    String? post;
    String? other;
    for (final raw in matches) {
      final cleaned = cleanInstagramUrl(raw);
      if (cleaned == null) continue;
      if (isInstagramReelUrl(cleaned)) {
        reel ??= cleaned;
      } else if (_postPath.hasMatch(Uri.parse(cleaned).path)) {
        post ??= cleaned;
      } else {
        other ??= cleaned;
      }
    }
    return reel ?? post ?? other;
  }

  static String? cleanInstagramUrl(String raw) {
    var s = _trimTrailingPunctuation(raw.trim());
    if (s.isEmpty) return null;
    final uri = Uri.tryParse(s);
    if (uri == null || uri.host.isEmpty || !isInstagramHost(uri.host)) {
      return null;
    }
    var path = uri.path.replaceAll(RegExp(r'/+'), '/');
    if (path.isEmpty) path = '/';
    if (!path.endsWith('/')) path = '$path/';
    return Uri(
      scheme: 'https',
      host: 'www.instagram.com',
      path: path,
    ).toString();
  }

  static InstagramSharedContent? parse(String? text) {
    if (text == null || text.trim().isEmpty) return null;
    final url = extractInstagramUrl(text);
    if (url == null) return null;
    final shortcode = extractShortcode(url);
    return InstagramSharedContent(
      sourceUrl: url,
      shortcode: shortcode,
      isReel: isInstagramReelUrl(url),
      sharedText: _sharedTextWithoutUrls(text),
    );
  }

  static String _trimTrailingPunctuation(String url) {
    return url.replaceAll(_trailingPunctuation, '');
  }

  static String? _sharedTextWithoutUrls(String text) {
    final stripped = text.replaceAll(_urlInText, '').replaceAll(RegExp(r'\s+'), ' ').trim();
    return stripped.isEmpty ? null : stripped;
  }
}
