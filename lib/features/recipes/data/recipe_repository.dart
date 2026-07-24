import '../../../core/database/app_database.dart';
import '../../../core/i18n/ingredient_translator.dart';
import '../../../core/network/spoonacular_client.dart';
import '../../../shared/models/recipe.dart';

enum DietFilter { vegetarian, vegan }

extension DietFilterX on DietFilter {
  String get apiValue => this == DietFilter.vegan ? 'vegan' : 'vegetarian';
  String get label => this == DietFilter.vegan ? 'Végan' : 'Végétarien';
}

class RecipeRepository {
  RecipeRepository({
    required SpoonacularClient client,
    required AppDatabase db,
  })  : _client = client,
        _db = db;

  final SpoonacularClient _client;
  final AppDatabase _db;

  Future<List<RecipeSummary>> searchRecipes({
    String? query,
    DietFilter diet = DietFilter.vegetarian,
    int number = 20,
    int offset = 0,
    int? maxReadyTime,
    List<String> intolerances = const [],
    List<String> excludeIngredients = const [],
    Set<int> excludeRecipeIds = const {},
  }) async {
    try {
      final englishExclusions = IngredientTranslator.listToEnglish(excludeIngredients);
      final data = await _client.complexSearch(
        query: query,
        diet: diet.apiValue,
        number: number + excludeRecipeIds.length,
        offset: offset,
        maxReadyTime: maxReadyTime,
        intolerances: intolerances.isEmpty ? null : intolerances.join(','),
        excludeIngredients:
            englishExclusions.isEmpty ? null : englishExclusions.join(','),
      );
      final results = (data['results'] as List?) ?? [];
      var recipes = results
          .map((e) => RecipeSummary.fromSearchJson(e as Map<String, dynamic>))
          .where((r) => !excludeRecipeIds.contains(r.id))
          .toList();
      if (maxReadyTime != null) {
        recipes = recipes
            .where((r) =>
                r.readyInMinutes == null || r.readyInMinutes! <= maxReadyTime)
            .toList();
      }
      return recipes.take(number).toList();
    } on QuotaExceededException {
      var cached = await _db.getCachedSummaries();
      cached = _applyLocalFilters(
        cached,
        maxReadyTime: maxReadyTime,
        excludeRecipeIds: excludeRecipeIds,
      );
      if (cached.isNotEmpty) return cached;
      rethrow;
    } on ApiException {
      var cached = await _db.getCachedSummaries();
      cached = _applyLocalFilters(
        cached,
        maxReadyTime: maxReadyTime,
        excludeRecipeIds: excludeRecipeIds,
      );
      if (cached.isNotEmpty) return cached;
      rethrow;
    }
  }

  List<RecipeSummary> _applyLocalFilters(
    List<RecipeSummary> recipes, {
    int? maxReadyTime,
    Set<int> excludeRecipeIds = const {},
  }) {
    return recipes.where((r) {
      if (excludeRecipeIds.contains(r.id)) return false;
      if (maxReadyTime != null &&
          r.readyInMinutes != null &&
          r.readyInMinutes! > maxReadyTime) {
        return false;
      }
      return true;
    }).toList();
  }

  Future<RecipeDetail> getRecipeDetail(int id) async {
    final cached = await _db.getCachedRecipe(id);
    if (cached != null) return cached;

    try {
      final data = await _client.getRecipeInformation(id);
      final detail = RecipeDetail.fromJson(data);
      await _db.cacheRecipeDetail(detail);
      return detail;
    } on QuotaExceededException {
      final stale = await _db.getCachedRecipe(id, ttl: const Duration(days: 365));
      if (stale != null) return stale;
      rethrow;
    } on ApiException {
      final stale = await _db.getCachedRecipe(id, ttl: const Duration(days: 365));
      if (stale != null) return stale;
      rethrow;
    }
  }

  Future<List<RecipeSummary>> findByFridgeIngredients({
    required List<String> ingredients,
    int maxMissing = 3,
    DietFilter? dietFilter,
    int number = 30,
    List<String> excludeIngredients = const [],
    Set<int> excludeRecipeIds = const {},
  }) async {
    if (ingredients.isEmpty) return [];

    final englishIngredients = IngredientTranslator.listToEnglish(ingredients);
    final excludeEn = IngredientTranslator.listToEnglish(excludeIngredients)
        .map((e) => e.toLowerCase())
        .toSet();

    final raw = await _client.findByIngredients(
      ingredients: englishIngredients,
      number: number,
      ranking: 2,
      ignorePantry: true,
    );

    var results = raw
        .map((e) => RecipeSummary.fromByIngredientsJson(e as Map<String, dynamic>))
        .map(_localizeSummaryIngredients)
        .where((r) => (r.missedIngredientCount ?? 99) <= maxMissing)
        .where((r) => !excludeRecipeIds.contains(r.id))
        .toList();

    if (excludeEn.isNotEmpty) {
      results = results.where((r) {
        final used = r.usedIngredients.map((e) => e.toLowerCase());
        final missed = r.missedIngredients.map((e) => e.toLowerCase());
        for (final ex in excludeEn) {
          if (used.any((u) => u.contains(ex) || ex.contains(u))) return false;
          if (missed.any((u) => u.contains(ex) || ex.contains(u))) return false;
        }
        return true;
      }).toList();
    }

    results.sort((a, b) {
      final miss = (a.missedIngredientCount ?? 0).compareTo(b.missedIngredientCount ?? 0);
      if (miss != 0) return miss;
      return (b.usedIngredientCount ?? 0).compareTo(a.usedIngredientCount ?? 0);
    });

    if (dietFilter != null) {
      final filtered = <RecipeSummary>[];
      for (final r in results) {
        try {
          final detail = await getRecipeDetail(r.id);
          final ok = dietFilter == DietFilter.vegan
              ? detail.vegan
              : (detail.vegan || detail.vegetarian);
          if (ok) {
            filtered.add(
              RecipeSummary(
                id: r.id,
                title: r.title,
                image: r.image ?? detail.image,
                readyInMinutes: detail.readyInMinutes,
                servings: detail.servings,
                vegetarian: detail.vegetarian,
                vegan: detail.vegan,
                usedIngredientCount: r.usedIngredientCount,
                missedIngredientCount: r.missedIngredientCount,
                usedIngredients: r.usedIngredients,
                missedIngredients: r.missedIngredients,
              ),
            );
          }
        } catch (_) {}
      }
      return filtered;
    }

    return results;
  }

  /// Suggestions "reste du frigo" : max 3 recettes avec le moins de manquants.
  Future<List<RecipeSummary>> fridgeLeftoverSuggestions({
    required List<String> ingredients,
    DietFilter diet = DietFilter.vegetarian,
    List<String> excludeIngredients = const [],
  }) async {
    final results = await findByFridgeIngredients(
      ingredients: ingredients,
      maxMissing: 2,
      dietFilter: diet,
      number: 15,
      excludeIngredients: excludeIngredients,
    );
    return results.take(3).toList();
  }

  /// Trouve des recettes qui partagent des bases avec [seedRecipeIds] (batch cooking).
  Future<List<RecipeSummary>> findBatchCompanions({
    required List<int> seedRecipeIds,
    DietFilter diet = DietFilter.vegetarian,
    int? maxReadyTime,
    List<String> intolerances = const [],
    List<String> excludeIngredients = const [],
  }) async {
    if (seedRecipeIds.isEmpty) return [];

    final sharedIngredients = <String, int>{};
    for (final id in seedRecipeIds) {
      try {
        final detail = await getRecipeDetail(id);
        for (final ing in detail.ingredients) {
          final key = IngredientTranslator.toEnglish(ing.name).toLowerCase();
          if (key.isEmpty) continue;
          // Ignore pantry staples
          if (const {'salt', 'water', 'pepper', 'oil', 'olive oil', 'sugar'}
              .contains(key)) {
            continue;
          }
          sharedIngredients[key] = (sharedIngredients[key] ?? 0) + 1;
        }
      } catch (_) {}
    }

    final topIngredients = sharedIngredients.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final include = topIngredients.take(4).map((e) => e.key).toList();
    if (include.isEmpty) return [];

    final data = await _client.complexSearch(
      diet: diet.apiValue,
      number: 12,
      maxReadyTime: maxReadyTime,
      intolerances: intolerances.isEmpty ? null : intolerances.join(','),
      excludeIngredients: excludeIngredients.isEmpty
          ? null
          : IngredientTranslator.listToEnglish(excludeIngredients).join(','),
      query: include.take(2).join(' '),
    );

    // Prefer includeIngredients via query; also try includeIngredients param by appending to exclude empty
    final results = (data['results'] as List?) ?? [];
    return results
        .map((e) => RecipeSummary.fromSearchJson(e as Map<String, dynamic>))
        .where((r) => !seedRecipeIds.contains(r.id))
        .take(6)
        .toList();
  }

  Future<List<IngredientSuggestion>> autocompleteIngredients(String query) async {
    if (query.trim().length < 2) return [];
    final englishQuery = IngredientTranslator.toEnglish(query.trim());
    final data = await _client.autocompleteIngredient(query: englishQuery);
    return data.map((e) {
      final m = e as Map<String, dynamic>;
      final enName = m['name'] as String? ?? '';
      return IngredientSuggestion(
        id: m['id'] as int?,
        name: IngredientTranslator.toFrench(enName),
        image: m['image'] as String?,
      );
    }).where((e) => e.name.isNotEmpty).toList();
  }

  RecipeSummary _localizeSummaryIngredients(RecipeSummary r) {
    return RecipeSummary(
      id: r.id,
      title: r.title,
      image: r.image,
      readyInMinutes: r.readyInMinutes,
      servings: r.servings,
      vegetarian: r.vegetarian,
      vegan: r.vegan,
      usedIngredientCount: r.usedIngredientCount,
      missedIngredientCount: r.missedIngredientCount,
      usedIngredients: IngredientTranslator.listToFrench(r.usedIngredients),
      missedIngredients: IngredientTranslator.listToFrench(r.missedIngredients),
    );
  }

  Future<List<RecipeSummary>> getFavorites() => _db.getFavorites();

  Future<bool> isFavorite(int id) => _db.isFavorite(id);

  Future<void> toggleFavorite(RecipeSummary recipe) async {
    if (await _db.isFavorite(recipe.id)) {
      await _db.removeFavorite(recipe.id);
    } else {
      await _db.addFavorite(recipe);
    }
  }

  Future<void> markCooked(RecipeSummary recipe) => _db.markCooked(recipe);

  Future<List<CookedRecipe>> getCookedHistory() => _db.getCookedHistory();
}
