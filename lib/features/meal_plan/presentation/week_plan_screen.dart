import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/database/app_database.dart';
import '../../../core/providers/providers.dart';
import '../../../shared/models/recipe.dart';

class WeekPlanScreen extends ConsumerWidget {
  const WeekPlanScreen({super.key});

  static const _dayLabels = ['Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi', 'Dimanche'];

  Future<void> _duplicatePreviousWeek(
    BuildContext context,
    WidgetRef ref,
    DateTime weekStart,
  ) async {
    final previous = weekStart.subtract(const Duration(days: 7));
    final count = await AppDatabase.instance.copyWeekPlan(
      fromStart: previous,
      toStart: weekStart,
    );
    ref.invalidate(mealPlanProvider);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            count == 0
                ? 'Aucune recette la semaine précédente'
                : '$count repas copiés depuis la semaine précédente',
          ),
        ),
      );
    }
  }

  Future<void> _shareMenu(List<MealPlanEntry> entries, DateTime weekStart) async {
    final buffer = StringBuffer('Menu AppFood\n');
    buffer.writeln(
      'Semaine du ${weekStart.day}/${weekStart.month}/${weekStart.year}\n',
    );
    for (var i = 0; i < 7; i++) {
      final day = weekStart.add(Duration(days: i));
      buffer.writeln(_dayLabels[i]);
      for (final slot in MealSlot.values) {
        MealPlanEntry? found;
        for (final e in entries) {
          if (e.date.year == day.year &&
              e.date.month == day.month &&
              e.date.day == day.day &&
              e.slot == slot) {
            found = e;
            break;
          }
        }
        buffer.writeln(
          '  ${slot.label}: ${found?.recipeTitle ?? '—'}'
          '${found?.servings != null ? ' (${found!.servings} port.)' : ''}',
        );
      }
      buffer.writeln();
    }
    await SharePlus.instance.share(
      ShareParams(text: buffer.toString(), subject: 'Menu de la semaine'),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final weekStart = ref.watch(weekStartProvider);
    final planAsync = ref.watch(mealPlanProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Menu semaine'),
        actions: [
          IconButton(
            tooltip: 'Semaine précédente',
            onPressed: () {
              ref.read(weekStartProvider.notifier).state =
                  weekStart.subtract(const Duration(days: 7));
            },
            icon: const Icon(Icons.chevron_left),
          ),
          IconButton(
            tooltip: 'Semaine suivante',
            onPressed: () {
              ref.read(weekStartProvider.notifier).state =
                  weekStart.add(const Duration(days: 7));
            },
            icon: const Icon(Icons.chevron_right),
          ),
          PopupMenuButton<String>(
            onSelected: (value) async {
              final entries = planAsync.valueOrNull ?? [];
              switch (value) {
                case 'shopping':
                  context.push('/shopping-list');
                case 'duplicate':
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Dupliquer la semaine ?'),
                      content: const Text(
                        'Copie le menu de la semaine précédente vers la semaine affichée (écrase le contenu actuel).',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Annuler'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('Dupliquer'),
                        ),
                      ],
                    ),
                  );
                  if (confirmed == true && context.mounted) {
                    await _duplicatePreviousWeek(context, ref, weekStart);
                  }
                case 'share':
                  await _shareMenu(entries, weekStart);
                case 'batch':
                  context.push('/batch');
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'shopping', child: Text('Liste de courses')),
              PopupMenuItem(
                value: 'duplicate',
                child: Text('Reprendre la semaine précédente'),
              ),
              PopupMenuItem(value: 'share', child: Text('Partager le menu')),
              PopupMenuItem(value: 'batch', child: Text('Batch cooking')),
            ],
          ),
        ],
      ),
      body: planAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(e.toString())),
        data: (entries) {
          MealPlanEntry? find(DateTime day, MealSlot slot) {
            for (final e in entries) {
              if (e.date.year == day.year &&
                  e.date.month == day.month &&
                  e.date.day == day.day &&
                  e.slot == slot) {
                return e;
              }
            }
            return null;
          }

          return Column(
            children: [
              if (entries.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                  child: FilledButton.tonalIcon(
                    onPressed: () => context.push('/shopping-list'),
                    icon: const Icon(Icons.shopping_cart_outlined),
                    label: Text(
                      'Générer la liste de courses (${entries.length} repas)',
                    ),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                  ),
                ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: 7,
                  itemBuilder: (context, index) {
                    final day = weekStart.add(Duration(days: index));
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${_dayLabels[index]} · ${day.day}/${day.month}',
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                            const SizedBox(height: 8),
                            _MealSlotTile(
                              slot: MealSlot.lunch,
                              entry: find(day, MealSlot.lunch),
                              onOpen: (e) => context.push('/recipe/${e.recipeId}'),
                              onRemove: (e) async {
                                await AppDatabase.instance.removeMealPlan(e.id);
                                ref.invalidate(mealPlanProvider);
                              },
                            ),
                            const SizedBox(height: 8),
                            _MealSlotTile(
                              slot: MealSlot.dinner,
                              entry: find(day, MealSlot.dinner),
                              onOpen: (e) => context.push('/recipe/${e.recipeId}'),
                              onRemove: (e) async {
                                await AppDatabase.instance.removeMealPlan(e.id);
                                ref.invalidate(mealPlanProvider);
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.go('/recipes'),
        icon: const Icon(Icons.add),
        label: const Text('Choisir une recette'),
      ),
    );
  }
}

class _MealSlotTile extends StatelessWidget {
  const _MealSlotTile({
    required this.slot,
    required this.entry,
    required this.onOpen,
    required this.onRemove,
  });

  final MealSlot slot;
  final MealPlanEntry? entry;
  final void Function(MealPlanEntry) onOpen;
  final void Function(MealPlanEntry) onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (entry == null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: theme.colorScheme.outlineVariant),
        ),
        child: Text(
          '${slot.label} — libre',
          style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.outline),
        ),
      );
    }

    return Material(
      color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.4),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => onOpen(entry!),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: entry!.recipeImage != null
                    ? CachedNetworkImage(
                        imageUrl: entry!.recipeImage!,
                        width: 56,
                        height: 56,
                        fit: BoxFit.cover,
                      )
                    : Container(
                        width: 56,
                        height: 56,
                        color: theme.colorScheme.surfaceContainerHighest,
                        child: const Icon(Icons.restaurant),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(slot.label, style: theme.textTheme.labelMedium),
                    Text(
                      entry!.recipeTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall,
                    ),
                    if (entry!.servings != null)
                      Text(
                        '${entry!.servings} portion${entry!.servings! > 1 ? 's' : ''}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.outline,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => onRemove(entry!),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
