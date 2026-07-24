import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/app_database.dart';
import '../../../core/providers/providers.dart';

final cookedHistoryProvider =
    FutureProvider.autoDispose<List<CookedRecipe>>((ref) async {
  return ref.watch(databaseProvider).getCookedHistory();
});

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncHistory = ref.watch(cookedHistoryProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Déjà cuisiné'),
        actions: [
          IconButton(
            tooltip: 'Rafraîchir',
            onPressed: () => ref.invalidate(cookedHistoryProvider),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: asyncHistory.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(e.toString())),
        data: (items) {
          if (items.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Aucun plat marqué comme cuisiné.\n'
                  'Terminez une recette en mode cuisine, ou utilisez « Marquer cuisiné ».',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: items.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final item = items[index];
              final date =
                  '${item.cookedAt.day.toString().padLeft(2, '0')}/${item.cookedAt.month.toString().padLeft(2, '0')}/${item.cookedAt.year}';
              return ListTile(
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: item.image != null
                      ? CachedNetworkImage(
                          imageUrl: item.image!,
                          width: 56,
                          height: 56,
                          fit: BoxFit.cover,
                        )
                      : Container(
                          width: 56,
                          height: 56,
                          color: Theme.of(context).colorScheme.surfaceContainerHighest,
                          child: const Icon(Icons.restaurant),
                        ),
                ),
                title: Text(item.title),
                subtitle: Text('Cuisiné le $date'),
                trailing: IconButton(
                  tooltip: 'Rejouer / ouvrir',
                  icon: const Icon(Icons.replay),
                  onPressed: () => context.push('/recipe/${item.recipeId}'),
                ),
                onTap: () => context.push('/recipe/${item.recipeId}'),
              );
            },
          );
        },
      ),
    );
  }
}
