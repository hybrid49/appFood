import 'package:app_food/features/import/data/instagram_share_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('isInstagramUrl', () {
    test('accepte les hôtes Instagram', () {
      expect(
        InstagramShareParser.isInstagramUrl(
          'https://www.instagram.com/reel/ABC123/',
        ),
        isTrue,
      );
      expect(
        InstagramShareParser.isInstagramUrl('https://instagram.com/p/ABC123/'),
        isTrue,
      );
      expect(
        InstagramShareParser.isInstagramUrl('https://instagr.am/reel/ABC123/'),
        isTrue,
      );
    });

    test('refuse une URL non Instagram', () {
      expect(
        InstagramShareParser.isInstagramUrl('https://www.youtube.com/watch?v=1'),
        isFalse,
      );
      expect(InstagramShareParser.isInstagramUrl('pas une url'), isFalse);
      expect(InstagramShareParser.isInstagramUrl(''), isFalse);
    });
  });

  group('isInstagramReelUrl', () {
    test('n’accepte que /reel/ et /reels/ avec shortcode', () {
      expect(
        InstagramShareParser.isInstagramReelUrl(
          'https://www.instagram.com/reel/ABC123/',
        ),
        isTrue,
      );
      expect(
        InstagramShareParser.isInstagramReelUrl(
          'https://www.instagram.com/reels/ABC123/?igsh=xyz',
        ),
        isTrue,
      );
      expect(
        InstagramShareParser.isInstagramReelUrl(
          'https://www.instagram.com/p/ABC123/',
        ),
        isFalse,
      );
      expect(
        InstagramShareParser.isInstagramReelUrl(
          'https://www.instagram.com/foodie/',
        ),
        isFalse,
      );
      expect(
        InstagramShareParser.isInstagramReelUrl('https://www.instagram.com/reels/'),
        isFalse,
      );
    });
  });

  group('extractInstagramUrl', () {
    test('URL seule', () {
      expect(
        InstagramShareParser.extractInstagramUrl(
          'https://www.instagram.com/reel/ABC123/',
        ),
        'https://www.instagram.com/reel/ABC123/',
      );
    });

    test('texte + URL', () {
      expect(
        InstagramShareParser.extractInstagramUrl(
          'Regarde ça :\nhttps://www.instagram.com/reel/ABC123/?igsh=xyz',
        ),
        'https://www.instagram.com/reel/ABC123/',
      );
    });

    test('texte seul sans URL', () {
      expect(
        InstagramShareParser.extractInstagramUrl('Regarde cette recette'),
        isNull,
      );
    });

    test('partage vide', () {
      expect(InstagramShareParser.extractInstagramUrl(''), isNull);
      expect(InstagramShareParser.parse(null), isNull);
      expect(InstagramShareParser.parse('   '), isNull);
    });

    test('préfère un Reel s’il y a plusieurs URLs', () {
      expect(
        InstagramShareParser.extractInstagramUrl(
          'Profil https://instagram.com/chef/ et reel '
          'https://www.instagram.com/reel/DQ123ABC/',
        ),
        'https://www.instagram.com/reel/DQ123ABC/',
      );
    });
  });

  group('nettoyage et shortcode', () {
    test('nettoie les paramètres de tracking', () {
      expect(
        InstagramShareParser.cleanInstagramUrl(
          'https://www.instagram.com/reel/ABC123/?igsh=xyz&utm_source=ig',
        ),
        'https://www.instagram.com/reel/ABC123/',
      );
    });

    test('normalise le host et le schéma', () {
      expect(
        InstagramShareParser.cleanInstagramUrl(
          'http://instagram.com/reel/ABC123',
        ),
        'https://www.instagram.com/reel/ABC123/',
      );
    });

    test('extrait le shortcode d’un Reel', () {
      expect(
        InstagramShareParser.extractShortcode(
          'https://www.instagram.com/reel/DQ123ABC/?igsh=123',
        ),
        'DQ123ABC',
      );
    });

    test('extrait le shortcode d’un post /p/', () {
      expect(
        InstagramShareParser.extractShortcode(
          'https://www.instagram.com/p/ABC123/',
        ),
        'ABC123',
      );
    });
  });

  group('parse', () {
    test('texte + URL Reel', () {
      final parsed = InstagramShareParser.parse(
        'Découvrez cette recette !\nhttps://www.instagram.com/reel/DQ123ABC/?igsh=123',
      );
      expect(parsed, isNotNull);
      expect(parsed!.sourceUrl, 'https://www.instagram.com/reel/DQ123ABC/');
      expect(parsed.shortcode, 'DQ123ABC');
      expect(parsed.isReel, isTrue);
      expect(parsed.sharedText, 'Découvrez cette recette !');
    });

    test('URL Instagram non-Reel (profil)', () {
      final parsed = InstagramShareParser.parse(
        'https://www.instagram.com/some_chef/',
      );
      expect(parsed, isNotNull);
      expect(parsed!.isReel, isFalse);
      expect(parsed.shortcode, isNull);
      expect(parsed.isImportablePost, isFalse);
    });

    test('URL /p/ n’est pas un Reel mais reste importable', () {
      final parsed = InstagramShareParser.parse(
        'https://www.instagram.com/p/ABC123/',
      );
      expect(parsed!.isReel, isFalse);
      expect(parsed.isImportablePost, isTrue);
      expect(parsed.shortcode, 'ABC123');
    });

    test('URL privée / inaccessible est quand même extraite, sans fetch', () {
      final parsed = InstagramShareParser.parse(
        'https://www.instagram.com/reel/PRIVATE99/',
      );
      expect(parsed, isNotNull);
      expect(parsed!.shortcode, 'PRIVATE99');
      expect(parsed.isReel, isTrue);
    });

    test('URL Instagram sans contenu de Reel/post', () {
      expect(InstagramShareParser.parse('https://www.instagram.com'), isNull);
      expect(InstagramShareParser.parse('https://www.instagram.com/'), isNull);
      expect(
        InstagramShareParser.extractInstagramUrl(
          'https://not-instagram.com/reel/ABC/',
        ),
        isNull,
      );
    });
  });

  test('deux URLs identiques après nettoyage sont un doublon', () {
    final a = InstagramShareParser.extractInstagramUrl(
      'https://www.instagram.com/reel/ABC123/?igsh=xyz',
    );
    final b = InstagramShareParser.extractInstagramUrl(
      'https://instagram.com/reel/ABC123/',
    );
    expect(a, b);
    expect(a, 'https://www.instagram.com/reel/ABC123/');
  });
}
