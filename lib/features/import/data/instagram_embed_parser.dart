import 'dart:convert';

class InstagramEmbedInfo {
  const InstagramEmbedInfo({
    this.caption,
    this.author,
    this.suggestedTitle,
  });

  final String? caption;
  final String? author;
  final String? suggestedTitle;
}

/// Extrait caption / auteur depuis la page d'embed publique Instagram.
class InstagramEmbedParser {
  InstagramEmbedParser._();

  static final _captionBlock = RegExp(
    r'<div class="Caption"[^>]*>([\s\S]*?)<div class="CaptionComments"',
    caseSensitive: false,
  );

  static final _username = RegExp(
    r'<a class="CaptionUsername"[^>]*>([^<]+)</a>',
    caseSensitive: false,
  );

  static final _jsonCaptionDouble = RegExp(
    r'edge_media_to_caption\\":\{\\"edges\\":\[\{\\"node\\":\{\\"text\\":\\"(.*?)\\"',
  );

  static final _jsonCaptionSingle = RegExp(
    r'"edge_media_to_caption"\s*:\s*\{\s*"edges"\s*:\s*\[\s*\{\s*"node"\s*:\s*\{\s*"text"\s*:\s*"(.*?)"',
  );

  static final _jsonUsername = RegExp(
    r'\\"username\\":\\"([A-Za-z0-9._]+)\\"',
  );

  static final _ogDescription = RegExp(
    r'<meta[^>]+property="og:description"[^>]+content="([\s\S]*?)"',
    caseSensitive: false,
  );

  static final _ogDescriptionAlt = RegExp(
    r'<meta[^>]+content="([\s\S]*?)"[^>]+property="og:description"',
    caseSensitive: false,
  );

  static InstagramEmbedInfo parseHtml(String html) {
    final author = _author(html);
    final caption = _captionFromDiv(html) ??
        _captionFromJson(html) ??
        _captionFromOg(html);
    return InstagramEmbedInfo(
      caption: caption,
      author: author ?? _authorFromOg(html),
      suggestedTitle: suggestedTitleFromCaption(caption),
    );
  }

  static String? suggestedTitleFromCaption(String? caption) {
    if (caption == null) return null;
    final first = caption
        .split(RegExp(r'\n+'))
        .map((l) => l.trim())
        .firstWhere((l) => l.isNotEmpty, orElse: () => '');
    if (first.isEmpty || first.length > 80) return null;
    if (first.startsWith('http')) return null;
    return first;
  }

  static String? _author(String html) {
    final fromLink = _username.firstMatch(html)?.group(1)?.trim();
    if (fromLink != null && fromLink.isNotEmpty) {
      return decodeHtmlEntities(fromLink);
    }
    return _jsonUsername.firstMatch(html)?.group(1);
  }

  static String? _authorFromOg(String html) {
    final raw = _ogDescription.firstMatch(html)?.group(1) ??
        _ogDescriptionAlt.firstMatch(html)?.group(1);
    if (raw == null) return null;
    final decoded = decodeHtmlEntities(raw);
    final match = RegExp(r' - ([A-Za-z0-9._]+) on ').firstMatch(decoded);
    return match?.group(1);
  }

  static String? _captionFromDiv(String html) {
    final block = _captionBlock.firstMatch(html)?.group(1);
    if (block == null) return null;
    var body = block.replaceFirst(_username, '');
    body = body.replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n');
    body = body.replaceAll(RegExp(r'<[^>]+>'), '');
    body = decodeHtmlEntities(body);
    body = body.replaceAll(RegExp(r'[ \t]+\n'), '\n');
    body = body.replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
    return body.isEmpty ? null : body;
  }

  static String? _captionFromJson(String html) {
    final raw = _jsonCaptionDouble.firstMatch(html)?.group(1) ??
        _jsonCaptionSingle.firstMatch(html)?.group(1);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode('"$raw"');
      if (decoded is! String) return null;
      final text = decoded.trim();
      return text.isEmpty ? null : text;
    } catch (_) {
      return null;
    }
  }

  static String? _captionFromOg(String html) {
    final raw = _ogDescription.firstMatch(html)?.group(1) ??
        _ogDescriptionAlt.firstMatch(html)?.group(1);
    if (raw == null) return null;
    final decoded = decodeHtmlEntities(raw);
    final quoted = RegExp(r'"([\s\S]+)"\s*$').firstMatch(decoded)?.group(1) ??
        RegExp(r'“([\s\S]+)”\s*$').firstMatch(decoded)?.group(1);
    final text = (quoted ?? decoded).trim();
    if (text.isEmpty) return null;
    if (text.startsWith('Watch') && text.length < 40) return null;
    return text;
  }
}

String htmlToPlainText(String html) {
  var t = html.replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n');
  t = t.replaceAll(RegExp(r'</p>', caseSensitive: false), '\n');
  t = t.replaceAll(RegExp(r'<li>', caseSensitive: false), '• ');
  t = t.replaceAll(RegExp(r'<[^>]+>'), '');
  t = decodeHtmlEntities(t);
  t = t.replaceAll(RegExp(r'[ \t]+\n'), '\n');
  t = t.replaceAll(RegExp(r'\n{3,}'), '\n\n');
  return t.trim();
}

String decodeHtmlEntities(String input) {
  var s = input
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&apos;', "'")
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>');
  s = s.replaceAllMapped(RegExp(r'&#(\d+);'), (m) {
    final code = int.tryParse(m.group(1)!);
    if (code == null) return m.group(0)!;
    return String.fromCharCode(code);
  });
  s = s.replaceAllMapped(RegExp(r'&#x([0-9a-fA-F]+);'), (m) {
    final code = int.tryParse(m.group(1)!, radix: 16);
    if (code == null) return m.group(0)!;
    return String.fromCharCode(code);
  });
  return s;
}
