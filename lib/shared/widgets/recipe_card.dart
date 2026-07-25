import 'package:flutter/material.dart';

import '../models/recipe.dart';
import '../utils/recipe_title.dart';
import 'recipe_image.dart';

/// Carte horizontale : photo à gauche, titre toujours sur fond uni (lisible).
class RecipeCard extends StatelessWidget {
  const RecipeCard({
    super.key,
    required this.recipe,
    required this.onTap,
    this.trailing,
    this.subtitle,
  });

  final RecipeSummary recipe;
  final VoidCallback onTap;
  final Widget? trailing;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = RecipeTitle.display(recipe.title);

    return Material(
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 108,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    RecipeImage(
                      source: recipe.image,
                      placeholder: _Placeholder(title: title),
                    ),
                    if (recipe.vegan || recipe.vegetarian)
                      Positioned(
                        left: 6,
                        bottom: 6,
                        child: _DietMark(
                          label: recipe.vegan ? 'Végan' : 'Végé',
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontSize: 17,
                          height: 1.22,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 10,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (recipe.readyInMinutes != null)
                            _Meta(
                              icon: Icons.schedule,
                              label: '${recipe.readyInMinutes} min',
                            ),
                          if (recipe.missedIngredientCount != null)
                            _Meta(
                              icon: recipe.missedIngredientCount == 0
                                  ? Icons.check_circle_outline
                                  : Icons.kitchen_outlined,
                              label: recipe.missedIngredientCount == 0
                                  ? 'Complet'
                                  : 'Manque ${recipe.missedIngredientCount}',
                              emphasize: recipe.missedIngredientCount == 0,
                            ),
                        ],
                      ),
                      if (subtitle != null && subtitle!.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          subtitle!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (trailing != null)
                Align(alignment: Alignment.topCenter, child: trailing!)
              else
                const SizedBox(width: 4),
            ],
          ),
        ),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({
    required this.icon,
    required this.label,
    this.emphasize = false,
  });

  final IconData icon;
  final String label;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = emphasize
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(color: color),
        ),
      ],
    );
  }
}

class _DietMark extends StatelessWidget {
  const _DietMark({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xF2FAFAF7),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFFD9D6CE)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: const Color(0xFF1A1D18),
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final letter = title.isNotEmpty ? title[0].toUpperCase() : '?';
    return ColoredBox(
      color: theme.colorScheme.primaryContainer,
      child: Center(
        child: Text(
          letter,
          style: theme.textTheme.headlineMedium?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
      ),
    );
  }
}
