class RecipeSummary {
  const RecipeSummary({
    required this.id,
    required this.title,
    this.image,
    this.readyInMinutes,
    this.servings,
    this.vegetarian = false,
    this.vegan = false,
    this.usedIngredientCount,
    this.missedIngredientCount,
    this.usedIngredients = const [],
    this.missedIngredients = const [],
  });

  final int id;
  final String title;
  final String? image;
  final int? readyInMinutes;
  final int? servings;
  final bool vegetarian;
  final bool vegan;
  final int? usedIngredientCount;
  final int? missedIngredientCount;
  final List<String> usedIngredients;
  final List<String> missedIngredients;

  factory RecipeSummary.fromSearchJson(Map<String, dynamic> json) {
    final diets = (json['diets'] as List?)?.map((e) => e.toString().toLowerCase()).toList() ?? [];
    return RecipeSummary(
      id: json['id'] as int,
      title: json['title'] as String? ?? 'Sans titre',
      image: json['image'] as String?,
      readyInMinutes: json['readyInMinutes'] as int?,
      servings: json['servings'] as int?,
      vegetarian: json['vegetarian'] as bool? ?? diets.contains('vegetarian'),
      vegan: json['vegan'] as bool? ?? diets.contains('vegan'),
    );
  }

  factory RecipeSummary.fromByIngredientsJson(Map<String, dynamic> json) {
    final missed = (json['missedIngredients'] as List?) ?? [];
    final used = (json['usedIngredients'] as List?) ?? [];
    return RecipeSummary(
      id: json['id'] as int,
      title: json['title'] as String? ?? 'Sans titre',
      image: json['image'] as String?,
      usedIngredientCount: json['usedIngredientCount'] as int?,
      missedIngredientCount: json['missedIngredientCount'] as int?,
      usedIngredients: used.map((e) => (e as Map)['name']?.toString() ?? '').where((e) => e.isNotEmpty).toList(),
      missedIngredients: missed.map((e) => (e as Map)['name']?.toString() ?? '').where((e) => e.isNotEmpty).toList(),
    );
  }

  factory RecipeSummary.fromDetail(RecipeDetail detail) {
    return RecipeSummary(
      id: detail.id,
      title: detail.title,
      image: detail.image,
      readyInMinutes: detail.readyInMinutes,
      servings: detail.servings,
      vegetarian: detail.vegetarian,
      vegan: detail.vegan,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'image': image,
        'readyInMinutes': readyInMinutes,
        'servings': servings,
        'vegetarian': vegetarian,
        'vegan': vegan,
      };
}

class RecipeIngredient {
  const RecipeIngredient({
    required this.name,
    required this.original,
    this.amount,
    this.unit,
    this.image,
  });

  final String name;
  final String original;
  final double? amount;
  final String? unit;
  final String? image;

  factory RecipeIngredient.fromJson(Map<String, dynamic> json) {
    return RecipeIngredient(
      name: json['name'] as String? ?? json['originalName'] as String? ?? '',
      original: json['original'] as String? ?? '',
      amount: (json['amount'] as num?)?.toDouble(),
      unit: json['unit'] as String?,
      image: json['image'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'original': original,
        'amount': amount,
        'unit': unit,
        'image': image,
      };
}

class RecipeStep {
  const RecipeStep({
    required this.number,
    required this.step,
    this.imagePath,
  });

  final int number;
  final String step;

  /// Chemin local (recette perso) ou URL éventuelle.
  final String? imagePath;

  factory RecipeStep.fromJson(Map<String, dynamic> json) {
    return RecipeStep(
      number: json['number'] as int? ?? 0,
      step: json['step'] as String? ?? '',
      imagePath: json['imagePath'] as String? ?? json['image'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'number': number,
        'step': step,
        if (imagePath != null) 'imagePath': imagePath,
      };
}

enum RecipeSourceType { manual, instagram }

extension RecipeSourceTypeX on RecipeSourceType {
  String get storageValue => name;

  String get label => this == RecipeSourceType.instagram ? 'Instagram' : 'Manuel';

  static RecipeSourceType fromStorage(String? value) {
    if (value == RecipeSourceType.instagram.name) {
      return RecipeSourceType.instagram;
    }
    return RecipeSourceType.manual;
  }
}

class RecipeDetail {
  const RecipeDetail({
    required this.id,
    required this.title,
    this.image,
    this.readyInMinutes,
    this.servings,
    this.summary,
    this.sourceUrl,
    this.sourceType = RecipeSourceType.manual,
    this.sourceExternalId,
    this.sourceAuthor,
    this.videoPath,
    this.vegetarian = false,
    this.vegan = false,
    this.ingredients = const [],
    this.steps = const [],
    this.diets = const [],
  });

  final int id;
  final String title;
  final String? image;
  final int? readyInMinutes;
  final int? servings;
  final String? summary;
  final String? sourceUrl;
  final RecipeSourceType sourceType;
  final String? sourceExternalId;
  final String? sourceAuthor;
  final String? videoPath;
  final bool vegetarian;
  final bool vegan;
  final List<RecipeIngredient> ingredients;
  final List<RecipeStep> steps;
  final List<String> diets;

  factory RecipeDetail.fromJson(Map<String, dynamic> json) {
    final diets = (json['diets'] as List?)?.map((e) => e.toString()).toList() ?? [];
    final analyzed = (json['analyzedInstructions'] as List?) ?? [];
    final steps = <RecipeStep>[];
    if (analyzed.isNotEmpty) {
      final first = analyzed.first as Map<String, dynamic>;
      final rawSteps = (first['steps'] as List?) ?? [];
      for (final s in rawSteps) {
        steps.add(RecipeStep.fromJson(s as Map<String, dynamic>));
      }
    }

    final ingredients = ((json['extendedIngredients'] as List?) ?? [])
        .map((e) => RecipeIngredient.fromJson(e as Map<String, dynamic>))
        .toList();

    return RecipeDetail(
      id: json['id'] as int,
      title: json['title'] as String? ?? 'Sans titre',
      image: json['image'] as String?,
      readyInMinutes: json['readyInMinutes'] as int?,
      servings: json['servings'] as int?,
      summary: json['summary'] as String?,
      sourceUrl: json['sourceUrl'] as String? ?? json['spoonacularSourceUrl'] as String?,
      sourceType: RecipeSourceTypeX.fromStorage(json['sourceType'] as String?),
      sourceExternalId: json['sourceExternalId'] as String?,
      sourceAuthor: json['sourceAuthor'] as String?,
      videoPath: json['videoPath'] as String?,
      vegetarian: json['vegetarian'] as bool? ?? diets.any((d) => d.toLowerCase() == 'vegetarian'),
      vegan: json['vegan'] as bool? ?? diets.any((d) => d.toLowerCase() == 'vegan'),
      ingredients: ingredients,
      steps: steps,
      diets: diets,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'image': image,
        'readyInMinutes': readyInMinutes,
        'servings': servings,
        'summary': summary,
        'sourceUrl': sourceUrl,
        if (sourceType != RecipeSourceType.manual) 'sourceType': sourceType.storageValue,
        if (sourceExternalId != null) 'sourceExternalId': sourceExternalId,
        if (sourceAuthor != null) 'sourceAuthor': sourceAuthor,
        if (videoPath != null) 'videoPath': videoPath,
        'vegetarian': vegetarian,
        'vegan': vegan,
        'extendedIngredients': ingredients.map((e) => e.toJson()).toList(),
        'analyzedInstructions': [
          {'steps': steps.map((e) => e.toJson()).toList()},
        ],
        'diets': diets,
      };

  RecipeDetail copyWith({
    int? id,
    String? title,
    String? image,
    int? readyInMinutes,
    int? servings,
    String? summary,
    String? sourceUrl,
    RecipeSourceType? sourceType,
    String? sourceExternalId,
    String? sourceAuthor,
    String? videoPath,
    bool? vegetarian,
    bool? vegan,
    List<RecipeIngredient>? ingredients,
    List<RecipeStep>? steps,
    List<String>? diets,
    bool clearImage = false,
    bool clearVideo = false,
  }) {
    return RecipeDetail(
      id: id ?? this.id,
      title: title ?? this.title,
      image: clearImage ? null : (image ?? this.image),
      readyInMinutes: readyInMinutes ?? this.readyInMinutes,
      servings: servings ?? this.servings,
      summary: summary ?? this.summary,
      sourceUrl: sourceUrl ?? this.sourceUrl,
      sourceType: sourceType ?? this.sourceType,
      sourceExternalId: sourceExternalId ?? this.sourceExternalId,
      sourceAuthor: sourceAuthor ?? this.sourceAuthor,
      videoPath: clearVideo ? null : (videoPath ?? this.videoPath),
      vegetarian: vegetarian ?? this.vegetarian,
      vegan: vegan ?? this.vegan,
      ingredients: ingredients ?? this.ingredients,
      steps: steps ?? this.steps,
      diets: diets ?? this.diets,
    );
  }
}

enum MealSlot { lunch, dinner }

extension MealSlotX on MealSlot {
  String get label => this == MealSlot.lunch ? 'Déjeuner' : 'Dîner';
  String get storageValue => name;
  static MealSlot fromStorage(String value) =>
      value == 'dinner' ? MealSlot.dinner : MealSlot.lunch;
}

class MealPlanEntry {
  const MealPlanEntry({
    required this.id,
    required this.date,
    required this.slot,
    required this.recipeId,
    required this.recipeTitle,
    this.recipeImage,
    this.servings,
  });

  final int id;
  final DateTime date;
  final MealSlot slot;
  final int recipeId;
  final String recipeTitle;
  final String? recipeImage;
  final int? servings;

  String get dateKey =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}

class FridgeItem {
  const FridgeItem({required this.id, required this.name});

  final int id;
  final String name;
}

class IngredientSuggestion {
  const IngredientSuggestion({required this.name, this.id, this.image});

  final int? id;
  final String name;
  final String? image;
}
