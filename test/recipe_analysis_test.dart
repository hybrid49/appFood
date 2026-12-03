import 'dart:io';

import 'package:app_food/features/import/data/analyzed_recipe.dart';
import 'package:app_food/features/import/data/imported_recipe_draft.dart';
import 'package:app_food/features/import/data/instagram_share_parser.dart';
import 'package:app_food/features/import/data/recipe_analysis_client.dart';
import 'package:app_food/features/import/data/recipe_form_mapping.dart';
import 'package:app_food/features/import/data/shared_content.dart';
import 'package:app_food/features/import/data/source_launcher.dart';
import 'package:app_food/features/import/data/video_file_guard.dart';
import 'package:app_food/shared/models/recipe.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:url_launcher/url_launcher.dart';

void main() {
  test('réception d’une vidéo avec URL', () {
    const share = SharedContent(
      text: 'https://www.instagram.com/reel/ABC123/',
      mimeType: 'video/mp4',
      localFilePath: '/tmp/reel.mp4',
      type: SharedContentType.mixed,
    );
    final draft = ImportAssembler.assemble(
      share: share,
      persistedVideoPath: '/data/vid.mp4',
    );
    expect(draft, isNotNull);
    expect(draft!.hasVideo, isTrue);
    expect(draft.videoPath, '/data/vid.mp4');
    expect(draft.sourceUrl, 'https://www.instagram.com/reel/ABC123/');
  });

  test('réception d’une URL seule', () {
    final draft = ImportAssembler.assemble(
      share: const SharedContent(
        text: 'https://www.instagram.com/reel/ABC123/',
        type: SharedContentType.url,
      ),
    );
    expect(draft, isNotNull);
    expect(draft!.hasVideo, isFalse);
    expect(draft.sourceUrl, contains('/reel/ABC123/'));
  });

  test('import galerie : taille, format et fichier inaccessible', () async {
    final missing = await VideoFileGuard.inspect('/tmp/appfood-missing-video.mp4');
    expect(missing.isValid, isFalse);

    final dir = await Directory.systemTemp.createTemp('appfood_video_');
    final tooBig = File('${dir.path}/big.mp4');
    await tooBig.writeAsBytes(List<int>.filled(32, 0));
    final oversized = await VideoFileGuard.inspect(tooBig.path, maxBytes: 8);
    expect(oversized.isValid, isFalse);

    final script = File('${dir.path}/clip.php');
    await script.writeAsString('<?php echo 1;');
    final forbidden = await VideoFileGuard.inspect(script.path);
    expect(forbidden.isValid, isFalse);

    final mp4 = File('${dir.path}/clip.mp4');
    await mp4.writeAsBytes([
      0, 0, 0, 24, 0x66, 0x74, 0x79, 0x70, // ftyp
      ...List<int>.filled(16, 0),
    ]);
    final ok = await VideoFileGuard.inspect(mp4.path);
    expect(ok.isValid, isTrue);
    await dir.delete(recursive: true);
  });

  test('le lien source survit à l’analyse', () {
    final instagram = InstagramShareParser.parse(
      'https://www.instagram.com/reel/ABC123/',
    )!;
    final draft = ImportedRecipeDraft.fromInstagram(instagram);
    final analyzed = AnalyzedRecipe.fromJson({
      'title': 'Pâtes',
      'source': {
        'platform': 'instagram',
        'url': 'https://www.instagram.com/reel/AUTRE/',
      },
    });
    final detail = draft.toRecipeDetail(title: analyzed.title);
    expect(detail.sourceUrl, draft.sourceUrl);
    expect(detail.sourceUrl, isNot(analyzed.sourceUrl));
  });

  test('le bouton d’analyse est désactivé pendant le traitement', () {
    expect(
      canLaunchAnalysis(phase: AnalysisPhase.idle, hasVideo: true),
      isTrue,
    );
    expect(
      canLaunchAnalysis(phase: AnalysisPhase.idle, hasVideo: false),
      isFalse,
    );
    for (final phase in [
      AnalysisPhase.preparing,
      AnalysisPhase.uploading,
      AnalysisPhase.analyzing,
    ]) {
      expect(
        canLaunchAnalysis(phase: phase, hasVideo: true),
        isFalse,
      );
    }
    expect(
      canLaunchAnalysis(phase: AnalysisPhase.error, hasVideo: true),
      isTrue,
    );
  });

  test('conversion du JSON d’analyse', () {
    final recipe = AnalyzedRecipe.fromJson({
      'title': 'Pâtes crémeuses aux champignons',
      'description': 'Une recette rapide.',
      'servings': {'value': 2, 'confidence': 'inferred'},
      'preparationTime': {'minutes': 10, 'confidence': 'explicit'},
      'cookingTime': {'minutes': 15, 'confidence': 'explicit'},
      'ingredients': [
        {
          'name': 'Pâtes',
          'quantity': 200,
          'unit': 'g',
          'confidence': 'explicit',
          'source': 'audio',
        },
        {
          'name': 'Champignons',
          'quantity': null,
          'unit': null,
          'confidence': 'observed',
          'source': 'video',
          'timestamp': 12,
        },
      ],
      'steps': [
        {
          'order': 1,
          'description': 'Faire cuire les pâtes.',
          'duration': null,
          'temperature': null,
          'confidence': 'explicit',
          'source': 'audio',
          'timestamp': 5,
        },
      ],
      'notes': [],
      'source': {
        'platform': 'instagram',
        'url': 'https://www.instagram.com/reel/example/',
      },
      'analysis': {
        'audioAvailable': true,
        'videoAnalyzed': true,
        'transcriptionAvailable': true,
        'warnings': ['Vérifier la crème'],
      },
    });

    expect(recipe.ingredients, hasLength(2));
    expect(recipe.ingredients.first.amount, 200);
    expect(recipe.ingredients.first.provenance, 'audio');
    expect(recipe.ingredients.last.amount, isNull);
    expect(recipe.ingredients.last.timestampSeconds, 12);
    expect(recipe.steps.single.step, 'Faire cuire les pâtes.');
    expect(recipe.preparationTime.minutes, 10);
    expect(recipe.warnings, ['Vérifier la crème']);
    expect(recipe.ingredients.first.confidence, isNot(isA<double>()));
  });

  test('une modification retire la provenance avant sauvegarde', () {
    const previous = RecipeIngredient(
      name: 'Pâtes',
      original: '200 g Pâtes',
      amount: 200,
      unit: 'g',
      confidence: 'explicit',
      provenance: 'audio',
    );
    final kept = RecipeFormMapping.ingredientFromParts(
      name: 'Pâtes',
      quantityText: '200',
      unit: 'g',
      previous: previous,
    );
    expect(kept.confidence, 'explicit');
    expect(kept.provenance, 'audio');

    final edited = RecipeFormMapping.ingredientFromParts(
      name: 'Pâtes',
      quantityText: '250',
      unit: 'g',
      previous: previous,
    );
    expect(edited.amount, 250);
    expect(edited.confidence, isNull);
    expect(edited.provenance, isNull);

    final step = RecipeFormMapping.stepFromEdit(
      number: 1,
      text: 'Cuire plus longtemps.',
      durationText: '12',
      temperature: '180 °C',
      previous: const RecipeStep(
        number: 1,
        step: 'Faire cuire les pâtes.',
        confidence: 'explicit',
        provenance: 'audio',
      ),
    );
    expect(step.step, 'Cuire plus longtemps.');
    expect(step.durationMinutes, 12);
    expect(step.confidence, isNull);
  });

  test('ouverture du lien : Instagram puis navigateur', () async {
    final calls = <LaunchMode>[];
    final opened = await SourceLauncher.open(
      'https://www.instagram.com/reel/ABC123/',
      launch: (uri, {LaunchMode mode = LaunchMode.platformDefault}) async {
        calls.add(mode);
        return mode == LaunchMode.platformDefault;
      },
    );
    expect(opened, isTrue);
    expect(calls, [
      LaunchMode.externalApplication,
      LaunchMode.platformDefault,
    ]);
  });

  test('le client affiche l’erreur serveur et le timeout', () {
    expect(
      analysisErrorMessage(
        data: {
          'error': {
            'code': 'unsupported_media',
            'message': 'Format vidéo non pris en charge.',
          },
        },
        type: DioExceptionType.badResponse,
      ),
      'Format vidéo non pris en charge.',
    );
    expect(
      analysisErrorMessage(
        data: null,
        type: DioExceptionType.receiveTimeout,
      ),
      contains('relancer'),
    );
  });
}
