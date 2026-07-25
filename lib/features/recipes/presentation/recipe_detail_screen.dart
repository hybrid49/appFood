import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/app_database.dart';
import '../../../core/i18n/ingredient_substitutions.dart';
import '../../../core/network/spoonacular_client.dart';
import '../../../core/providers/providers.dart';
import '../../../core/utils/serving_scaler.dart';
import '../../../shared/models/recipe.dart';
import '../../library/presentation/library_screen.dart';

final _recipeDetailProvider =
    FutureProvider.autoDispose.family<RecipeDetail, int>((ref, id) async {
  return ref.watch(recipeRepositoryProvider).getRecipeDetail(id);
});

final _isFavoriteProvider =
    FutureProvider.autoDispose.family<bool, int>((ref, id) async {
  return ref.watch(recipeRepositoryProvider).isFavorite(id);
});

class RecipeDetailScreen extends ConsumerStatefulWidget {
  const RecipeDetailScreen({super.key, required this.recipeId});

  final int recipeId;

  @override
  ConsumerState<RecipeDetailScreen> createState() => _RecipeDetailScreenState();
}

class _RecipeDetailScreenState extends ConsumerState<RecipeDetailScreen> {
  int? _selectedServings;

  @override
  void didUpdateWidget(covariant RecipeDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.recipeId != widget.recipeId) {
      _selectedServings = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final asyncDetail = ref.watch(_recipeDetailProvider(widget.recipeId));
    final asyncFav = ref.watch(_isFavoriteProvider(widget.recipeId));

    return Scaffold(
      body: asyncDetail.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Scaffold(
          appBar: AppBar(),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(e.toString(), textAlign: TextAlign.center),
                  if (e is QuotaExceededException) ...[
                    const SizedBox(height: 8),
                    const Text('Le détail n\'est pas en cache. Réessayez demain.'),
                  ],
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () =>
                        ref.invalidate(_recipeDetailProvider(widget.recipeId)),
                    child: const Text('Réessayer'),
                  ),
                ],
              ),
            ),
          ),
        ),
        data: (detail) {
          final profileServings = ref.watch(servingProfileProvider).servings;
          final selected = _selectedServings ?? detail.servings ?? profileServings;
          final scale = ServingScaler.factor(
            baseServings: detail.servings,
            selectedServings: selected,
          );
          final isFav = asyncFav.valueOrNull ?? false;

          return CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: 240,
                pinned: true,
                flexibleSpace: FlexibleSpaceBar(
                  title: Text(
                    detail.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 16),
                  ),
                  background: detail.image != null
                      ? CachedNetworkImage(imageUrl: detail.image!, fit: BoxFit.cover)
                      : Container(color: Theme.of(context).colorScheme.surfaceContainerHighest),
                ),
                actions: [
                  IconButton(
                    tooltip: isFav ? 'Retirer des favoris' : 'Ajouter aux favoris',
                    onPressed: () async {
                      await ref.read(recipeRepositoryProvider).toggleFavorite(
                            RecipeSummary.fromDetail(detail),
                          );
                      ref.invalidate(_isFavoriteProvider(widget.recipeId));
                      ref.invalidate(favoritesProvider);
                      ref.invalidate(libraryRecipesProvider);
                    },
                    icon: Icon(isFav ? Icons.favorite : Icons.favorite_border),
                  ),
                  IconButton(
                    tooltip: 'Ajouter au menu',
                    onPressed: () => _showAddToMenuSheet(context, detail, selected),
                    icon: const Icon(Icons.calendar_month_outlined),
                  ),
                  IconButton(
                    tooltip: 'Mode cuisine',
                    onPressed: () => context.push(
                      '/cook/${detail.id}?servings=$selected',
                    ),
                    icon: const Icon(Icons.soup_kitchen_outlined),
                  ),
                ],
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (detail.vegan)
                            const Chip(avatar: Icon(Icons.spa, size: 18), label: Text('Végan'))
                          else if (detail.vegetarian)
                            const Chip(avatar: Icon(Icons.eco, size: 18), label: Text('Végétarien')),
                          if (detail.readyInMinutes != null)
                            Chip(
                              avatar: const Icon(Icons.schedule, size: 18),
                              label: Text('${detail.readyInMinutes} min'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      _ServingsSelector(
                        value: selected,
                        baseServings: detail.servings,
                        onChanged: (v) => setState(() => _selectedServings = v),
                      ),
                      const SizedBox(height: 20),
                      Text('Ingrédients', style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 8),
                      ...detail.ingredients.map(
                        (ing) => ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.check_circle_outline, size: 20),
                          title: Text(
                            ServingScaler.formatIngredient(ing, scale: scale),
                          ),
                          trailing: IngredientSubstitutions.alternativesFor(ing.name)
                                  .isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Substitutions',
                                  icon: const Icon(Icons.swap_horiz, size: 20),
                                  onPressed: () => _showSubstitutions(context, ing.name),
                                ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.tonalIcon(
                              onPressed: () => context.push(
                                '/cook/${detail.id}?servings=$selected',
                              ),
                              icon: const Icon(Icons.soup_kitchen),
                              label: const Text('Mode cuisine'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                await AppDatabase.instance.markCooked(
                                  RecipeSummary.fromDetail(detail),
                                );
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Marqué comme déjà cuisiné'),
                                    ),
                                  );
                                }
                              },
                              icon: const Icon(Icons.check),
                              label: const Text('Cuisiné'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text('Préparation', style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 8),
                      if (detail.steps.isEmpty)
                        const Text('Aucune étape détaillée fournie par l\'API.')
                      else
                        ...detail.steps.map(
                          (step) => Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CircleAvatar(
                                  radius: 14,
                                  child: Text('${step.number}', style: const TextStyle(fontSize: 12)),
                                ),
                                const SizedBox(width: 12),
                                Expanded(child: Text(step.step)),
                              ],
                            ),
                          ),
                        ),
                      const SizedBox(height: 24),
                      Text(
                        'Powered by Spoonacular',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context).colorScheme.outline,
                            ),
                      ),
                      const SizedBox(height: 32),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showAddToMenuSheet(
    BuildContext context,
    RecipeDetail detail,
    int servings,
  ) async {
    final weekStart = ref.read(weekStartProvider);
    DateTime selectedDay = weekStart;
    MealSlot selectedSlot = MealSlot.lunch;
    var menuServings = servings;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 16,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Ajouter au menu', style: Theme.of(ctx).textTheme.titleLarge),
                  const SizedBox(height: 12),
                  Text('Jour', style: Theme.of(ctx).textTheme.titleSmall),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 48,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: 7,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (_, i) {
                        final day = weekStart.add(Duration(days: i));
                        final selected = day.year == selectedDay.year &&
                            day.month == selectedDay.month &&
                            day.day == selectedDay.day;
                        final labels = ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim'];
                        return ChoiceChip(
                          label: Text('${labels[i]} ${day.day}'),
                          selected: selected,
                          onSelected: (_) => setModalState(() => selectedDay = day),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<MealSlot>(
                    segments: const [
                      ButtonSegment(value: MealSlot.lunch, label: Text('Déjeuner')),
                      ButtonSegment(value: MealSlot.dinner, label: Text('Dîner')),
                    ],
                    selected: {selectedSlot},
                    onSelectionChanged: (s) => setModalState(() => selectedSlot = s.first),
                  ),
                  const SizedBox(height: 16),
                  _ServingsSelector(
                    value: menuServings,
                    baseServings: detail.servings,
                    onChanged: (v) => setModalState(() => menuServings = v),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () async {
                      await AppDatabase.instance.upsertMealPlan(
                        date: selectedDay,
                        slot: selectedSlot,
                        recipe: RecipeSummary.fromDetail(detail),
                        servings: menuServings,
                      );
                      ref.invalidate(mealPlanProvider);
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Ajouté : ${selectedSlot.label} · $menuServings portion${menuServings > 1 ? 's' : ''}',
                            ),
                          ),
                        );
                      }
                    },
                    child: const Text('Confirmer'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showSubstitutions(BuildContext context, String ingredientName) {
    final subs = IngredientSubstitutions.forIngredient(ingredientName);
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'À la place de « $ingredientName »',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              if (subs.isEmpty)
                const Text('Aucune suggestion connue.')
              else
                ...subs.expand(
                  (s) => [
                    ...s.alternatives.map(
                      (a) => ListTile(
                        leading: const Icon(Icons.swap_horiz),
                        title: Text(a),
                        subtitle: s.note != null ? Text(s.note!) : null,
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }
}

class _ServingsSelector extends StatelessWidget {
  const _ServingsSelector({
    required this.value,
    required this.onChanged,
    this.baseServings,
  });

  final int value;
  final int? baseServings;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.restaurant, color: theme.colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Portions', style: theme.textTheme.titleSmall),
                if (baseServings != null && baseServings != value)
                  Text(
                    'Recette de base : $baseServings',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.outline,
                    ),
                  ),
              ],
            ),
          ),
          IconButton.filledTonal(
            onPressed: value > 1 ? () => onChanged(value - 1) : null,
            icon: const Icon(Icons.remove),
            tooltip: 'Moins',
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              '$value',
              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),
          IconButton.filledTonal(
            onPressed: value < 20 ? () => onChanged(value + 1) : null,
            icon: const Icon(Icons.add),
            tooltip: 'Plus',
          ),
        ],
      ),
    );
  }
}
