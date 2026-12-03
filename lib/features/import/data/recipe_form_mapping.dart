import '../../../shared/models/recipe.dart';

/// Conserve les quantités et la provenance tant que l'utilisateur n'a pas
/// modifié le texte affiché.
class RecipeFormMapping {
  RecipeFormMapping._();

  static bool ingredientPartsMatch({
    required RecipeIngredient ingredient,
    required String name,
    required String quantityText,
    required String unit,
  }) {
    final amountText = ingredient.amount == null
        ? ''
        : formatAmount(ingredient.amount!);
    return name.trim() == ingredient.name &&
        quantityText.trim() == amountText &&
        unit.trim() == (ingredient.unit ?? '');
  }

  static bool stepFieldsMatch({
    required RecipeStep step,
    required String text,
    required String durationText,
    required String temperature,
  }) {
    final duration = int.tryParse(durationText.trim());
    final temp = temperature.trim();
    return text.trim() == step.step.trim() &&
        duration == step.durationMinutes &&
        (temp.isEmpty ? null : temp) == step.temperature;
  }

  static String formatAmount(double value) {
    if (value == value.roundToDouble()) return value.round().toString();
    return value.toString();
  }

  static String ingredientText(RecipeIngredient ingredient) {
    if (ingredient.amount != null) {
      final amount = formatAmount(ingredient.amount!);
      final unit = ingredient.unit?.trim() ?? '';
      final name = ingredient.name.trim();
      return [
        amount,
        if (unit.isNotEmpty) unit,
        name,
      ].join(' ');
    }
    if (ingredient.original.trim().isNotEmpty) return ingredient.original.trim();
    return ingredient.name.trim();
  }

  static RecipeIngredient ingredientFromEdit({
    required String text,
    RecipeIngredient? previous,
  }) {
    final trimmed = text.trim();
    if (previous != null && trimmed == ingredientText(previous)) {
      return previous;
    }
    return RecipeIngredient(name: trimmed, original: trimmed);
  }

  static RecipeIngredient ingredientFromParts({
    required String name,
    required String quantityText,
    required String unit,
    RecipeIngredient? previous,
  }) {
    final cleanName = name.trim();
    final cleanUnit = unit.trim();
    final quantity = double.tryParse(quantityText.trim().replaceAll(',', '.'));
    final next = RecipeIngredient(
      name: cleanName,
      original: ingredientText(
        RecipeIngredient(
          name: cleanName,
          original: cleanName,
          amount: quantity,
          unit: cleanUnit.isEmpty ? null : cleanUnit,
        ),
      ),
      amount: quantity,
      unit: cleanUnit.isEmpty ? null : cleanUnit,
    );
    if (previous != null &&
        previous.name == next.name &&
        previous.amount == next.amount &&
        (previous.unit ?? '') == (next.unit ?? '')) {
      return RecipeIngredient(
        name: next.name,
        original: next.original,
        amount: next.amount,
        unit: next.unit,
        image: previous.image,
        confidence: previous.confidence,
        provenance: previous.provenance,
        timestampSeconds: previous.timestampSeconds,
      );
    }
    return next;
  }

  static String stepText(RecipeStep step) => step.step.trim();

  static RecipeStep stepFromEdit({
    required int number,
    required String text,
    String? imagePath,
    String? durationText,
    String? temperature,
    RecipeStep? previous,
  }) {
    final trimmed = text.trim();
    final duration = int.tryParse((durationText ?? '').trim());
    final temp = temperature?.trim();
    final cleanTemp = (temp == null || temp.isEmpty) ? null : temp;
    if (previous != null &&
        trimmed == stepText(previous) &&
        duration == previous.durationMinutes &&
        cleanTemp == previous.temperature &&
        imagePath == previous.imagePath) {
      return RecipeStep(
        number: number,
        step: previous.step,
        imagePath: previous.imagePath,
        durationMinutes: previous.durationMinutes,
        temperature: previous.temperature,
        confidence: previous.confidence,
        provenance: previous.provenance,
        timestampSeconds: previous.timestampSeconds,
      );
    }
    return RecipeStep(
      number: number,
      step: trimmed.isEmpty ? 'Étape $number' : trimmed,
      imagePath: imagePath,
      durationMinutes: duration,
      temperature: cleanTemp,
    );
  }
}
