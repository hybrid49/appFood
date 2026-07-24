import 'package:flutter_test/flutter_test.dart';

import 'package:app_food/core/i18n/ingredient_translator.dart';
import 'package:app_food/shared/models/recipe.dart';

void main() {
  test('RecipeSummary from by-ingredients JSON parses missed count', () {
    final recipe = RecipeSummary.fromByIngredientsJson({
      'id': 1,
      'title': 'Pasta',
      'image': null,
      'usedIngredientCount': 2,
      'missedIngredientCount': 1,
      'usedIngredients': [
        {'name': 'tomato'},
        {'name': 'pasta'},
      ],
      'missedIngredients': [
        {'name': 'basil'},
      ],
    });

    expect(recipe.missedIngredientCount, 1);
    expect(recipe.missedIngredients, ['basil']);
    expect(recipe.usedIngredients.length, 2);
  });

  test('MealSlot storage roundtrip', () {
    expect(MealSlotX.fromStorage('dinner'), MealSlot.dinner);
    expect(MealSlot.lunch.storageValue, 'lunch');
  });

  test('IngredientTranslator EN to FR and FR to EN', () {
    expect(IngredientTranslator.toFrench('tomato'), 'Tomate');
    expect(IngredientTranslator.toFrench('olive oil'), 'Huile d\'olive');
    expect(IngredientTranslator.toEnglish('tomate'), 'tomato');
    expect(IngredientTranslator.toEnglish('courgette'), 'zucchini');
    expect(
      IngredientTranslator.phraseToFrench('2 cups chopped tomato'),
      contains('tomate'),
    );
  });
}
