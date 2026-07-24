import '../i18n/ingredient_translator.dart';

/// Rayons magasin pour regrouper la liste de courses.
enum GroceryAisle {
  produce,
  fridge,
  dairy,
  bakery,
  pantry,
  spices,
  oils,
  frozen,
  other,
}

extension GroceryAisleX on GroceryAisle {
  String get label {
    switch (this) {
      case GroceryAisle.produce:
        return 'Fruits & légumes';
      case GroceryAisle.fridge:
        return 'Frais / rayon frais';
      case GroceryAisle.dairy:
        return 'Produits laitiers & alternatives';
      case GroceryAisle.bakery:
        return 'Boulangerie / céréales';
      case GroceryAisle.pantry:
        return 'Épicerie';
      case GroceryAisle.spices:
        return 'Épices & herbes';
      case GroceryAisle.oils:
        return 'Huiles & sauces';
      case GroceryAisle.frozen:
        return 'Surgelés';
      case GroceryAisle.other:
        return 'Autres';
    }
  }

  int get sortOrder => index;
}

class IngredientAisle {
  IngredientAisle._();

  static const Map<GroceryAisle, List<String>> _keywords = {
    GroceryAisle.produce: [
      'tomate', 'oignon', 'ail', 'carotte', 'pomme de terre', 'courgette',
      'aubergine', 'poivron', 'concombre', 'laitue', 'épinard', 'chou',
      'brocoli', 'champignon', 'céleri', 'poireau', 'échalote', 'gingembre',
      'avocat', 'maïs', 'pois', 'haricot vert', 'asperge', 'betterave',
      'radis', 'citrouille', 'courge', 'fenouil', 'piment', 'roquette',
      'pomme', 'banane', 'citron', 'orange', 'fraise', 'myrtille', 'mangue',
      'ananas', 'raisin', 'persil', 'basilic', 'coriandre', 'menthe', 'thym',
      'romarin', 'ciboulette', 'tomato', 'onion', 'garlic', 'carrot', 'potato',
      'zucchini', 'eggplant', 'pepper', 'spinach', 'mushroom', 'lemon', 'apple',
    ],
    GroceryAisle.dairy: [
      'lait', 'crème', 'beurre', 'fromage', 'yaourt', 'yogourt', 'parmesan',
      'mozzarella', 'feta', 'œuf', 'oeuf', 'milk', 'cream', 'butter', 'cheese',
      'yogurt', 'egg', 'ricotta', 'cheddar',
    ],
    GroceryAisle.bakery: [
      'pain', 'farine', 'pâtes', 'riz', 'quinoa', 'couscous', 'avoine',
      'flocons', 'boulgour', 'nouille', 'spaghetti', 'penne', 'chapelure',
      'tortilla', 'pita', 'bread', 'flour', 'pasta', 'rice', 'oat', 'noodle',
    ],
    GroceryAisle.pantry: [
      'lentille', 'pois chiche', 'haricot', 'tofu', 'tempeh', 'seitan',
      'sucre', 'cassonade', 'levure', 'bicarbonate', 'amidon', 'cacao',
      'chocolat', 'conserve', 'passata', 'concentré', 'lentil', 'chickpea',
      'bean', 'sugar', 'yeast', 'cocoa', 'chocolate', 'houmous', 'hummus',
    ],
    GroceryAisle.spices: [
      'sel', 'poivre', 'cumin', 'paprika', 'curcuma', 'cannelle', 'curry',
      'cardamome', 'girofle', 'vanille', 'origan', 'sauge', 'laurier',
      'aneth', 'garam', 'cayenne', 'salt', 'pepper', 'cumin', 'cinnamon',
      'turmeric', 'oregano', 'bay', 'spice',
    ],
    GroceryAisle.oils: [
      'huile', 'vinaigre', 'sauce soja', 'tamari', 'moutarde', 'mayonnaise',
      'ketchup', 'tahini', 'sirop', 'miel', 'agave', 'oil', 'vinegar',
      'soy sauce', 'mustard', 'maple', 'honey', 'pesto',
    ],
    GroceryAisle.fridge: [
      'tofu', 'tempeh', 'seitan', 'miso', 'nori',
    ],
    GroceryAisle.frozen: [
      'surgelé', 'frozen', 'glace',
    ],
  };

  static GroceryAisle forIngredient(String name) {
    final key = name.toLowerCase().trim();
    final en = IngredientTranslator.toEnglish(key).toLowerCase();
    final fr = IngredientTranslator.toFrench(key).toLowerCase();

    for (final aisle in GroceryAisle.values) {
      if (aisle == GroceryAisle.other) continue;
      final words = _keywords[aisle] ?? const [];
      for (final w in words) {
        if (key.contains(w) || en.contains(w) || fr.contains(w)) {
          return aisle;
        }
      }
    }
    return GroceryAisle.other;
  }
}
