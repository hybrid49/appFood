import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../../core/database/app_database.dart';
import '../../../core/providers/providers.dart';
import '../../../shared/models/recipe.dart';
import '../../../shared/utils/recipe_title.dart';
import '../../../shared/widgets/recipe_image.dart';

class CookingModeScreen extends ConsumerStatefulWidget {
  const CookingModeScreen({
    super.key,
    required this.recipeId,
    this.servings,
  });

  final int recipeId;
  final int? servings;

  @override
  ConsumerState<CookingModeScreen> createState() => _CookingModeScreenState();
}

class _CookingModeScreenState extends ConsumerState<CookingModeScreen> {
  int _stepIndex = 0;
  RecipeDetail? _detail;
  Object? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _load();
  }

  @override
  void dispose() {
    WakelockPlus.disable();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final detail = await ref
          .read(recipeRepositoryProvider)
          .getRecipeDetail(widget.recipeId);
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_error != null || _detail == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(_error?.toString() ?? 'Erreur')),
      );
    }

    final detail = _detail!;
    final steps = detail.steps;
    final theme = Theme.of(context);

    if (steps.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Mode cuisine')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Cette recette n\'a pas d\'étapes détaillées.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    final step = steps[_stepIndex.clamp(0, steps.length - 1)];
    final progress = (_stepIndex + 1) / steps.length;
    final hasPhoto = step.imagePath != null && step.imagePath!.isNotEmpty;

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                  Expanded(
                    child: Text(
                      RecipeTitle.display(detail.title),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleLarge?.copyWith(fontSize: 18),
                    ),
                  ),
                  Text(
                    '${_stepIndex + 1}/${steps.length}',
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(width: 12),
                ],
              ),
            ),
            LinearProgressIndicator(value: progress),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Étape ${step.number}',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    if (hasPhoto) ...[
                      const SizedBox(height: 14),
                      RecipeImage(
                        source: step.imagePath,
                        height: 240,
                        width: double.infinity,
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ],
                    const SizedBox(height: 20),
                    Text(
                      step.step,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        height: 1.4,
                        fontWeight: FontWeight.w500,
                        fontSize: hasPhoto ? 22 : 24,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _stepIndex > 0
                          ? () => setState(() => _stepIndex--)
                          : null,
                      child: const Text('Précédent'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: () async {
                        if (_stepIndex < steps.length - 1) {
                          setState(() => _stepIndex++);
                        } else {
                          await AppDatabase.instance.markCooked(
                            RecipeSummary.fromDetail(detail),
                          );
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Ajouté à l\'historique « déjà cuisiné »',
                                ),
                              ),
                            );
                            Navigator.of(context).pop();
                          }
                        }
                      },
                      child: Text(
                        _stepIndex < steps.length - 1
                            ? 'Étape suivante'
                            : 'Terminé — marquer cuisiné',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
