import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/app_database.dart';
import '../../../core/i18n/ingredient_translator.dart';
import '../../../core/prefs/user_preferences.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _exclusionController = TextEditingController();

  static const _intoleranceOptions = [
    ('gluten', 'Sans gluten'),
    ('dairy', 'Sans lactose / lait'),
    ('egg', 'Sans œuf'),
    ('peanut', 'Sans arachide'),
    ('tree nut', 'Sans fruits à coque'),
    ('soy', 'Sans soja'),
    ('sesame', 'Sans sésame'),
  ];

  @override
  void dispose() {
    _exclusionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(userPreferencesProvider);
    final exclusions = ref.watch(exclusionsProvider);
    final intolerances = ref.watch(intolerancesProvider);
    final profile = ref.watch(servingProfileProvider);
    final hideRecent = ref.watch(hideRecentlyCookedProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Réglages')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Profil de portions', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          SegmentedButton<ServingProfile>(
            segments: ServingProfile.values
                .map(
                  (p) => ButtonSegment(
                    value: p,
                    label: Text('${p.label}\n(${p.servings})'),
                  ),
                )
                .toList(),
            selected: {profile},
            onSelectionChanged: (s) async {
              final p = s.first;
              ref.read(servingProfileProvider.notifier).state = p;
              await prefs.setServingProfile(p);
            },
          ),
          const SizedBox(height: 8),
          Text(
            'Utilisé par défaut à l\'ajout au menu et sur le détail.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const Divider(height: 32),
          Text('Allergies & régimes', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _intoleranceOptions.map((opt) {
              final selected = intolerances.contains(opt.$1);
              return FilterChip(
                label: Text(opt.$2),
                selected: selected,
                onSelected: (_) async {
                  await prefs.toggleIntolerance(opt.$1);
                  ref.read(intolerancesProvider.notifier).state =
                      prefs.intolerances;
                },
              );
            }).toList(),
          ),
          const Divider(height: 32),
          Text('Ingrédients exclus', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            'Ex. champignons, coriandre… exclus des recherches.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _exclusionController,
                  decoration: const InputDecoration(
                    hintText: 'Ajouter un ingrédient…',
                    isDense: true,
                  ),
                  onSubmitted: _addExclusion,
                ),
              ),
              IconButton(
                onPressed: () => _addExclusion(_exclusionController.text),
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: exclusions
                .map(
                  (e) => InputChip(
                    label: Text(IngredientTranslator.toFrench(e)),
                    onDeleted: () async {
                      await prefs.removeExclusion(e);
                      ref.read(exclusionsProvider.notifier).state =
                          prefs.excludedIngredients;
                    },
                  ),
                )
                .toList(),
          ),
          const Divider(height: 32),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Masquer les recettes déjà cuisinées'),
            subtitle: Text('Sur les ${prefs.recentCookedDays} derniers jours'),
            value: hideRecent,
            onChanged: (v) async {
              ref.read(hideRecentlyCookedProvider.notifier).state = v;
              await prefs.setHideRecentlyCooked(v);
            },
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.history),
            title: const Text('Historique des plats cuisinés'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/history'),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.delete_outline),
            title: const Text('Effacer l\'historique cuisiné'),
            onTap: () async {
              await AppDatabase.instance.clearCookedHistory();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Historique effacé')),
                );
              }
            },
          ),
          const Divider(height: 32),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.layers_outlined),
            title: const Text('Batch cooking'),
            subtitle: const Text('Trouver des recettes qui partagent des bases'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/batch'),
          ),
        ],
      ),
    );
  }

  Future<void> _addExclusion(String value) async {
    final prefs = ref.read(userPreferencesProvider);
    await prefs.addExclusion(value);
    _exclusionController.clear();
    ref.read(exclusionsProvider.notifier).state = prefs.excludedIngredients;
  }
}
