import '../../../core/data/french_recipe_store.dart';
import '../../../core/data/recipe_image_store.dart';
import '../../../core/database/app_database.dart';
import '../../../core/i18n/ingredient_translator.dart';
import '../../../core/i18n/search_query_normalizer.dart';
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
    // Base FR embarquée en premier (comté, ratatouille, etc.).
    final localFr = await FrenchRecipeStore.instance.search(
      query: SearchQueryNormalizer.toLocalFrenchQuery(query),
      veganOnly: diet == DietFilter.vegan,
      maxReadyTime: maxReadyTime,
    );
    final localFiltered = localFr
        .where((r) => !excludeRecipeIds.contains(r.id))
        .toList();

    final spoonacularQuery = SearchQueryNormalizer.toSpoonacularQuery(query);
    try {
      final englishExclusions = IngredientTranslator.listToEnglish(excludeIngredients);
      final data = await _client.complexSearch(
        query: spoonacularQuery.isEmpty ? query : spoonacularQuery,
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

      // Fusion : recettes FR d'abord, puis API (dédupliquer par titre).
      final seenTitles = <String>{};
      final merged = <RecipeSummary>[];
      for (final r in [...localFiltered, ...recipes]) {
        final key = r.title.toLowerCase().trim();
        if (seenTitles.contains(key)) continue;
        seenTitles.add(key);
        merged.add(r);
      }
      final page = merged.take(number).toList();
      await _db.upsertRecipeSummaries(page);
      for (final r in localFiltered) {
        final detail = await FrenchRecipeStore.instance.byId(r.id);
        if (detail != null) await _db.cacheRecipeDetail(detail);
      }
      return page;
    } on QuotaExceededException {
      return _fallbackSearch(
        localFiltered: localFiltered,
        maxReadyTime: maxReadyTime,
        excludeRecipeIds: excludeRecipeIds,
        number: number,
      );
    } on ApiException {
      return _fallbackSearch(
        localFiltered: localFiltered,
        maxReadyTime: maxReadyTime,
        excludeRecipeIds: excludeRecipeIds,
        number: number,
      );
    }
  }

  Future<List<RecipeSummary>> _fallbackSearch({
    required List<RecipeSummary> localFiltered,
    int? maxReadyTime,
    Set<int> excludeRecipeIds = const {},
    int number = 20,
  }) async {
    var cached = await _db.getCachedSummaries();
    cached = _applyLocalFilters(
      cached,
      maxReadyTime: maxReadyTime,
      excludeRecipeIds: excludeRecipeIds,
    );
    final seen = localFiltered.map((r) => r.id).toSet();
    final merged = [
      ...localFiltered,
      ...cached.where((r) => !seen.contains(r.id)),
    ];
    if (merged.isNotEmpty) return merged.take(number).toList();
    if (localFiltered.isNotEmpty) return localFiltered;
    throw ApiException('Aucune recette trouvée (hors ligne).');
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
    // Recettes personnelles
    if (UserRecipeIds.isUser(id)) {
      final user = await _db.getUserRecipe(id);
      if (user != null) {
        await _db.cacheRecipeDetail(user);
        return user;
      }
      throw ApiException('Recette introuvable.');
    }

    // IDs négatifs = recettes françaises embarquées.
    if (id < 0) {
      final fr = await FrenchRecipeStore.instance.byId(id);
      if (fr != null) {
        await _db.cacheRecipeDetail(fr);
        return fr;
      }
    }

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

  Future<RecipeDetail> saveUserRecipe(RecipeDetail detail) =>
      _db.saveUserRecipe(detail);

  Future<void> deleteUserRecipe(int id) => _db.deleteUserRecipe(id);

  Future<RecipeSummary?> findUserRecipeBySource({
    required RecipeSourceType sourceType,
    required String sourceUrl,
  }) {
    return _db.findUserRecipeBySource(
      sourceType: sourceType,
      sourceUrl: sourceUrl,
    );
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

    // Match local French recipes against fridge ingredients.
    final frMatches = await _matchFrenchFridge(
      ingredients: ingredients,
      maxMissing: maxMissing,
      dietFilter: dietFilter,
      excludeRecipeIds: excludeRecipeIds,
    );

    List<RecipeSummary> apiResults = [];
    try {
      final raw = await _client.findByIngredients(
        ingredients: englishIngredients,
        number: number,
        ranking: 2,
        ignorePantry: true,
      );

      apiResults = raw
          .map((e) => RecipeSummary.fromByIngredientsJson(e as Map<String, dynamic>))
          .map(_localizeSummaryIngredients)
          .where((r) => (r.missedIngredientCount ?? 99) <= maxMissing)
          .where((r) => !excludeRecipeIds.contains(r.id))
          .toList();
    } catch (_) {
      // Hors ligne / quota : on s'appuie sur la base FR.
    }

    if (excludeEn.isNotEmpty) {
      apiResults = apiResults.where((r) {
        final used = r.usedIngredients.map((e) => e.toLowerCase());
        final missed = r.missedIngredients.map((e) => e.toLowerCase());
        for (final ex in excludeEn) {
          if (used.any((u) => u.contains(ex) || ex.contains(u))) return false;
          if (missed.any((u) => u.contains(ex) || ex.contains(u))) return false;
        }
        return true;
      }).toList();
    }

    var results = [...frMatches, ...apiResults];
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

  Future<List<RecipeSummary>> _matchFrenchFridge({
    required List<String> ingredients,
    required int maxMissing,
    DietFilter? dietFilter,
    Set<int> excludeRecipeIds = const {},
  }) async {
    final fridge = ingredients.map((e) => e.toLowerCase().trim()).toList();
    final all = await FrenchRecipeStore.instance.all();
    final out = <RecipeSummary>[];

    for (final detail in all) {
      if (excludeRecipeIds.contains(detail.id)) continue;
      if (dietFilter == DietFilter.vegan && !detail.vegan) continue;
      if (dietFilter == DietFilter.vegetarian &&
          !(detail.vegetarian || detail.vegan)) {
        continue;
      }

      final pantry = const {
        'sel',
        'poivre',
        'huile',
        'huile d\'olive',
        'eau',
        'beurre',
        'muscade',
      };
      final recipeIngs = detail.ingredients
          .map((i) => i.name.toLowerCase())
          .where((n) => n.isNotEmpty && !pantry.contains(n))
          .toList();
      if (recipeIngs.isEmpty) continue;

      final used = <String>[];
      final missed = <String>[];
      for (final ing in recipeIngs) {
        final hit = fridge.any(
          (f) => ing.contains(f) || f.contains(ing) || _fuzzyFridge(f, ing),
        );
        if (hit) {
          used.add(ing);
        } else {
          missed.add(ing);
        }
      }
      if (missed.length > maxMissing) continue;
      if (used.isEmpty) continue;

      out.add(
        RecipeSummary(
          id: detail.id,
          title: detail.title,
          image: detail.image,
          readyInMinutes: detail.readyInMinutes,
          servings: detail.servings,
          vegetarian: detail.vegetarian,
          vegan: detail.vegan,
          usedIngredientCount: used.length,
          missedIngredientCount: missed.length,
          usedIngredients: used,
          missedIngredients: missed,
        ),
      );
    }
    return out;
  }

  bool _fuzzyFridge(String fridgeItem, String recipeIng) {
    // "comte" / "comté" / "comte cheese"
    final a = fridgeItem.replaceAll('é', 'e').replaceAll('è', 'e');
    final b = recipeIng.replaceAll('é', 'e').replaceAll('è', 'e');
    return a.contains(b) || b.contains(a);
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
      await _db.upsertRecipeSummaries([recipe]);
    }
  }

  Future<void> markCooked(RecipeSummary recipe) async {
    await _db.markCooked(recipe);
    await _db.upsertRecipeSummaries([recipe]);
  }

  Future<List<CookedRecipe>> getCookedHistory() => _db.getCookedHistory();

  /// Recherche 100 % locale (favoris, cache, historique, menu).
  Future<List<RecipeSummary>> searchLocalLibrary({
    String? query,
    DietFilter? diet,
    int? maxReadyTime,
    String source = 'all',
  }) {
    return _db.searchLocalLibrary(
      query: query,
      diet: diet == DietFilter.vegan ? 'vegan' : null,
      maxReadyTime: maxReadyTime,
      source: source,
    );
  }
}
