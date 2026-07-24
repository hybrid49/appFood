import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../models/recipe.dart';

class RecipeCard extends StatelessWidget {
  const RecipeCard({
    super.key,
    required this.recipe,
    required this.onTap,
    this.trailing,
  });

  final RecipeSummary recipe;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: 3,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (recipe.image != null)
                    CachedNetworkImage(
                      imageUrl: recipe.image!,
                      fit: BoxFit.cover,
                      placeholder: (_, __) => Container(color: theme.colorScheme.surfaceContainerHighest),
                      errorWidget: (_, __, ___) => _placeholder(theme),
                    )
                  else
                    _placeholder(theme),
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Wrap(
                      spacing: 4,
                      children: [
                        if (recipe.vegan)
                          const _DietBadge(label: 'Végan', color: Colors.green)
                        else if (recipe.vegetarian)
                          const _DietBadge(label: 'Végé', color: Colors.teal),
                      ],
                    ),
                  ),
                  if (trailing != null)
                    Positioned(top: 4, right: 4, child: trailing!),
                ],
              ),
            ),
            Expanded(
              flex: 2,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      recipe.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const Spacer(),
                    Row(
                      children: [
                        if (recipe.readyInMinutes != null) ...[
                          Icon(Icons.schedule, size: 14, color: theme.colorScheme.outline),
                          const SizedBox(width: 4),
                          Text(
                            '${recipe.readyInMinutes} min',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                        if (recipe.missedIngredientCount != null) ...[
                          const Spacer(),
                          Icon(
                            Icons.kitchen_outlined,
                            size: 14,
                            color: recipe.missedIngredientCount == 0
                                ? theme.colorScheme.primary
                                : theme.colorScheme.tertiary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            recipe.missedIngredientCount == 0
                                ? 'Complet'
                                : '-${recipe.missedIngredientCount}',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _placeholder(ThemeData theme) {
    return ColoredBox(
      color: theme.colorScheme.surfaceContainerHighest,
      child: Icon(Icons.restaurant, size: 48, color: theme.colorScheme.outline),
    );
  }
}

class _DietBadge extends StatelessWidget {
  const _DietBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
      ),
    );
  }
}
