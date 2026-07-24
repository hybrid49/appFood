import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/providers.dart';
import '../../../shared/models/recipe.dart';
import '../../../shared/widgets/recipe_card.dart';

class BatchCookingScreen extends ConsumerStatefulWidget {
  const BatchCookingScreen({super.key});

  @override
  ConsumerState<BatchCookingScreen> createState() => _BatchCookingScreenState();
}

class _BatchCookingScreenState extends ConsumerState<BatchCookingScreen> {
  final Set<int> _selected = {};
  List<RecipeSummary> _seeds = [];
  List<RecipeSummary> _companions = [];
  bool _loadingSeeds = true;
  bool _loadingCompanions = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadSeeds();
  }

  Future<void> _loadSeeds() async {
    setState(() {
      _loadingSeeds = true;
      _error = null;
    });
    try {
      final diet = ref.read(dietFilterProvider);
      final recipes = await ref.read(recipeRepositoryProvider).searchRecipes(
            diet: diet,
            number: 12,
            maxReadyTime: ref.read(quickTimeFilterProvider).maxMinutes,
            intolerances: ref.read(intolerancesProvider),
            excludeIngredients: ref.read(exclusionsProvider),
          );
      if (!mounted) return;
      setState(() {
        _seeds = recipes;
        _loadingSeeds = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loadingSeeds = false;
      });
    }
  }

  Future<void> _findCompanions() async {
    if (_selected.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sélectionnez 1 à 3 recettes de base.')),
      );
      return;
    }
    setState(() {
      _loadingCompanions = true;
      _companions = [];
    });
    try {
      final results = await ref.read(recipeRepositoryProvider).findBatchCompanions(
            seedRecipeIds: _selected.toList(),
            diet: ref.read(dietFilterProvider),
            maxReadyTime: ref.read(quickTimeFilterProvider).maxMinutes,
            intolerances: ref.read(intolerancesProvider),
            excludeIngredients: ref.read(exclusionsProvider),
          );
      if (!mounted) return;
      setState(() {
        _companions = results;
        _loadingCompanions = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loadingCompanions = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Batch cooking')),
      body: _loadingSeeds
          ? const Center(child: CircularProgressIndicator())
          : _error != null && _seeds.isEmpty
              ? Center(child: Text(_error!))
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(
                      'Choisissez 1 à 3 recettes, puis trouvez des plats qui partagent des bases (riz, sauce, légumes…).',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 12),
                    ..._seeds.map((recipe) {
                      final selected = _selected.contains(recipe.id);
                      return CheckboxListTile(
                        value: selected,
                        title: Text(recipe.title),
                        subtitle: recipe.readyInMinutes != null
                            ? Text('${recipe.readyInMinutes} min')
                            : null,
                        onChanged: (v) {
                          setState(() {
                            if (v == true) {
                              if (_selected.length >= 3) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Maximum 3 recettes de base.'),
                                  ),
                                );
                                return;
                              }
                              _selected.add(recipe.id);
                            } else {
                              _selected.remove(recipe.id);
                            }
                          });
                        },
                      );
                    }),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      onPressed: _loadingCompanions ? null : _findCompanions,
                      icon: _loadingCompanions
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.auto_awesome),
                      label: const Text('Proposer des recettes complémentaires'),
                    ),
                    if (_companions.isNotEmpty) ...[
                      const SizedBox(height: 24),
                      Text(
                        'Suggestions batch',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          childAspectRatio: 0.72,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                        ),
                        itemCount: _companions.length,
                        itemBuilder: (context, index) {
                          final recipe = _companions[index];
                          return RecipeCard(
                            recipe: recipe,
                            onTap: () => context.push('/recipe/${recipe.id}'),
                          );
                        },
                      ),
                    ],
                  ],
                ),
    );
  }
}
