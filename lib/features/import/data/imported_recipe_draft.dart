import '../../../shared/models/recipe.dart';
import 'instagram_share_parser.dart';
import 'shared_content.dart';

class ImportedRecipeDraft {
  const ImportedRecipeDraft({
    required this.sourceType,
    this.sourceUrl,
    this.sourceAuthor,
    this.sourceExternalId,
    required this.title,
    this.description,
    this.imagePath,
    this.videoPath,
    required this.importedAt,
    this.sharedText,
    this.isReel = false,
    this.videoCopyFailed = false,
  });

  final RecipeSourceType sourceType;
  final String? sourceUrl;
  final String? sourceAuthor;
  final String? sourceExternalId;
  final String title;
  final String? description;
  final String? imagePath;
  final String? videoPath;
  final DateTime importedAt;
  final String? sharedText;
  final bool isReel;
  final bool videoCopyFailed;

  bool get hasVideo => videoPath != null && videoPath!.isNotEmpty;
  bool get hasImage => imagePath != null && imagePath!.isNotEmpty;

  ImportedRecipeDraft copyWith({
    String? title,
    String? description,
    String? imagePath,
    String? videoPath,
    String? sourceAuthor,
    bool? videoCopyFailed,
    bool clearImage = false,
    bool clearVideo = false,
  }) {
    return ImportedRecipeDraft(
      sourceType: sourceType,
      sourceUrl: sourceUrl,
      sourceAuthor: sourceAuthor ?? this.sourceAuthor,
      sourceExternalId: sourceExternalId,
      title: title ?? this.title,
      description: description ?? this.description,
      imagePath: clearImage ? null : (imagePath ?? this.imagePath),
      videoPath: clearVideo ? null : (videoPath ?? this.videoPath),
      importedAt: importedAt,
      sharedText: sharedText,
      isReel: isReel,
      videoCopyFailed: videoCopyFailed ?? this.videoCopyFailed,
    );
  }

  factory ImportedRecipeDraft.fromInstagram(
    InstagramSharedContent instagram, {
    String? imagePath,
    String? videoPath,
    bool videoCopyFailed = false,
    DateTime? importedAt,
  }) {
    return ImportedRecipeDraft(
      sourceType: RecipeSourceType.instagram,
      sourceUrl: instagram.sourceUrl,
      sourceExternalId: instagram.shortcode,
      title: 'Recette Instagram',
      description: instagram.sharedText,
      imagePath: imagePath,
      videoPath: videoPath,
      importedAt: importedAt ?? DateTime.now(),
      sharedText: instagram.sharedText,
      isReel: instagram.isReel,
      videoCopyFailed: videoCopyFailed,
    );
  }

  RecipeDetail toRecipeDetail({
    int id = 0,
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
    String? title,
    String? description,
    String? imagePath,
    String? videoPath,
  }) {
    final veganFlag = vegan;
    final vegetarianFlag = vegetarian || veganFlag;
    return RecipeDetail(
      id: id,
      title: (title ?? this.title).trim().isEmpty
          ? 'Recette Instagram'
          : (title ?? this.title).trim(),
      image: imagePath ?? this.imagePath,
      summary: description ?? this.description,
      sourceUrl: sourceUrl,
      sourceType: sourceType,
      sourceExternalId: sourceExternalId,
      sourceAuthor: sourceAuthor,
      videoPath: videoPath ?? this.videoPath,
      preparationMinutes: preparationMinutes,
      cookingMinutes: cookingMinutes,
      servingsConfidence: servingsConfidence,
      preparationConfidence: preparationConfidence,
      cookingConfidence: cookingConfidence,
      analysisWarnings: analysisWarnings,
      vegetarian: vegetarianFlag,
      vegan: veganFlag,
      readyInMinutes: readyInMinutes,
      servings: servings,
      ingredients: ingredients,
      steps: steps,
      diets: [
        if (veganFlag) 'vegan',
        if (vegetarianFlag) 'vegetarian',
      ],
    );
  }
}

class ImportAssembler {
  ImportAssembler._();

  static const defaultTitle = 'Recette Instagram';

  static InstagramSharedContent? parseShare(SharedContent share) {
    return InstagramShareParser.parse(share.text);
  }

  static ImportedRecipeDraft? assemble({
    required SharedContent share,
    InstagramSharedContent? instagram,
    String? persistedImagePath,
    String? persistedVideoPath,
    bool videoCopyFailed = false,
    DateTime? importedAt,
  }) {
    final ig = instagram ?? parseShare(share);
    if (ig == null) return null;

    final imagePath = persistedImagePath ??
        ((share.isImageMime || share.type == SharedContentType.image)
            ? share.localFilePath
            : null);
    final videoPath = persistedVideoPath ??
        ((share.isVideoMime || share.type == SharedContentType.video)
            ? share.localFilePath
            : null);

    final mixedImage = share.type == SharedContentType.mixed && share.isImageMime
        ? (persistedImagePath ?? share.localFilePath)
        : imagePath;
    final mixedVideo = share.type == SharedContentType.mixed && share.isVideoMime
        ? (persistedVideoPath ?? share.localFilePath)
        : videoPath;

    return ImportedRecipeDraft.fromInstagram(
      ig,
      imagePath: mixedImage ?? imagePath,
      videoPath: mixedVideo ?? videoPath,
      videoCopyFailed: videoCopyFailed || share.copyError != null,
      importedAt: importedAt,
    );
  }

  static ImportedRecipeDraft assembleWithMedia({
    required InstagramSharedContent instagram,
    String? imagePath,
    String? videoPath,
    bool videoCopyFailed = false,
    DateTime? importedAt,
  }) {
    return ImportedRecipeDraft.fromInstagram(
      instagram,
      imagePath: imagePath,
      videoPath: videoPath,
      videoCopyFailed: videoCopyFailed,
      importedAt: importedAt,
    );
  }
}
