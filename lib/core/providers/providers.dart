import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/env.dart';
import '../database/app_database.dart';
import '../network/spoonacular_client.dart';
import '../../features/recipes/data/recipe_repository.dart';
import '../../shared/models/recipe.dart';

export '../prefs/user_preferences.dart'
    show
        exclusionsProvider,
        intolerancesProvider,
        servingProfileProvider,
        quickTimeFilterProvider,
        hideRecentlyCookedProvider,
        userPreferencesProvider,
        ServingProfile,
        QuickTimeFilter,
        ServingProfileX,
        QuickTimeFilterX;

final databaseProvider = Provider<AppDatabase>((ref) => AppDatabase.instance);

final spoonacularClientProvider = Provider<SpoonacularClient>((ref) {
  return SpoonacularClient(apiKey: Env.spoonacularApiKey);
});

final recipeRepositoryProvider = Provider<RecipeRepository>((ref) {
  return RecipeRepository(
    client: ref.watch(spoonacularClientProvider),
    db: ref.watch(databaseProvider),
  );
});

final dietFilterProvider = StateProvider<DietFilter>((ref) => DietFilter.vegetarian);

final searchQueryProvider = StateProvider<String>((ref) => '');

final favoritesProvider = FutureProvider.autoDispose<List<RecipeSummary>>((ref) async {
  return ref.watch(recipeRepositoryProvider).getFavorites();
});

final fridgeItemsProvider = FutureProvider.autoDispose<List<FridgeItem>>((ref) async {
  return ref.watch(databaseProvider).getFridgeItems();
});

final maxMissingIngredientsProvider = StateProvider<int>((ref) => 3);

DateTime mondayOf(DateTime d) {
  final day = DateTime(d.year, d.month, d.day);
  return day.subtract(Duration(days: day.weekday - DateTime.monday));
}

final weekStartProvider = StateProvider<DateTime>((ref) => mondayOf(DateTime.now()));

final mealPlanProvider = FutureProvider.autoDispose<List<MealPlanEntry>>((ref) async {
  final start = ref.watch(weekStartProvider);
  final end = start.add(const Duration(days: 6));
  return ref.watch(databaseProvider).getMealPlanBetween(start, end);
});
