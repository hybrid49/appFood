import 'ingredient_translator.dart';

class IngredientSubstitution {
  const IngredientSubstitution({
    required this.from,
    required this.alternatives,
    this.note,
  });

  final String from;
  final List<String> alternatives;
  final String? note;
}

class IngredientSubstitutions {
  IngredientSubstitutions._();

  static const List<IngredientSubstitution> catalog = [
    IngredientSubstitution(
      from: 'cream',
      alternatives: ['lait de coco', 'yaourt de soja', 'crème de soja'],
      note: 'Pour les sauces et desserts',
    ),
    IngredientSubstitution(
      from: 'milk',
      alternatives: ['lait d\'amande', 'lait d\'avoine', 'lait de soja'],
    ),
    IngredientSubstitution(
      from: 'butter',
      alternatives: ['huile d\'olive', 'beurre végétal', 'huile de coco'],
    ),
    IngredientSubstitution(
      from: 'egg',
      alternatives: ['graines de lin + eau', 'banane écrasée', 'aquafaba'],
      note: '1 c. à s. de lin + 3 c. à s. d\'eau ≈ 1 œuf',
    ),
    IngredientSubstitution(
      from: 'cheese',
      alternatives: ['levure nutritionnelle', 'fromage végétal', 'tofu fumé'],
    ),
    IngredientSubstitution(
      from: 'parmesan',
      alternatives: ['levure nutritionnelle', 'chapelure + ail'],
    ),
    IngredientSubstitution(
      from: 'honey',
      alternatives: ['sirop d\'érable', 'agave', 'sirop de riz'],
    ),
    IngredientSubstitution(
      from: 'yogurt',
      alternatives: ['yaourt de soja', 'yaourt d\'amande', 'yaourt de coco'],
    ),
    IngredientSubstitution(
      from: 'sour cream',
      alternatives: ['yaourt de soja', 'crème de cajou'],
    ),
    IngredientSubstitution(
      from: 'mayonnaise',
      alternatives: ['mayo végane', 'yaourt + moutarde'],
    ),
    IngredientSubstitution(
      from: 'chicken broth',
      alternatives: ['bouillon de légumes'],
    ),
    IngredientSubstitution(
      from: 'beef broth',
      alternatives: ['bouillon de légumes'],
    ),
    IngredientSubstitution(
      from: 'mushroom',
      alternatives: ['aubergine', 'courgette', 'pois chiches'],
      note: 'Texture / volume',
    ),
    IngredientSubstitution(
      from: 'peanut butter',
      alternatives: ['beurre d\'amande', 'tahini', 'beurre de cajou'],
    ),
    IngredientSubstitution(
      from: 'wheat flour',
      alternatives: ['farine de riz', 'farine de sarrasin', 'amidon de maïs'],
    ),
    IngredientSubstitution(
      from: 'flour',
      alternatives: ['farine de riz', 'farine complète', 'farine de pois chiche'],
    ),
    IngredientSubstitution(
      from: 'soy sauce',
      alternatives: ['tamari', 'sauce coco aminos'],
    ),
    IngredientSubstitution(
      from: 'pasta',
      alternatives: ['riz', 'quinoa', 'nouilles de riz'],
    ),
  ];

  static List<IngredientSubstitution> forIngredient(String name) {
    final en = IngredientTranslator.toEnglish(name).toLowerCase();
    final fr = IngredientTranslator.toFrench(name).toLowerCase();
    final raw = name.toLowerCase();

    return catalog.where((s) {
      final key = s.from.toLowerCase();
      return en.contains(key) ||
          fr.contains(key) ||
          raw.contains(key) ||
          IngredientTranslator.toFrench(key).toLowerCase().contains(fr) ||
          en == key;
    }).toList();
  }

  static List<String> alternativesFor(String name) {
    final matches = forIngredient(name);
    final result = <String>{};
    for (final m in matches) {
      result.addAll(m.alternatives);
    }
    return result.toList();
  }
}
