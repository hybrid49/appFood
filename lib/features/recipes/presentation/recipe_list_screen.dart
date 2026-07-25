import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/spoonacular_client.dart';
import '../../../core/providers/providers.dart';
import '../../../shared/models/recipe.dart';
import '../../../shared/widgets/recipe_card.dart';
import '../../recipes/data/recipe_repository.dart';

final _recipeListProvider = FutureProvider.autoDispose<List<RecipeSummary>>((ref) async {
  final repo = ref.watch(recipeRepositoryProvider);
  final diet = ref.watch(dietFilterProvider);
  final query = ref.watch(searchQueryProvider);
  final quick = ref.watch(quickTimeFilterProvider);
  final intolerances = ref.watch(intolerancesProvider);
  final exclusions = ref.watch(exclusionsProvider);
  final hideRecent = ref.watch(hideRecentlyCookedProvider);
  final prefs = ref.watch(userPreferencesProvider);

  Set<int> excludeIds = {};
  if (hideRecent) {
    excludeIds = await ref.watch(databaseProvider).getRecentlyCookedIds(
          withinDays: prefs.recentCookedDays,
        );
  }

  return repo.searchRecipes(
    query: query,
    diet: diet,
    maxReadyTime: quick.maxMinutes,
    intolerances: intolerances,
    excludeIngredients: exclusions,
    excludeRecipeIds: excludeIds,
  );
});

class RecipeListScreen extends ConsumerStatefulWidget {
  const RecipeListScreen({super.key});

  @override
  ConsumerState<RecipeListScreen> createState() => _RecipeListScreenState();
}

class _RecipeListScreenState extends ConsumerState<RecipeListScreen> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final diet = ref.watch(dietFilterProvider);
    final quick = ref.watch(quickTimeFilterProvider);
    final asyncRecipes = ref.watch(_recipeListProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Découvrir'),
        actions: [
          IconButton(
            tooltip: 'Ma bibliothèque',
            onPressed: () => context.go('/library'),
            icon: const Icon(Icons.bookmark_outline),
          ),
          IconButton(
            tooltip: 'Réglages',
            onPressed: () => context.push('/settings'),
            icon: const Icon(Icons.tune),
          ),
          IconButton(
            tooltip: 'Actualiser',
            onPressed: () => ref.invalidate(_recipeListProvider),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(
              'Nouvelles recettes via Spoonacular (consomme le quota API).',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.outline,
                  ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _controller,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Nouvelle recherche (ex. pasta, curry…)',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _controller.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _controller.clear();
                          ref.read(searchQueryProvider.notifier).state = '';
                          setState(() {});
                        },
                      )
                    : null,
              ),
              onChanged: (_) => setState(() {}),
              onSubmitted: (value) {
                ref.read(searchQueryProvider.notifier).state = value.trim();
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<DietFilter>(
              segments: const [
                ButtonSegment(
                  value: DietFilter.vegetarian,
                  label: Text('Végétarien'),
                  icon: Icon(Icons.eco_outlined),
                ),
                ButtonSegment(
                  value: DietFilter.vegan,
                  label: Text('Végan'),
                  icon: Icon(Icons.spa_outlined),
                ),
              ],
              selected: {diet},
              onSelectionChanged: (s) {
                ref.read(dietFilterProvider.notifier).state = s.first;
              },
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 8,
                children: QuickTimeFilter.values.map((f) {
                  return ChoiceChip(
                    label: Text(f.label == 'Tous' ? 'Temps' : f.label),
                    selected: quick == f,
                    onSelected: (_) {
                      ref.read(quickTimeFilterProvider.notifier).state = f;
                    },
                  );
                }).toList(),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: asyncRecipes.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => _ErrorView(
                message: e.toString(),
                onRetry: () => ref.invalidate(_recipeListProvider),
                isQuota: e is QuotaExceededException,
              ),
              data: (recipes) {
                if (recipes.isEmpty) {
                  return const Center(child: Text('Aucune recette trouvée.'));
                }
                return RefreshIndicator(
                  onRefresh: () async => ref.invalidate(_recipeListProvider),
                  child: GridView.builder(
                    padding: const EdgeInsets.all(12),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      childAspectRatio: 0.72,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                    ),
                    itemCount: recipes.length,
                    itemBuilder: (context, index) {
                      final recipe = recipes[index];
                      return RecipeCard(
                        recipe: recipe,
                        onTap: () => context.push('/recipe/${recipe.id}'),
                      );
                    },
                  ),
                );
              },
            ),
          ),
          const _AttributionBar(),
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({
    required this.message,
    required this.onRetry,
    this.isQuota = false,
  });

  final String message;
  final VoidCallback onRetry;
  final bool isQuota;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isQuota ? Icons.hourglass_disabled : Icons.cloud_off,
              size: 48,
              color: Theme.of(context).colorScheme.error,
            ),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Réessayer'),
            ),
            if (isQuota) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => context.go('/library'),
                child: const Text('Voir ma bibliothèque hors ligne'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AttributionBar extends StatelessWidget {
  const _AttributionBar();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Text(
          'Powered by Spoonacular',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.outline,
              ),
        ),
      ),
    );
  }
}
