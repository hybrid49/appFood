import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/data/recipe_image_store.dart';
import '../../../core/database/app_database.dart';
import '../../../core/i18n/ingredient_substitutions.dart';
import '../../../core/network/spoonacular_client.dart';
import '../../../core/providers/providers.dart';
import '../../../core/utils/serving_scaler.dart';
import '../../../shared/models/recipe.dart';
import '../../../shared/utils/recipe_title.dart';
import '../../../shared/widgets/local_video_player.dart';
import '../../../shared/widgets/provenance_hint.dart';
import '../../../shared/widgets/recipe_image.dart';
import '../../import/data/instagram_embed_parser.dart';
import '../../import/data/source_launcher.dart';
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
    final theme = Theme.of(context);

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
                    const Text(
                      'Le détail n\'est pas en cache. Réessayez demain.',
                    ),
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
          final selected =
              _selectedServings ?? detail.servings ?? profileServings;
          final scale = ServingScaler.factor(
            baseServings: detail.servings,
            selectedServings: selected,
          );
          final isFav = asyncFav.valueOrNull ?? false;
          final title = RecipeTitle.display(detail.title);

          return CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: 260,
                pinned: true,
                stretch: true,
                backgroundColor: theme.scaffoldBackgroundColor,
                foregroundColor: theme.colorScheme.onSurface,
                flexibleSpace: FlexibleSpaceBar(
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      RecipeImage(
                        source: detail.image,
                        placeholder: ColoredBox(
                          color: theme.colorScheme.primaryContainer,
                          child: Center(
                            child: Text(
                              title.isNotEmpty ? title[0].toUpperCase() : '?',
                              style: theme.textTheme.displaySmall?.copyWith(
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ),
                        ),
                      ),
                      // Voile clair en haut : icônes foncées lisibles sur la photo.
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.center,
                            colors: [
                              Color(0xD9FAFAF7),
                              Color(0x00FAFAF7),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                actions: [
                  if (UserRecipeIds.isUser(detail.id)) ...[
                    IconButton(
                      tooltip: 'Modifier',
                      onPressed: () =>
                          context.push('/recipe-edit/${detail.id}'),
                      icon: const Icon(Icons.edit_outlined),
                    ),
                    IconButton(
                      tooltip: 'Supprimer',
                      onPressed: () => _confirmDelete(context, detail),
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ],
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
                    onPressed: () =>
                        _showAddToMenuSheet(context, detail, selected),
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
              // Titre toujours sur fond uni — jamais posé sur la photo.
              SliverPersistentHeader(
                pinned: true,
                delegate: _PinnedTitleHeader(title: title),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (detail.vegan)
                            _InfoPill(
                              icon: Icons.spa_outlined,
                              label: 'Végan',
                            )
                          else if (detail.vegetarian)
                            _InfoPill(
                              icon: Icons.eco_outlined,
                              label: 'Végétarien',
                            ),
                          if (detail.readyInMinutes != null)
                            _InfoPill(
                              icon: Icons.schedule,
                              label: '${detail.readyInMinutes} min',
                            ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      if (detail.sourceType == RecipeSourceType.instagram) ...[
                        _InstagramSourceCard(detail: detail),
                        const SizedBox(height: 20),
                      ],
                      if (detail.summary != null &&
                          detail.summary!.trim().isNotEmpty) ...[
                        Text(
                          'Description',
                          style: theme.textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          htmlToPlainText(detail.summary!),
                          style: theme.textTheme.bodyLarge?.copyWith(height: 1.45),
                        ),
                        const SizedBox(height: 20),
                      ],
                      if (detail.videoPath != null &&
                          detail.videoPath!.isNotEmpty) ...[
                        Text(
                          'Vidéo',
                          style: theme.textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 8),
                        LocalVideoPlayer(path: detail.videoPath!),
                        const SizedBox(height: 20),
                      ],
                      _ServingsSelector(
                        value: selected,
                        baseServings: detail.servings,
                        onChanged: (v) =>
                            setState(() => _selectedServings = v),
                      ),
                      const SizedBox(height: 28),
                      Text(
                        'Ingrédients',
                        style: theme.textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 10),
                      ...detail.ingredients.map(
                        (ing) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Icon(
                                  Icons.circle,
                                  size: 6,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      ServingScaler.formatIngredient(
                                        ing,
                                        scale: scale,
                                      ),
                                      style: theme.textTheme.bodyLarge,
                                    ),
                                    ProvenanceHint(
                                      confidence: ing.confidence,
                                      provenance: ing.provenance,
                                      timestampSeconds: ing.timestampSeconds,
                                    ),
                                  ],
                                ),
                              ),
                              if (IngredientSubstitutions.alternativesFor(
                                    ing.name,
                                  ).isNotEmpty)
                                IconButton(
                                  tooltip: 'Substitutions',
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(Icons.swap_horiz, size: 20),
                                  onPressed: () =>
                                      _showSubstitutions(context, ing.name),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: () => context.push(
                            '/cook/${detail.id}?servings=$selected',
                          ),
                          icon: const Icon(Icons.soup_kitchen),
                          label: const Text('Cuisiner'),
                        ),
                      ),
                      const SizedBox(height: 28),
                      Text(
                        'Préparation',
                        style: theme.textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 14),
                      if (detail.steps.isEmpty)
                        Text(
                          'Pas d\'étapes détaillées pour cette recette.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        )
                      else
                        ...detail.steps.map(
                          (step) => Padding(
                            padding: const EdgeInsets.only(bottom: 18),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SizedBox(
                                  width: 28,
                                  child: Text(
                                    '${step.number}',
                                    style: theme.textTheme.titleLarge?.copyWith(
                                      color: theme.colorScheme.primary,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      if (step.imagePath != null) ...[
                                        RecipeImage(
                                          source: step.imagePath,
                                          height: 140,
                                          width: double.infinity,
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        const SizedBox(height: 8),
                                      ],
                                      Text(
                                        step.step,
                                        style:
                                            theme.textTheme.bodyLarge?.copyWith(
                                          height: 1.45,
                                        ),
                                      ),
                                      if (step.durationMinutes != null ||
                                          (step.temperature != null &&
                                              step.temperature!.isNotEmpty))
                                        Padding(
                                          padding: const EdgeInsets.only(top: 4),
                                          child: Text(
                                            [
                                              if (step.durationMinutes != null)
                                                '${step.durationMinutes} min',
                                              if (step.temperature != null &&
                                                  step.temperature!.isNotEmpty)
                                                step.temperature!,
                                            ].join(' · '),
                                            style: theme.textTheme.bodySmall,
                                          ),
                                        ),
                                      ProvenanceHint(
                                        confidence: step.confidence,
                                        provenance: step.provenance,
                                        timestampSeconds: step.timestampSeconds,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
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

  Future<void> _confirmDelete(BuildContext context, RecipeDetail detail) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer cette recette ?'),
        content: const Text(
          'La recette, ses photos et sa vidéo seront définitivement effacées.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await ref.read(recipeRepositoryProvider).deleteUserRecipe(detail.id);
    ref.invalidate(libraryRecipesProvider);
    if (context.mounted) context.go('/library');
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
                  Text(
                    'Ajouter au menu',
                    style: Theme.of(ctx).textTheme.titleLarge,
                  ),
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
                        final labels = [
                          'Lun',
                          'Mar',
                          'Mer',
                          'Jeu',
                          'Ven',
                          'Sam',
                          'Dim',
                        ];
                        return ChoiceChip(
                          label: Text('${labels[i]} ${day.day}'),
                          selected: selected,
                          onSelected: (_) =>
                              setModalState(() => selectedDay = day),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<MealSlot>(
                    segments: const [
                      ButtonSegment(
                        value: MealSlot.lunch,
                        label: Text('Déjeuner'),
                      ),
                      ButtonSegment(
                        value: MealSlot.dinner,
                        label: Text('Dîner'),
                      ),
                    ],
                    selected: {selectedSlot},
                    onSelectionChanged: (s) =>
                        setModalState(() => selectedSlot = s.first),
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

class _InstagramSourceCard extends StatelessWidget {
  const _InstagramSourceCard({required this.detail});

  final RecipeDetail detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Source', style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            Text('Instagram', style: theme.textTheme.titleMedium),
            if (detail.sourceUrl != null) ...[
              const SizedBox(height: 6),
              SelectableText(
                detail.sourceUrl!,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () async {
                  final opened = await SourceLauncher.open(detail.sourceUrl!);
                  if (!opened && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Impossible d’ouvrir la publication.'),
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.open_in_new),
                label: const Text('Ouvrir la publication'),
              ),
            ],
            if (detail.sourceAuthor != null &&
                detail.sourceAuthor!.trim().isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                '@${detail.sourceAuthor}',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PinnedTitleHeader extends SliverPersistentHeaderDelegate {
  _PinnedTitleHeader({required this.title});

  final String title;

  @override
  double get minExtent => 64;

  @override
  double get maxExtent => 88;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final theme = Theme.of(context);
    final t = (shrinkOffset / (maxExtent - minExtent)).clamp(0.0, 1.0);
    final fontSize = 26 - (4 * t);

    return Material(
      color: theme.scaffoldBackgroundColor,
      elevation: overlapsContent || shrinkOffset > 4 ? 0.5 : 0,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            title,
            maxLines: t > 0.55 ? 1 : 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontSize: fontSize,
              height: 1.15,
            ),
          ),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _PinnedTitleHeader oldDelegate) =>
      oldDelegate.title != title;
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: theme.colorScheme.primary),
          const SizedBox(width: 6),
          Text(label, style: theme.textTheme.labelLarge),
        ],
      ),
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
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outlineVariant),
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
                    'Base : $baseServings',
                    style: theme.textTheme.bodySmall,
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
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              '$value',
              style: theme.textTheme.titleLarge,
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
