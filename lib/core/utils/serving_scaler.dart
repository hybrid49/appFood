import '../i18n/ingredient_translator.dart';
import '../../shared/models/recipe.dart';

/// Mise à l'échelle des quantités selon le nombre de portions choisi.
class ServingScaler {
  ServingScaler._();

  static double factor({required int? baseServings, required int selectedServings}) {
    final base = (baseServings == null || baseServings <= 0) ? 1 : baseServings;
    final selected = selectedServings <= 0 ? base : selectedServings;
    return selected / base;
  }

  static String formatAmount(double value) {
    if (value == 0) return '0';
    // Fractions courantes pour la cuisine
    final whole = value.floor();
    final frac = value - whole;
    String? fractionLabel;
    if ((frac - 0.25).abs() < 0.03) {
      fractionLabel = '¼';
    } else if ((frac - 0.33).abs() < 0.03 || (frac - 1 / 3).abs() < 0.02) {
      fractionLabel = '⅓';
    } else if ((frac - 0.5).abs() < 0.03) {
      fractionLabel = '½';
    } else if ((frac - 0.66).abs() < 0.03 || (frac - 2 / 3).abs() < 0.02) {
      fractionLabel = '⅔';
    } else if ((frac - 0.75).abs() < 0.03) {
      fractionLabel = '¾';
    }

    if (fractionLabel != null) {
      if (whole == 0) return fractionLabel;
      return '$whole$fractionLabel';
    }

    if (value == value.roundToDouble()) return value.round().toString();
    if ((value * 10).roundToDouble() == value * 10) {
      return value.toStringAsFixed(1);
    }
    return value.toStringAsFixed(2);
  }

  static String unitToFrench(String? unit) {
    if (unit == null || unit.trim().isEmpty) return '';
    final u = unit.trim().toLowerCase();
    const map = {
      'cup': 'tasse',
      'cups': 'tasses',
      'tablespoon': 'c. à s.',
      'tablespoons': 'c. à s.',
      'tbsp': 'c. à s.',
      'teaspoon': 'c. à c.',
      'teaspoons': 'c. à c.',
      'tsp': 'c. à c.',
      'clove': 'gousse',
      'cloves': 'gousses',
      'slice': 'tranche',
      'slices': 'tranches',
      'pinch': 'pincée',
      'pinches': 'pincées',
      'leaf': 'feuille',
      'leaves': 'feuilles',
      'piece': 'pièce',
      'pieces': 'pièces',
      'can': 'boîte',
      'cans': 'boîtes',
      'package': 'paquet',
      'packages': 'paquets',
      'serving': 'portion',
      'servings': 'portions',
      'ounce': 'oz',
      'ounces': 'oz',
      'pound': 'lb',
      'pounds': 'lb',
      'g': 'g',
      'kg': 'kg',
      'ml': 'ml',
      'l': 'l',
    };
    return map[u] ?? unit;
  }

  /// Ligne d'ingrédient affichée avec quantité adaptée aux portions.
  static String formatIngredient(
    RecipeIngredient ingredient, {
    required double scale,
  }) {
    final nameFr = IngredientTranslator.toFrench(ingredient.name);
    if (ingredient.amount == null) {
      return IngredientTranslator.phraseToFrench(
        ingredient.original.isNotEmpty ? ingredient.original : ingredient.name,
      );
    }

    final amount = formatAmount(ingredient.amount! * scale);
    final unit = unitToFrench(ingredient.unit);
    if (unit.isEmpty) return '$amount $nameFr';
    return '$amount $unit $nameFr';
  }
}
