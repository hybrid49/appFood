import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/spoonacular_client.dart';
import '../../../core/providers/providers.dart';
import '../../../shared/models/recipe.dart';
import '../../../shared/widgets/recipe_card.dart';
import '../../recipes/data/recipe_repository.dart';

final _recipeListProvider =
    FutureProvider.autoDispose<List<RecipeSummary>>((ref) async {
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
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Découvrir'),
        actions: [
          IconButton(
            tooltip: 'Réglages',
            onPressed: () => context.push('/settings'),
            icon: const Icon(Icons.tune),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: TextField(
              controller: _controller,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Un plat, un ingrédient…',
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
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                _FilterToggle(
                  label: 'Végétarien',
                  selected: diet == DietFilter.vegetarian,
                  onTap: () => ref.read(dietFilterProvider.notifier).state =
                      DietFilter.vegetarian,
                ),
                const SizedBox(width: 8),
                _FilterToggle(
                  label: 'Végan',
                  selected: diet == DietFilter.vegan,
                  onTap: () => ref.read(dietFilterProvider.notifier).state =
                      DietFilter.vegan,
                ),
                const SizedBox(width: 8),
                Container(
                  width: 1,
                  height: 28,
                  color: theme.colorScheme.outlineVariant,
                ),
                const SizedBox(width: 8),
                ...QuickTimeFilter.values.map((f) {
                  final label = f == QuickTimeFilter.none ? 'Tous' : f.label;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _FilterToggle(
                      label: label,
                      selected: quick == f,
                      onTap: () =>
                          ref.read(quickTimeFilterProvider.notifier).state = f,
                    ),
                  );
                }),
              ],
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
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text(
                        'Rien trouvé pour cette recherche.\nEssayez un autre mot, ou un fromage…',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  );
                }
                return RefreshIndicator(
                  onRefresh: () async => ref.invalidate(_recipeListProvider),
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    itemCount: recipes.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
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
        ],
      ),
    );
  }
}

class _FilterToggle extends StatelessWidget {
  const _FilterToggle({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: selected
          ? theme.colorScheme.primaryContainer
          : theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(
          color: selected
              ? theme.colorScheme.primary.withValues(alpha: 0.35)
              : theme.colorScheme.outlineVariant,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Text(
            label,
            style: theme.textTheme.labelLarge?.copyWith(
              color: selected
                  ? theme.colorScheme.onPrimaryContainer
                  : theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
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
              size: 40,
              color: Theme.of(context).colorScheme.error,
            ),
            const SizedBox(height: 12),
            Text(
              isQuota
                  ? 'Quota journalier atteint.\nVos recettes enregistrées restent dispo dans Bibliothèque.'
                  : message,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: onRetry,
              child: const Text('Réessayer'),
            ),
            if (isQuota) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => context.go('/library'),
                child: const Text('Ouvrir la bibliothèque'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
