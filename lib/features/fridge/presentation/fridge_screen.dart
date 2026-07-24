import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/app_database.dart';
import '../../../core/network/spoonacular_client.dart';
import '../../../core/providers/providers.dart';
import '../../../shared/models/recipe.dart';
import '../../../shared/widgets/recipe_card.dart';
import '../../recipes/data/recipe_repository.dart';

final _fridgeResultsProvider =
    StateProvider.autoDispose<AsyncValue<List<RecipeSummary>>>((ref) {
  return const AsyncValue.data([]);
});

class FridgeScreen extends ConsumerStatefulWidget {
  const FridgeScreen({super.key});

  @override
  ConsumerState<FridgeScreen> createState() => _FridgeScreenState();
}

class _FridgeScreenState extends ConsumerState<FridgeScreen> {
  final _input = TextEditingController();
  List<IngredientSuggestion> _suggestions = [];
  bool _loadingSuggestions = false;
  bool _searching = false;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _onQueryChanged(String value) async {
    if (value.trim().length < 2) {
      setState(() => _suggestions = []);
      return;
    }
    setState(() => _loadingSuggestions = true);
    try {
      final results =
          await ref.read(recipeRepositoryProvider).autocompleteIngredients(value);
      if (mounted) setState(() => _suggestions = results);
    } catch (_) {
      if (mounted) setState(() => _suggestions = []);
    } finally {
      if (mounted) setState(() => _loadingSuggestions = false);
    }
  }

  Future<void> _addIngredient(String name) async {
    await AppDatabase.instance.addFridgeItem(name);
    _input.clear();
    setState(() => _suggestions = []);
    ref.invalidate(fridgeItemsProvider);
  }

  Future<void> _suggestLeftovers() async {
    final items = await AppDatabase.instance.getFridgeItems();
    if (!mounted) return;
    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ajoutez d\'abord des ingrédients.')),
      );
      return;
    }
    setState(() => _searching = true);
    ref.read(_fridgeResultsProvider.notifier).state = const AsyncValue.loading();
    try {
      final results =
          await ref.read(recipeRepositoryProvider).fridgeLeftoverSuggestions(
                ingredients: items.map((e) => e.name).toList(),
                diet: ref.read(dietFilterProvider),
                excludeIngredients: ref.read(exclusionsProvider),
              );
      ref.read(_fridgeResultsProvider.notifier).state = AsyncValue.data(results);
      if (mounted && results.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Aucune idée proche. Essayez d\'assouplir les manquants.'),
          ),
        );
      }
    } catch (e, st) {
      ref.read(_fridgeResultsProvider.notifier).state = AsyncValue.error(e, st);
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _searchRecipes() async {
    final items = await AppDatabase.instance.getFridgeItems();
    if (!mounted) return;
    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ajoutez d\'abord des ingrédients à votre frigo.')),
      );
      return;
    }

    setState(() => _searching = true);
    ref.read(_fridgeResultsProvider.notifier).state = const AsyncValue.loading();

    try {
      final maxMissing = ref.read(maxMissingIngredientsProvider);
      final diet = ref.read(dietFilterProvider);
      final results = await ref.read(recipeRepositoryProvider).findByFridgeIngredients(
            ingredients: items.map((e) => e.name).toList(),
            maxMissing: maxMissing,
            dietFilter: diet,
            excludeIngredients: ref.read(exclusionsProvider),
          );
      ref.read(_fridgeResultsProvider.notifier).state = AsyncValue.data(results);
    } catch (e, st) {
      ref.read(_fridgeResultsProvider.notifier).state = AsyncValue.error(e, st);
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fridgeAsync = ref.watch(fridgeItemsProvider);
    final maxMissing = ref.watch(maxMissingIngredientsProvider);
    final diet = ref.watch(dietFilterProvider);
    final results = ref.watch(_fridgeResultsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mon frigo'),
        actions: [
          IconButton(
            tooltip: 'Vider le frigo',
            onPressed: () async {
              await AppDatabase.instance.clearFridge();
              ref.invalidate(fridgeItemsProvider);
              ref.read(_fridgeResultsProvider.notifier).state = const AsyncValue.data([]);
            },
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: TextField(
              controller: _input,
              decoration: InputDecoration(
                hintText: 'Ajouter un ingrédient (ex. tomate, riz…)',
                prefixIcon: const Icon(Icons.add),
                suffixIcon: _loadingSuggestions
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : IconButton(
                        icon: const Icon(Icons.done),
                        onPressed: () {
                          if (_input.text.trim().isNotEmpty) {
                            _addIngredient(_input.text);
                          }
                        },
                      ),
              ),
              onChanged: _onQueryChanged,
              onSubmitted: (v) {
                if (v.trim().isNotEmpty) _addIngredient(v);
              },
            ),
          ),
          if (_suggestions.isNotEmpty)
            SizedBox(
              height: 48,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                scrollDirection: Axis.horizontal,
                itemCount: _suggestions.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final s = _suggestions[i];
                  return ActionChip(
                    label: Text(s.name),
                    onPressed: () => _addIngredient(s.name),
                  );
                },
              ),
            ),
          fridgeAsync.when(
            loading: () => const LinearProgressIndicator(),
            error: (e, _) => Text(e.toString()),
            data: (items) => Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: items
                    .map(
                      (item) => InputChip(
                        label: Text(item.name),
                        onDeleted: () async {
                          await AppDatabase.instance.removeFridgeItem(item.id);
                          ref.invalidate(fridgeItemsProvider);
                        },
                      ),
                    )
                    .toList(),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Ingrédients manquants max : $maxMissing',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                Slider(
                  value: maxMissing.toDouble(),
                  min: 0,
                  max: 5,
                  divisions: 5,
                  label: '$maxMissing',
                  onChanged: (v) {
                    ref.read(maxMissingIngredientsProvider.notifier).state = v.round();
                  },
                ),
                SegmentedButton<DietFilter>(
                  segments: const [
                    ButtonSegment(value: DietFilter.vegetarian, label: Text('Végé')),
                    ButtonSegment(value: DietFilter.vegan, label: Text('Végan')),
                  ],
                  selected: {diet},
                  onSelectionChanged: (s) {
                    ref.read(dietFilterProvider.notifier).state = s.first;
                  },
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _searching ? null : _searchRecipes,
                  icon: _searching
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.restaurant_menu),
                  label: Text(_searching ? 'Recherche…' : 'Trouver des recettes'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _searching ? null : _suggestLeftovers,
                  icon: const Icon(Icons.auto_awesome),
                  label: const Text('Idées avec mon frigo (2–3 recettes)'),
                ),
              ],
            ),
          ),
          const Divider(height: 24),
          Expanded(
            child: results.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    e is QuotaExceededException
                        ? 'Quota API atteint. Réessayez demain ou utilisez le cache.'
                        : e.toString(),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
              data: (recipes) {
                if (recipes.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Ajoutez vos ingrédients puis lancez la recherche.\n'
                        'Les recettes avec peu d\'ingrédients manquants apparaîtront ici.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }
                return GridView.builder(
                  padding: const EdgeInsets.all(12),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 0.68,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                  ),
                  itemCount: recipes.length,
                  itemBuilder: (context, index) {
                    final recipe = recipes[index];
                    return Column(
                      children: [
                        Expanded(
                          child: RecipeCard(
                            recipe: recipe,
                            onTap: () => context.push('/recipe/${recipe.id}'),
                          ),
                        ),
                        if (recipe.missedIngredients.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              'Manque : ${recipe.missedIngredients.take(3).join(', ')}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall,
                              textAlign: TextAlign.center,
                            ),
                          ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
