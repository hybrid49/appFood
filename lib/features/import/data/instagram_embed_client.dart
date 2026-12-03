import 'dart:convert';

import 'package:dio/dio.dart';

import 'instagram_embed_parser.dart';
import 'instagram_share_parser.dart';

class InstagramEmbedClient {
  InstagramEmbedClient({Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 15),
                receiveTimeout: const Duration(seconds: 20),
                followRedirects: true,
                validateStatus: (status) => status != null && status < 500,
                responseType: ResponseType.plain,
              ),
            );

  final Dio _dio;

  static const _userAgents = [
    // Un UA Android Chrome fait renvoyer à Instagram une page sans caption.
    'Mozilla/5.0',
    'facebookexternalhit/1.1 (+http://www.facebook.com/externalhit_uatext.php)',
  ];

  /// Page d'embed publique Instagram (pas d'API privée, pas de login).
  Future<InstagramEmbedInfo?> fetchCaption({
    required String sourceUrl,
    String? shortcode,
  }) async {
    final code =
        shortcode ?? InstagramShareParser.extractShortcode(sourceUrl);
    if (code == null || code.isEmpty) return null;

    final urls = <String>[
      'https://www.instagram.com/reel/$code/embed/captioned/',
      'https://www.instagram.com/p/$code/embed/captioned/',
      'https://www.instagram.com/reel/$code/',
    ];

    InstagramEmbedInfo? best;
    for (final ua in _userAgents) {
      for (final url in urls) {
        final info = await _fetchOne(url, ua);
        if (info == null) continue;
        if (info.caption != null && info.caption!.trim().isNotEmpty) {
          return info;
        }
        best ??= info;
      }
    }
    return best;
  }

  Future<InstagramEmbedInfo?> _fetchOne(String url, String userAgent) async {
    try {
      final response = await _dio.get<dynamic>(
        url,
        options: Options(
          headers: {
            'User-Agent': userAgent,
            'Accept': 'text/html,application/xhtml+xml;q=0.9,*/*;q=0.8',
            'Accept-Language': 'fr-FR,fr;q=0.9,en;q=0.8',
          },
          responseType: ResponseType.bytes,
        ),
      );
      final data = response.data;
      if (data == null) return null;
      final html = data is List<int>
          ? utf8.decode(data, allowMalformed: true)
          : data.toString();
      if (html.isEmpty) return null;
      final info = InstagramEmbedParser.parseHtml(html);
      if (info.caption == null && info.author == null) return null;
      return info;
    } catch (_) {
      return null;
    }
  }
}
