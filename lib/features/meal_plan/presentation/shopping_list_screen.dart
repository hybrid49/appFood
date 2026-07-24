import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/i18n/ingredient_aisle.dart';
import '../../../core/i18n/ingredient_translator.dart';
import '../../../core/providers/providers.dart';
import '../../../core/utils/serving_scaler.dart';
import '../../../shared/models/recipe.dart';

class ShoppingListItem {
  const ShoppingListItem({
    required this.name,
    required this.recipeCount,
    required this.aisle,
    this.totalAmount,
    this.unit,
    this.examples = const [],
  });

  final String name;
  final int recipeCount;
  final GroceryAisle aisle;
  final double? totalAmount;
  final String? unit;
  final List<String> examples;

  String get displayTitle {
    if (totalAmount == null) return name;
    final amount = ServingScaler.formatAmount(totalAmount!);
    final u = unit == null || unit!.isEmpty
        ? ''
        : '${ServingScaler.unitToFrench(unit)} ';
    return '$amount $u$name'.trim();
  }
}

final excludeFridgeFromShoppingProvider = StateProvider<bool>((ref) => true);

final checkedShoppingItemsProvider =
    FutureProvider.autoDispose<Set<String>>((ref) async {
  return ref.watch(databaseProvider).getCheckedShoppingItems();
});

final shoppingListProvider =
    FutureProvider.autoDispose<List<ShoppingListItem>>((ref) async {
  final weekStart = ref.watch(weekStartProvider);
  final end = weekStart.add(const Duration(days: 6));
  final excludeFridge = ref.watch(excludeFridgeFromShoppingProvider);
  final db = ref.watch(databaseProvider);
  final repo = ref.watch(recipeRepositoryProvider);

  final entries = await db.getMealPlanBetween(weekStart, end);
  if (entries.isEmpty) return [];

  final fridgeNames = <String>{};
  final fridgeEnglish = <String>{};
  if (excludeFridge) {
    final fridge = await db.getFridgeItems();
    fridgeNames.addAll(fridge.map((e) => e.name.toLowerCase()));
    fridgeEnglish.addAll(
      fridge.map((e) => IngredientTranslator.toEnglish(e.name).toLowerCase()),
    );
  }

  final counts = <String, int>{};
  final examples = <String, List<String>>{};
  final amountTotals = <String, double?>{};
  final amountUnits = <String, String?>{};

  for (final entry in entries) {
    RecipeDetail detail;
    try {
      detail = await repo.getRecipeDetail(entry.recipeId);
    } catch (_) {
      continue;
    }

    final scale = ServingScaler.factor(
      baseServings: detail.servings,
      selectedServings: entry.servings ?? detail.servings ?? 1,
    );

    final seenInRecipe = <String>{};
    for (final ing in detail.ingredients) {
      final enKey = ing.name.trim().toLowerCase();
      if (enKey.isEmpty) continue;

      final frName = IngredientTranslator.toFrench(ing.name);
      final frKey = frName.toLowerCase();

      if (excludeFridge) {
        if (fridgeNames.contains(frKey) || fridgeEnglish.contains(enKey)) {
          continue;
        }
        final inFridge =
            fridgeNames.any((f) => frKey.contains(f) || f.contains(frKey)) ||
                fridgeEnglish.any((f) => enKey.contains(f) || f.contains(enKey));
        if (inFridge) continue;
      }

      if (seenInRecipe.add(frKey)) {
        counts[frKey] = (counts[frKey] ?? 0) + 1;
      }

      if (ing.amount != null) {
        final scaled = ing.amount! * scale;
        final unitKey = (ing.unit ?? '').trim().toLowerCase();
        if (!amountTotals.containsKey(frKey)) {
          amountTotals[frKey] = scaled;
          amountUnits[frKey] = unitKey;
        } else if (amountTotals[frKey] != null && amountUnits[frKey] == unitKey) {
          amountTotals[frKey] = amountTotals[frKey]! + scaled;
        } else {
          amountTotals[frKey] = null;
          amountUnits[frKey] = null;
        }
      } else {
        amountTotals[frKey] = null;
        amountUnits[frKey] = null;
      }

      final phrase = ServingScaler.formatIngredient(ing, scale: scale);
      examples.putIfAbsent(frKey, () => []);
      if (examples[frKey]!.length < 2 && !examples[frKey]!.contains(phrase)) {
        examples[frKey]!.add(phrase);
      }
    }
  }

  final items = counts.entries
      .map(
        (e) => ShoppingListItem(
          name: IngredientTranslator.toFrench(e.key),
          recipeCount: e.value,
          aisle: IngredientAisle.forIngredient(e.key),
          totalAmount: amountTotals[e.key],
          unit: amountUnits[e.key],
          examples: examples[e.key] ?? const [],
        ),
      )
      .toList()
    ..sort((a, b) {
      final aisleCmp = a.aisle.sortOrder.compareTo(b.aisle.sortOrder);
      if (aisleCmp != 0) return aisleCmp;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });

  return items;
});

class ShoppingListScreen extends ConsumerWidget {
  const ShoppingListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncList = ref.watch(shoppingListProvider);
    final excludeFridge = ref.watch(excludeFridgeFromShoppingProvider);
    final checkedAsync = ref.watch(checkedShoppingItemsProvider);
    final planAsync = ref.watch(mealPlanProvider);
    final mealCount = planAsync.valueOrNull?.length ?? 0;
    final checked = checkedAsync.valueOrNull ?? {};

    return Scaffold(
      appBar: AppBar(
        title: const Text('Liste de courses'),
        actions: [
          if (asyncList.valueOrNull?.isNotEmpty == true) ...[
            IconButton(
              tooltip: 'Partager',
              onPressed: () => _shareList(asyncList.value!, checked),
              icon: const Icon(Icons.share_outlined),
            ),
            IconButton(
              tooltip: 'Copier',
              onPressed: () => _copyList(context, asyncList.value!, checked),
              icon: const Icon(Icons.copy_outlined),
            ),
          ],
          IconButton(
            tooltip: 'Régénérer',
            onPressed: () {
              ref.invalidate(shoppingListProvider);
              ref.invalidate(checkedShoppingItemsProvider);
            },
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  mealCount == 0
                      ? 'Aucune recette dans le menu de cette semaine.'
                      : 'Basée sur $mealCount repas · regroupée par rayon.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Retirer ce que j\'ai au frigo'),
                  value: excludeFridge,
                  onChanged: (v) {
                    ref.read(excludeFridgeFromShoppingProvider.notifier).state = v;
                  },
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: asyncList.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text(e.toString())),
              data: (items) {
                if (mealCount == 0) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Ajoutez des recettes au menu semaine, puis revenez ici.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }
                if (items.isEmpty) {
                  return const Center(
                    child: Text('Rien à acheter pour cette semaine.'),
                  );
                }

                final remaining = items
                    .where((i) => !checked.contains(i.name.toLowerCase()))
                    .length;

                final byAisle = <GroceryAisle, List<ShoppingListItem>>{};
                for (final item in items) {
                  byAisle.putIfAbsent(item.aisle, () => []).add(item);
                }

                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      child: Row(
                        children: [
                          Text(
                            '$remaining / ${items.length} restants',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: () async {
                              await ref.read(databaseProvider).setAllShoppingChecked(
                                    items.map((e) => e.name),
                                  );
                              ref.invalidate(checkedShoppingItemsProvider);
                            },
                            child: const Text('Tout cocher'),
                          ),
                          TextButton(
                            onPressed: () async {
                              await ref
                                  .read(databaseProvider)
                                  .clearCheckedShoppingItems();
                              ref.invalidate(checkedShoppingItemsProvider);
                            },
                            child: const Text('Reset'),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(8, 0, 8, 24),
                        children: [
                          for (final aisle in GroceryAisle.values)
                            if (byAisle[aisle]?.isNotEmpty == true) ...[
                              Padding(
                                padding: const EdgeInsets.fromLTRB(8, 16, 8, 4),
                                child: Text(
                                  aisle.label,
                                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                        fontWeight: FontWeight.bold,
                                        color: Theme.of(context).colorScheme.primary,
                                      ),
                                ),
                              ),
                              ...byAisle[aisle]!.map((item) {
                                final isChecked =
                                    checked.contains(item.name.toLowerCase());
                                return CheckboxListTile(
                                  value: isChecked,
                                  onChanged: (_) async {
                                    await ref
                                        .read(databaseProvider)
                                        .setShoppingItemChecked(
                                          item.name,
                                          !isChecked,
                                        );
                                    ref.invalidate(checkedShoppingItemsProvider);
                                  },
                                  controlAffinity: ListTileControlAffinity.leading,
                                  title: Text(
                                    item.displayTitle,
                                    style: TextStyle(
                                      decoration: isChecked
                                          ? TextDecoration.lineThrough
                                          : null,
                                      color: isChecked
                                          ? Theme.of(context).colorScheme.outline
                                          : null,
                                    ),
                                  ),
                                  subtitle: item.recipeCount > 1
                                      ? Text('Pour ${item.recipeCount} repas')
                                      : null,
                                );
                              }),
                            ],
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  String _formatText(List<ShoppingListItem> items, Set<String> checked) {
    final buffer = StringBuffer('Liste de courses AppFood\n');
    GroceryAisle? last;
    for (final item in items) {
      if (item.aisle != last) {
        last = item.aisle;
        buffer.writeln('\n${item.aisle.label}');
      }
      final mark = checked.contains(item.name.toLowerCase()) ? '☑' : '☐';
      buffer.writeln('$mark ${item.displayTitle}');
    }
    return buffer.toString();
  }

  Future<void> _copyList(
    BuildContext context,
    List<ShoppingListItem> items,
    Set<String> checked,
  ) async {
    await Clipboard.setData(ClipboardData(text: _formatText(items, checked)));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Liste copiée')),
      );
    }
  }

  Future<void> _shareList(
    List<ShoppingListItem> items,
    Set<String> checked,
  ) async {
    await SharePlus.instance.share(
      ShareParams(text: _formatText(items, checked), subject: 'Liste de courses'),
    );
  }
}
