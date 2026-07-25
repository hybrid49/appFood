import 'dart:convert';

import 'package:flutter/services.dart';

import '../../shared/models/recipe.dart';

/// Petite base de recettes françaises végé embarquée (hors Spoonacular).
class FrenchRecipeStore {
  FrenchRecipeStore._();
  static final FrenchRecipeStore instance = FrenchRecipeStore._();

  List<RecipeDetail>? _cache;

  Future<List<RecipeDetail>> all() async {
    if (_cache != null) return _cache!;
    final raw = await rootBundle.loadString('assets/recipes/french_veg.json');
    final list = jsonDecode(raw) as List<dynamic>;
    _cache = list.map((e) {
      final m = e as Map<String, dynamic>;
      final ingredients = ((m['ingredients'] as List?) ?? [])
          .map((i) => RecipeIngredient.fromJson(i as Map<String, dynamic>))
          .toList();
      final steps = ((m['steps'] as List?) ?? [])
          .map((s) => RecipeStep.fromJson(s as Map<String, dynamic>))
          .toList();
      return RecipeDetail(
        id: m['id'] as int,
        title: m['title'] as String,
        image: m['image'] as String?,
        readyInMinutes: m['readyInMinutes'] as int?,
        servings: m['servings'] as int?,
        vegetarian: m['vegetarian'] as bool? ?? true,
        vegan: m['vegan'] as bool? ?? false,
        ingredients: ingredients,
        steps: steps,
        diets: [
          if (m['vegan'] == true) 'vegan',
          if (m['vegetarian'] == true) 'vegetarian',
        ],
      );
    }).toList();
    return _cache!;
  }

  Future<RecipeDetail?> byId(int id) async {
    if (id >= 0) return null;
    final recipes = await all();
    for (final r in recipes) {
      if (r.id == id) return r;
    }
    return null;
  }

  Future<List<RecipeSummary>> search({
    String? query,
    bool veganOnly = false,
    int? maxReadyTime,
  }) async {
    var recipes = await all();
    if (veganOnly) {
      recipes = recipes.where((r) => r.vegan).toList();
    }
    if (maxReadyTime != null) {
      recipes = recipes
          .where((r) => r.readyInMinutes == null || r.readyInMinutes! <= maxReadyTime)
          .toList();
    }
    final q = query?.trim().toLowerCase();
    if (q != null && q.isNotEmpty) {
      recipes = recipes.where((r) {
        if (r.title.toLowerCase().contains(q)) return true;
        return r.ingredients.any(
          (i) =>
              i.name.toLowerCase().contains(q) ||
              i.original.toLowerCase().contains(q),
        );
      }).toList();
    }
    return recipes.map(RecipeSummary.fromDetail).toList();
  }
}
