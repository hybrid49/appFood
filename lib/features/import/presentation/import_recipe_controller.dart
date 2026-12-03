import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/env.dart';
import '../../../core/data/recipe_image_store.dart';
import '../../../core/providers/providers.dart';
import '../../../features/library/presentation/library_screen.dart';
import '../../../shared/models/recipe.dart';
import '../data/imported_recipe_draft.dart';
import '../data/instagram_embed_client.dart';
import '../data/recipe_analysis_client.dart';
import '../data/shared_content.dart';
import '../data/shared_content_receiver.dart';

enum ImportRecipeStatus {
  idle,
  receiving,
  processing,
  ready,
  saving,
  success,
  error,
}

class ImportRecipeState {
  const ImportRecipeState({
    this.status = ImportRecipeStatus.idle,
    this.draft,
    this.message,
    this.errorMessage,
    this.duplicate,
  });

  final ImportRecipeStatus status;
  final ImportedRecipeDraft? draft;
  final String? message;
  final String? errorMessage;
  final RecipeSummary? duplicate;

  ImportRecipeState copyWith({
    ImportRecipeStatus? status,
    ImportedRecipeDraft? draft,
    String? message,
    String? errorMessage,
    RecipeSummary? duplicate,
    bool clearDraft = false,
    bool clearDuplicate = false,
    bool clearError = false,
  }) {
    return ImportRecipeState(
      status: status ?? this.status,
      draft: clearDraft ? null : (draft ?? this.draft),
      message: message ?? this.message,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      duplicate: clearDuplicate ? null : (duplicate ?? this.duplicate),
    );
  }
}

final sharedContentReceiverProvider = Provider<SharedContentReceiver>((ref) {
  return SharedContentReceiver();
});

final instagramEmbedClientProvider = Provider<InstagramEmbedClient>((ref) {
  return InstagramEmbedClient();
});

final importRecipeProvider =
    StateNotifierProvider<ImportRecipeNotifier, ImportRecipeState>((ref) {
  return ImportRecipeNotifier(ref);
});

final recipeAnalysisClientProvider = Provider<RecipeAnalysisClient>((ref) {
  return RecipeAnalysisClient(baseUrl: Env.appfoodApiBaseUrl);
});

class ImportRecipeNotifier extends StateNotifier<ImportRecipeState> {
  ImportRecipeNotifier(this._ref) : super(const ImportRecipeState());

  final Ref _ref;
  StreamSubscription<SharedContent>? _sub;
  String? _lastShareId;
  GoRouter? _router;
  bool _started = false;

  Future<void> start(GoRouter router) async {
    if (_started) return;
    _started = true;
    _router = router;

    final receiver = _ref.read(sharedContentReceiverProvider);
    if (!receiver.isSupported) return;

    _sub = receiver.stream.listen(_onShare);

    final initial = await receiver.takeInitial();
    if (initial != null) {
      await _onShare(initial);
    }
  }

  Future<void> _onShare(SharedContent share) async {
    if (share.id != null && share.id == _lastShareId) return;
    _lastShareId = share.id;
    await processShare(share);
  }

  Future<void> processShare(SharedContent share) async {
    state = const ImportRecipeState(
      status: ImportRecipeStatus.receiving,
      message: 'Réception du Reel...',
    );
    _openImportPage();

    state = state.copyWith(
      status: ImportRecipeStatus.processing,
      message: 'Préparation de la recette...',
    );

    final instagram = ImportAssembler.parseShare(share);
    if (instagram == null) {
      state = const ImportRecipeState(
        status: ImportRecipeStatus.error,
        errorMessage:
            'Le contenu partagé ne semble pas être un Reel Instagram.',
      );
      _openImportPage();
      return;
    }

    if (!instagram.isReel && !instagram.isImportablePost) {
      state = const ImportRecipeState(
        status: ImportRecipeStatus.error,
        errorMessage:
            'Le contenu partagé ne semble pas être un Reel Instagram.',
      );
      _openImportPage();
      return;
    }

    String? imagePath;
    String? videoPath;
    var videoCopyFailed = share.copyError != null;

    if (share.hasFile) {
      try {
        if (_isVideoShare(share)) {
          videoPath = await RecipeImageStore.instance.persistVideo(
            share.localFilePath!,
          );
        } else if (_isImageShare(share)) {
          imagePath = await RecipeImageStore.instance.persist(
            share.localFilePath!,
          );
        }
      } catch (_) {
        if (_isVideoShare(share)) {
          videoCopyFailed = true;
        }
      }
    }

    final assembled = ImportAssembler.assemble(
      share: share,
      instagram: instagram,
      persistedImagePath: imagePath,
      persistedVideoPath: videoPath,
      videoCopyFailed: videoCopyFailed,
    );

    if (assembled == null) {
      state = const ImportRecipeState(
        status: ImportRecipeStatus.error,
        errorMessage:
            'Le contenu partagé ne semble pas être un Reel Instagram.',
      );
      _openImportPage();
      return;
    }

    final draft = await _enrichFromEmbed(assembled);

    final warning = !draft.hasVideo
        ? (videoCopyFailed
            ? 'Impossible de récupérer la vidéo, mais le lien Instagram a bien été récupéré.'
            : null)
        : null;

    state = ImportRecipeState(
      status: ImportRecipeStatus.ready,
      draft: draft,
      message: warning ?? 'Recette prête à être enregistrée.',
    );
    _openImportPage();
  }

  Future<ImportedRecipeDraft> _enrichFromEmbed(ImportedRecipeDraft draft) async {
    final url = draft.sourceUrl;
    if (url == null || url.isEmpty) return draft;
    try {
      final embed = await _ref.read(instagramEmbedClientProvider).fetchCaption(
            sourceUrl: url,
            shortcode: draft.sourceExternalId,
          );
      if (embed == null) return draft;

      final hasDescription =
          draft.description != null && draft.description!.trim().isNotEmpty;
      final keepDefaultTitle = draft.title == ImportAssembler.defaultTitle;

      return draft.copyWith(
        description: hasDescription ? draft.description : embed.caption,
        title: keepDefaultTitle && embed.suggestedTitle != null
            ? embed.suggestedTitle
            : draft.title,
        sourceAuthor: draft.sourceAuthor ?? embed.author,
      );
    } catch (_) {
      return draft;
    }
  }

  bool _isVideoShare(SharedContent share) {
    return share.isVideoMime ||
        share.type == SharedContentType.video ||
        (share.type == SharedContentType.mixed && share.isVideoMime) ||
        (share.localFilePath?.toLowerCase().endsWith('.mp4') ?? false);
  }

  bool _isImageShare(SharedContent share) {
    return share.isImageMime ||
        share.type == SharedContentType.image ||
        (share.type == SharedContentType.mixed && share.isImageMime);
  }

  Future<RecipeSummary?> checkDuplicate(ImportedRecipeDraft draft) async {
    final url = draft.sourceUrl;
    if (url == null || url.isEmpty) return null;
    if (draft.sourceType != RecipeSourceType.instagram) return null;
    return _ref.read(recipeRepositoryProvider).findUserRecipeBySource(
          sourceType: RecipeSourceType.instagram,
          sourceUrl: url,
        );
  }

  Future<RecipeDetail?> save({
    required ImportedRecipeDraft draft,
    required String title,
    String? description,
    String? imagePath,
    String? videoPath,
    List<RecipeIngredient> ingredients = const [],
    List<RecipeStep> steps = const [],
    bool vegetarian = true,
    bool vegan = false,
    int? readyInMinutes,
    int? servings,
    int? preparationMinutes,
    int? cookingMinutes,
    String? servingsConfidence,
    String? preparationConfidence,
    String? cookingConfidence,
    List<String> analysisWarnings = const [],
    bool forceDuplicate = false,
  }) async {
    if (!forceDuplicate) {
      final duplicate = await checkDuplicate(draft);
      if (duplicate != null) {
        state = state.copyWith(duplicate: duplicate);
        return null;
      }
    }

    state = state.copyWith(
      status: ImportRecipeStatus.saving,
      message: 'Enregistrement...',
      clearDuplicate: true,
    );

    try {
      var storedVideo = videoPath;
      if (storedVideo != null && storedVideo.isNotEmpty) {
        storedVideo =
            await RecipeImageStore.instance.persistVideoIfOutside(storedVideo);
      }

      final detail = draft.toRecipeDetail(
        title: title,
        description: description,
        imagePath: imagePath,
        videoPath: storedVideo,
        ingredients: ingredients,
        steps: steps,
        vegetarian: vegetarian,
        vegan: vegan,
        readyInMinutes: readyInMinutes,
        servings: servings,
        preparationMinutes: preparationMinutes,
        cookingMinutes: cookingMinutes,
        servingsConfidence: servingsConfidence,
        preparationConfidence: preparationConfidence,
        cookingConfidence: cookingConfidence,
        analysisWarnings: analysisWarnings,
      );
      final saved =
          await _ref.read(recipeRepositoryProvider).saveUserRecipe(detail);
      _ref.invalidate(libraryRecipesProvider);
      state = ImportRecipeState(
        status: ImportRecipeStatus.success,
        draft: draft,
        message: 'Recette enregistrée.',
      );
      return saved;
    } catch (e) {
      state = state.copyWith(
        status: ImportRecipeStatus.ready,
        errorMessage: 'Enregistrement impossible : $e',
      );
      return null;
    }
  }

  void attachLocalVideo(String path) {
    final draft = state.draft;
    if (draft == null || path.trim().isEmpty) return;
    state = state.copyWith(
      draft: draft.copyWith(videoPath: path, videoCopyFailed: false),
      message: 'Vidéo ajoutée. L’analyse ne démarre que si vous la lancez.',
    );
  }

  void clearDuplicate() {
    state = state.copyWith(clearDuplicate: true);
  }

  void reset() {
    state = const ImportRecipeState();
  }

  void _openImportPage() {
    final router = _router;
    if (router == null) return;

    void go() {
      final ctx = router.routerDelegate.navigatorKey.currentContext;
      if (ctx == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => go());
        return;
      }
      final path = router.routerDelegate.currentConfiguration.uri.path;
      if (path != '/import-recipe') {
        router.push('/import-recipe');
      }
    }

    WidgetsBinding.instance.addPostFrameCallback((_) => go());
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
