import 'package:app_food/features/import/data/imported_recipe_draft.dart';
import 'package:app_food/features/import/data/instagram_share_parser.dart';
import 'package:app_food/features/import/data/shared_content.dart';
import 'package:app_food/shared/models/recipe.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final importedAt = DateTime.utc(2026, 9, 8, 12);

  InstagramSharedContent reel() {
    return InstagramShareParser.parse(
      'https://www.instagram.com/reel/ABC123/',
    )!;
  }

  group('SharedContent.classify', () {
    test('texte seul', () {
      expect(
        SharedContent.classify(text: 'Regarde cette recette'),
        SharedContentType.text,
      );
    });

    test('URL seule', () {
      expect(
        SharedContent.classify(text: 'https://www.instagram.com/reel/ABC123/'),
        SharedContentType.url,
      );
    });

    test('image', () {
      expect(
        SharedContent.classify(
          mimeType: 'image/jpeg',
          localFilePath: '/tmp/cover.jpg',
        ),
        SharedContentType.image,
      );
    });

    test('vidéo', () {
      expect(
        SharedContent.classify(
          mimeType: 'video/mp4',
          localFilePath: '/tmp/reel.mp4',
        ),
        SharedContentType.video,
      );
    });

    test('URL + image / vidéo = mixed', () {
      expect(
        SharedContent.classify(
          text: 'https://www.instagram.com/reel/ABC123/',
          mimeType: 'image/jpeg',
          localFilePath: '/tmp/cover.jpg',
        ),
        SharedContentType.mixed,
      );
      expect(
        SharedContent.classify(
          text: 'https://www.instagram.com/reel/ABC123/',
          mimeType: 'video/mp4',
          localFilePath: '/tmp/reel.mp4',
        ),
        SharedContentType.mixed,
      );
    });

    test('partage vide', () {
      expect(SharedContent.classify(), SharedContentType.unknown);
      expect(SharedContent.classify(text: '  '), SharedContentType.unknown);
    });
  });

  group('assemble', () {
    test('texte seul sans URL Instagram → null', () {
      final draft = ImportAssembler.assemble(
        share: const SharedContent(
          text: 'Coucou',
          type: SharedContentType.text,
        ),
      );
      expect(draft, isNull);
    });

    test('partage vide → null', () {
      expect(
        ImportAssembler.assemble(share: const SharedContent()),
        isNull,
      );
    });

    test('URL seule', () {
      final draft = ImportAssembler.assemble(
        share: const SharedContent(
          text: 'https://www.instagram.com/reel/ABC123/',
          type: SharedContentType.url,
        ),
        importedAt: importedAt,
      )!;
      expect(draft.sourceUrl, 'https://www.instagram.com/reel/ABC123/');
      expect(draft.sourceType, RecipeSourceType.instagram);
      expect(draft.title, 'Recette Instagram');
      expect(draft.imagePath, isNull);
      expect(draft.videoPath, isNull);
      expect(draft.isReel, isTrue);
    });

    test('texte + URL', () {
      final draft = ImportAssembler.assemble(
        share: const SharedContent(
          text:
              'Regardez cette recette incroyable !\nhttps://www.instagram.com/reel/ABC123/',
          type: SharedContentType.mixed,
        ),
        importedAt: importedAt,
      )!;
      expect(draft.description, 'Regardez cette recette incroyable !');
      expect(draft.sourceUrl, 'https://www.instagram.com/reel/ABC123/');
    });

    test('image sans URL → null', () {
      final draft = ImportAssembler.assemble(
        share: const SharedContent(
          mimeType: 'image/jpeg',
          localFilePath: '/tmp/cover.jpg',
          type: SharedContentType.image,
        ),
      );
      expect(draft, isNull);
    });

    test('vidéo sans URL → null', () {
      final draft = ImportAssembler.assemble(
        share: const SharedContent(
          mimeType: 'video/mp4',
          localFilePath: '/tmp/reel.mp4',
          type: SharedContentType.video,
        ),
      );
      expect(draft, isNull);
    });

    test('URL + image', () {
      final draft = ImportAssembler.assemble(
        share: const SharedContent(
          text: 'https://www.instagram.com/reel/ABC123/',
          mimeType: 'image/jpeg',
          localFilePath: '/tmp/cover.jpg',
          type: SharedContentType.mixed,
        ),
        importedAt: importedAt,
      )!;
      expect(draft.imagePath, '/tmp/cover.jpg');
      expect(draft.videoPath, isNull);
    });

    test('URL + vidéo', () {
      final draft = ImportAssembler.assemble(
        share: const SharedContent(
          text: 'https://www.instagram.com/reel/ABC123/',
          mimeType: 'video/mp4',
          localFilePath: '/tmp/reel.mp4',
          type: SharedContentType.mixed,
        ),
        importedAt: importedAt,
      )!;
      expect(draft.videoPath, '/tmp/reel.mp4');
      expect(draft.imagePath, isNull);
    });

    test('URL + image + vidéo', () {
      final draft = ImportAssembler.assembleWithMedia(
        instagram: reel(),
        imagePath: '/tmp/cover.jpg',
        videoPath: '/tmp/reel.mp4',
        importedAt: importedAt,
      );
      expect(draft.sourceUrl, 'https://www.instagram.com/reel/ABC123/');
      expect(draft.imagePath, '/tmp/cover.jpg');
      expect(draft.videoPath, '/tmp/reel.mp4');
    });
  });

  group('conversion draft → RecipeDetail', () {
    test('InstagramSharedContent → ImportedRecipeDraft → RecipeDetail', () {
      final ig = InstagramShareParser.parse(
        'Découvrez cette recette !\nhttps://www.instagram.com/reel/DQ123ABC/?igsh=123',
      )!;
      final draft = ImportedRecipeDraft.fromInstagram(
        ig,
        imagePath: '/data/cover.jpg',
        videoPath: '/data/reel.mp4',
        importedAt: importedAt,
      );
      expect(draft.sourceType, RecipeSourceType.instagram);
      expect(draft.sourceExternalId, 'DQ123ABC');
      expect(draft.description, 'Découvrez cette recette !');

      final detail = draft.toRecipeDetail(
        id: 0,
        vegetarian: true,
        servings: 2,
      );
      expect(detail.title, 'Recette Instagram');
      expect(detail.sourceUrl, 'https://www.instagram.com/reel/DQ123ABC/');
      expect(detail.sourceType, RecipeSourceType.instagram);
      expect(detail.sourceExternalId, 'DQ123ABC');
      expect(detail.image, '/data/cover.jpg');
      expect(detail.videoPath, '/data/reel.mp4');
      expect(detail.summary, 'Découvrez cette recette !');
      expect(detail.ingredients, isEmpty);
      expect(detail.steps, isEmpty);
      expect(detail.vegetarian, isTrue);
    });

    test('une URL Reel déjà nettoyée est la clé de déduplication', () {
      final first = ImportAssembler.assemble(
        share: const SharedContent(
          text: 'https://www.instagram.com/reel/ABC123/?igsh=1',
        ),
      )!;
      final second = ImportAssembler.assemble(
        share: const SharedContent(
          text: 'https://instagram.com/reel/ABC123/',
        ),
      )!;
      expect(first.sourceUrl, second.sourceUrl);
    });
  });
}
