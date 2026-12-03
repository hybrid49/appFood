import 'package:app_food/features/import/data/instagram_embed_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const html = '''
<div class="Caption">
<a class="CaptionUsername" href="https://www.instagram.com/capu.cook/">capu.cook</a><br /><br />Burrata - Stracciatella vegan ⤵️<br /><br />Je suis tombée sur la recette de burrata vegan de <a href="/healthy.lalou/">&#064;healthy.lalou</a> et je l’ai trop kiffé.
<div class="CaptionComments"></div>
''';

    test('extrait caption, auteur et titre depuis l’embed HTML', () {
      final info = InstagramEmbedParser.parseHtml(html);
      expect(info.author, 'capu.cook');
      expect(info.suggestedTitle, 'Burrata - Stracciatella vegan ⤵️');
      expect(info.caption, contains('Burrata - Stracciatella vegan'));
      expect(info.caption, contains('@healthy.lalou'));
      expect(info.caption, isNot(contains('capu.cook')));
    });

    test('extrait la caption depuis og:description si l’embed JS est vide', () {
      const og = '''
<html><head>
<meta property="og:description" content="8,540 likes, 105 comments - capu.cook on July 22, 2026: &quot;Burrata - Stracciatella vegan ⤵️

Je suis tombée sur la recette de burrata vegan.&quot;" />
</head></html>
''';
      final info = InstagramEmbedParser.parseHtml(og);
      expect(info.author, 'capu.cook');
      expect(info.caption, contains('Burrata - Stracciatella vegan'));
      expect(info.suggestedTitle, contains('Burrata'));
    });

  test('htmlToPlainText enlève les balises Spoonacular', () {
    expect(
      htmlToPlainText('<p>Un <b>gratin</b> de courgettes.</p>'),
      'Un gratin de courgettes.',
    );
  });
}
