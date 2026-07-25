import 'ingredient_translator.dart';

/// Normalise une recherche française pour Spoonacular (anglais) et la base locale.
class SearchQueryNormalizer {
  SearchQueryNormalizer._();

  /// Termes culinaires FR → requête Spoonacular utile.
  static const Map<String, String> _searchTerms = {
    'comté': 'comte cheese',
    'comte': 'comte cheese',
    'gruyère': 'gruyere cheese',
    'gruyere': 'gruyere cheese',
    'emmental': 'emmental cheese',
    'emmentaler': 'emmental cheese',
    'chèvre': 'goat cheese',
    'chevre': 'goat cheese',
    'fromage blanc': 'fromage blanc',
    'raclette': 'raclette cheese',
    'reblochon': 'reblochon',
    'camembert': 'camembert',
    'brie': 'brie cheese',
    'roquefort': 'roquefort',
    'bleu': 'blue cheese',
    'quiche': 'quiche',
    'gratin': 'gratin',
    'ratatouille': 'ratatouille',
    'soupe à l\'oignon': 'french onion soup',
    'soupe oignon': 'french onion soup',
    'tarte flambée': 'flammekueche',
    'flammekueche': 'flammekueche',
    'croque-monsieur': 'croque monsieur',
    'croque monsieur': 'croque monsieur',
    'endives': 'endive',
    'endive': 'endive',
    'poireaux': 'leek',
    'poireau': 'leek',
    'haricots verts': 'green beans',
    'petits pois': 'peas',
    'chou-fleur': 'cauliflower',
    'chou fleur': 'cauliflower',
    'patate douce': 'sweet potato',
    'pomme de terre': 'potato',
    'pommes de terre': 'potato',
    'courgettes': 'zucchini',
    'aubergines': 'eggplant',
    'champignons': 'mushroom',
    'épinards': 'spinach',
    'epinards': 'spinach',
    'lentilles': 'lentils',
    'pois chiches': 'chickpeas',
    'pâtes': 'pasta',
    'pates': 'pasta',
    'riz': 'rice',
    'quinoa': 'quinoa',
    'tofu': 'tofu',
    'curry': 'curry',
    'dahl': 'dal',
    'dal': 'dal',
    'bouillon': 'vegetable broth',
    'cake salé': 'savory cake cheese',
    'cake sale': 'savory cake cheese',
  };

  /// Pour l'API Spoonacular : anglais.
  static String toSpoonacularQuery(String? query) {
    if (query == null) return '';
    final trimmed = query.trim().toLowerCase();
    if (trimmed.isEmpty) return '';

    // Correspondance exacte ou contenue (plus long d'abord)
    final keys = _searchTerms.keys.toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    for (final key in keys) {
      if (trimmed == key || trimmed.contains(key)) {
        return _searchTerms[key]!;
      }
    }

    // Mot à mot via le traducteur d'ingrédients
    final words = trimmed.split(RegExp(r'\s+'));
    final translated = words.map((w) {
      final en = IngredientTranslator.toEnglish(w);
      return en;
    }).join(' ');

    return translated;
  }

  /// Pour la base française locale : on garde le français.
  static String toLocalFrenchQuery(String? query) => query?.trim() ?? '';
}
