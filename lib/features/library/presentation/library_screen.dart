import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/providers.dart';
import '../../../shared/models/recipe.dart';
import '../../../shared/widgets/recipe_card.dart';
import '../../recipes/data/recipe_repository.dart';

enum LibrarySource { all, favorites, cooked, viewed }

extension LibrarySourceX on LibrarySource {
  String get label {
    switch (this) {
      case LibrarySource.all:
        return 'Tout';
      case LibrarySource.favorites:
        return 'Favoris';
      case LibrarySource.cooked:
        return 'Cuisinés';
      case LibrarySource.viewed:
        return 'Vus';
    }
  }

  String get apiValue => name;
}

final libraryQueryProvider = StateProvider<String>((ref) => '');
final librarySourceProvider = StateProvider<LibrarySource>((ref) => LibrarySource.favorites);
final libraryDietVeganOnlyProvider = StateProvider<bool>((ref) => false);

final libraryRecipesProvider =
    FutureProvider.autoDispose<List<RecipeSummary>>((ref) async {
  final query = ref.watch(libraryQueryProvider);
  final source = ref.watch(librarySourceProvider);
  final veganOnly = ref.watch(libraryDietVeganOnlyProvider);
  final quick = ref.watch(quickTimeFilterProvider);

  return ref.watch(recipeRepositoryProvider).searchLocalLibrary(
        query: query,
        diet: veganOnly ? DietFilter.vegan : null,
        maxReadyTime: quick.maxMinutes,
        source: source.apiValue,
      );
});

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final source = ref.watch(librarySourceProvider);
    final veganOnly = ref.watch(libraryDietVeganOnlyProvider);
    final quick = ref.watch(quickTimeFilterProvider);
    final asyncRecipes = ref.watch(libraryRecipesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ma bibliothèque'),
        actions: [
          IconButton(
            tooltip: 'Réglages',
            onPressed: () => context.push('/settings'),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(
              'Vos recettes enregistrées — sans internet ni quota API.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.outline,
                  ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _controller,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Rechercher un plat aimé ou cuisiné…',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _controller.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _controller.clear();
                          ref.read(libraryQueryProvider.notifier).state = '';
                          setState(() {});
                        },
                      )
                    : null,
              ),
              onChanged: (value) {
                setState(() {});
                ref.read(libraryQueryProvider.notifier).state = value.trim();
              },
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                for (final s in LibrarySource.values) ...[
                  ChoiceChip(
                    label: Text(s.label),
                    selected: source == s,
                    onSelected: (_) {
                      ref.read(librarySourceProvider.notifier).state = s;
                    },
                  ),
                  const SizedBox(width: 8),
                ],
                FilterChip(
                  label: const Text('Végan'),
                  selected: veganOnly,
                  onSelected: (v) {
                    ref.read(libraryDietVeganOnlyProvider.notifier).state = v;
                  },
                ),
                const SizedBox(width: 8),
                ...QuickTimeFilter.values.where((f) => f != QuickTimeFilter.none).map(
                  (f) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(f.label),
                      selected: quick == f,
                      onSelected: (selected) {
                        ref.read(quickTimeFilterProvider.notifier).state =
                            selected ? f : QuickTimeFilter.none;
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: asyncRecipes.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text(e.toString())),
              data: (recipes) {
                if (recipes.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        _emptyMessage(source),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                    ),
                  );
                }
                return RefreshIndicator(
                  onRefresh: () async {
                    ref.invalidate(libraryRecipesProvider);
                    ref.invalidate(favoritesProvider);
                  },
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
                      final showHeart = source == LibrarySource.favorites ||
                          source == LibrarySource.all;
                      return RecipeCard(
                        recipe: recipe,
                        onTap: () => context.push('/recipe/${recipe.id}'),
                        trailing: showHeart
                            ? IconButton(
                                style: IconButton.styleFrom(
                                  backgroundColor: Colors.white70,
                                ),
                                onPressed: () async {
                                  await ref
                                      .read(recipeRepositoryProvider)
                                      .toggleFavorite(recipe);
                                  ref.invalidate(favoritesProvider);
                                  ref.invalidate(libraryRecipesProvider);
                                },
                                icon: Icon(
                                  source == LibrarySource.favorites
                                      ? Icons.favorite
                                      : Icons.favorite_border,
                                  color: source == LibrarySource.favorites
                                      ? Colors.red
                                      : null,
                                ),
                              )
                            : null,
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

  String _emptyMessage(LibrarySource source) {
    switch (source) {
      case LibrarySource.favorites:
        return 'Aucun favori pour l\'instant.\nOuvrez une recette (onglet Découvrir) et appuyez sur le cœur.';
      case LibrarySource.cooked:
        return 'Aucun plat cuisiné.\nTerminez une recette en mode cuisine pour la retrouver ici.';
      case LibrarySource.viewed:
        return 'Aucune recette vue.\nExplorez l\'onglet Découvrir : elles apparaîtront ici.';
      case LibrarySource.all:
        return 'Bibliothèque vide.\nCherchez des plats dans Découvrir, puis aimez-les ou cuisinez-les.';
    }
  }
}
