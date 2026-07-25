/// Traduction locale des noms d'ingrédients Spoonacular (EN) vers le français,
/// et inverse pour les appels API (frigo / autocomplete).
class IngredientTranslator {
  IngredientTranslator._();

  static final Map<String, String> _enToFr = {
    // Légumes
    'tomato': 'tomate',
    'tomatoes': 'tomates',
    'cherry tomato': 'tomate cerise',
    'cherry tomatoes': 'tomates cerises',
    'onion': 'oignon',
    'onions': 'oignons',
    'red onion': 'oignon rouge',
    'garlic': 'ail',
    'garlic clove': 'gousse d\'ail',
    'garlic cloves': 'gousses d\'ail',
    'carrot': 'carotte',
    'carrots': 'carottes',
    'potato': 'pomme de terre',
    'potatoes': 'pommes de terre',
    'sweet potato': 'patate douce',
    'sweet potatoes': 'patates douces',
    'zucchini': 'courgette',
    'eggplant': 'aubergine',
    'bell pepper': 'poivron',
    'red bell pepper': 'poivron rouge',
    'green bell pepper': 'poivron vert',
    'yellow bell pepper': 'poivron jaune',
    'pepper': 'poivre',
    'black pepper': 'poivre noir',
    'cucumber': 'concombre',
    'lettuce': 'laitue',
    'spinach': 'épinards',
    'kale': 'chou kale',
    'cabbage': 'chou',
    'broccoli': 'brocoli',
    'cauliflower': 'chou-fleur',
    'mushroom': 'champignon',
    'mushrooms': 'champignons',
    'celery': 'céleri',
    'leek': 'poireau',
    'leeks': 'poireaux',
    'shallot': 'échalote',
    'shallots': 'échalotes',
    'ginger': 'gingembre',
    'avocado': 'avocat',
    'corn': 'maïs',
    'peas': 'petits pois',
    'green beans': 'haricots verts',
    'green bean': 'haricot vert',
    'asparagus': 'asperge',
    'beet': 'betterave',
    'beetroot': 'betterave',
    'radish': 'radis',
    'pumpkin': 'citrouille',
    'squash': 'courge',
    'butternut squash': 'courge butternut',
    'artichoke': 'artichaut',
    'fennel': 'fenouil',
    'chili': 'piment',
    'chili pepper': 'piment',
    'jalapeno': 'jalapeño',
    'arugula': 'roquette',
    'rocket': 'roquette',
    'swiss chard': 'blette',
    'turnip': 'navet',
    'parsnip': 'panais',

    // Fruits
    'apple': 'pomme',
    'apples': 'pommes',
    'banana': 'banane',
    'bananas': 'bananes',
    'lemon': 'citron',
    'lemons': 'citrons',
    'lime': 'citron vert',
    'orange': 'orange',
    'oranges': 'oranges',
    'strawberry': 'fraise',
    'strawberries': 'fraises',
    'blueberry': 'myrtille',
    'blueberries': 'myrtilles',
    'raspberry': 'framboise',
    'raspberries': 'framboises',
    'grape': 'raisin',
    'grapes': 'raisins',
    'mango': 'mangue',
    'pineapple': 'ananas',
    'peach': 'pêche',
    'pear': 'poire',
    'cherry': 'cerise',
    'cherries': 'cerises',
    'coconut': 'noix de coco',
    'watermelon': 'pastèque',
    'melon': 'melon',
    'fig': 'figue',
    'date': 'datte',
    'dates': 'dattes',
    'raisin': 'raisin sec',
    'raisins': 'raisins secs',

    // Légumineuses & protéines végétales
    'lentils': 'lentilles',
    'lentil': 'lentille',
    'red lentils': 'lentilles corail',
    'chickpeas': 'pois chiches',
    'chickpea': 'pois chiche',
    'beans': 'haricots',
    'black beans': 'haricots noirs',
    'kidney beans': 'haricots rouges',
    'white beans': 'haricots blancs',
    'cannellini beans': 'haricots cannellini',
    'tofu': 'tofu',
    'tempeh': 'tempeh',
    'seitan': 'seitan',
    'edamame': 'edamame',
    'soybeans': 'soja',
    'hummus': 'houmous',

    // Céréales & féculents
    'rice': 'riz',
    'brown rice': 'riz complet',
    'white rice': 'riz blanc',
    'basmati rice': 'riz basmati',
    'pasta': 'pâtes',
    'spaghetti': 'spaghetti',
    'penne': 'penne',
    'noodles': 'nouilles',
    'quinoa': 'quinoa',
    'couscous': 'couscous',
    'bulgur': 'boulgour',
    'oats': 'avoine',
    'oatmeal': 'flocons d\'avoine',
    'flour': 'farine',
    'all purpose flour': 'farine',
    'all-purpose flour': 'farine',
    'wheat flour': 'farine de blé',
    'whole wheat flour': 'farine complète',
    'bread': 'pain',
    'breadcrumbs': 'chapelure',
    'tortilla': 'tortilla',
    'pita': 'pain pita',
    'cornmeal': 'farine de maïs',
    'polenta': 'polenta',
    'barley': 'orge',
    'buckwheat': 'sarrasin',
    'millet': 'millet',

    // Produits laitiers & alternatives
    'milk': 'lait',
    'almond milk': 'lait d\'amande',
    'oat milk': 'lait d\'avoine',
    'soy milk': 'lait de soja',
    'coconut milk': 'lait de coco',
    'cream': 'crème',
    'heavy cream': 'crème entière',
    'sour cream': 'crème aigre',
    'butter': 'beurre',
    'vegan butter': 'beurre végétal',
    'cheese': 'fromage',
    'parmesan': 'parmesan',
    'mozzarella': 'mozzarella',
    'feta': 'feta',
    'cheddar': 'cheddar',
    'ricotta': 'ricotta',
    'comte': 'comté',
    'comte cheese': 'comté',
    'gruyere': 'gruyère',
    'gruyere cheese': 'gruyère',
    'emmental': 'emmental',
    'emmental cheese': 'emmental',
    'goat cheese': 'chèvre',
    'camembert': 'camembert',
    'brie': 'brie',
    'roquefort': 'roquefort',
    'blue cheese': 'bleu',
    'raclette': 'raclette',
    'reblochon': 'reblochon',
    'fromage blanc': 'fromage blanc',
    'yogurt': 'yaourt',
    'greek yogurt': 'yaourt grec',
    'egg': 'œuf',
    'eggs': 'œufs',
    'egg white': 'blanc d\'œuf',
    'egg yolk': 'jaune d\'œuf',

    // Herbes & épices
    'salt': 'sel',
    'sugar': 'sucre',
    'brown sugar': 'cassonade',
    'basil': 'basilic',
    'fresh basil': 'basilic frais',
    'parsley': 'persil',
    'cilantro': 'coriandre',
    'coriander': 'coriandre',
    'mint': 'menthe',
    'thyme': 'thym',
    'rosemary': 'romarin',
    'oregano': 'origan',
    'dill': 'aneth',
    'sage': 'sauge',
    'bay leaf': 'feuille de laurier',
    'bay leaves': 'feuilles de laurier',
    'chives': 'ciboulette',
    'cumin': 'cumin',
    'paprika': 'paprika',
    'smoked paprika': 'paprika fumé',
    'turmeric': 'curcuma',
    'cinnamon': 'cannelle',
    'nutmeg': 'noix de muscade',
    'chili powder': 'piment en poudre',
    'cayenne': 'cayenne',
    'curry powder': 'curry',
    'garam masala': 'garam masala',
    'cardamom': 'cardamome',
    'clove': 'clou de girofle',
    'cloves': 'clous de girofle',
    'vanilla': 'vanille',
    'vanilla extract': 'extrait de vanille',
    'herbs': 'herbes',
    'italian seasoning': 'herbes italiennes',

    // Huiles & sauces
    'olive oil': 'huile d\'olive',
    'extra virgin olive oil': 'huile d\'olive extra vierge',
    'vegetable oil': 'huile végétale',
    'coconut oil': 'huile de coco',
    'sesame oil': 'huile de sésame',
    'soy sauce': 'sauce soja',
    'tamari': 'tamari',
    'vinegar': 'vinaigre',
    'balsamic vinegar': 'vinaigre balsamique',
    'apple cider vinegar': 'vinaigre de cidre',
    'lemon juice': 'jus de citron',
    'lime juice': 'jus de citron vert',
    'mustard': 'moutarde',
    'dijon mustard': 'moutarde de Dijon',
    'ketchup': 'ketchup',
    'mayonnaise': 'mayonnaise',
    'tahini': 'tahini',
    'peanut butter': 'beurre de cacahuète',
    'tomato paste': 'concentré de tomate',
    'tomato sauce': 'sauce tomate',
    'passata': 'coulis de tomate',
    'salsa': 'salsa',
    'pesto': 'pesto',
    'hot sauce': 'sauce piquante',
    'maple syrup': 'sirop d\'érable',
    'honey': 'miel',
    'agave': 'agave',
    'molasses': 'mélasse',

    // Noix & graines
    'almond': 'amande',
    'almonds': 'amandes',
    'walnut': 'noix',
    'walnuts': 'noix',
    'cashew': 'noix de cajou',
    'cashews': 'noix de cajou',
    'peanut': 'cacahuète',
    'peanuts': 'cacahuètes',
    'pistachio': 'pistache',
    'pistachios': 'pistaches',
    'hazelnut': 'noisette',
    'hazelnuts': 'noisettes',
    'pine nuts': 'pignons de pin',
    'sesame seeds': 'graines de sésame',
    'chia seeds': 'graines de chia',
    'flaxseed': 'graines de lin',
    'flax seeds': 'graines de lin',
    'sunflower seeds': 'graines de tournesol',
    'pumpkin seeds': 'graines de courge',

    // Divers
    'water': 'eau',
    'ice': 'glace',
    'broth': 'bouillon',
    'vegetable broth': 'bouillon de légumes',
    'stock': 'bouillon',
    'vegetable stock': 'bouillon de légumes',
    'baking powder': 'levure chimique',
    'baking soda': 'bicarbonate de soude',
    'yeast': 'levure',
    'cornstarch': 'amidon de maïs',
    'corn starch': 'amidon de maïs',
    'starch': 'amidon',
    'cocoa': 'cacao',
    'cocoa powder': 'cacao en poudre',
    'chocolate': 'chocolat',
    'dark chocolate': 'chocolat noir',
    'nutritional yeast': 'levure nutritionnelle',
    'miso': 'miso',
    'nori': 'nori',
    'capers': 'câpres',
    'olives': 'olives',
    'sun-dried tomatoes': 'tomates séchées',
    'dried tomatoes': 'tomates séchées',
    'coconut cream': 'crème de coco',
    'coconut sugar': 'sucre de coco',
  };

  static final Map<String, String> _frToEn = {
    for (final e in _enToFr.entries) e.value.toLowerCase(): e.key,
    // Variantes FR fréquentes
    'tomates': 'tomatoes',
    'oignons': 'onions',
    'carottes': 'carrots',
    'pommes de terre': 'potatoes',
    'pomme de terre': 'potato',
    'courgettes': 'zucchini',
    'courgette': 'zucchini',
    'aubergines': 'eggplant',
    'aubergine': 'eggplant',
    'poivrons': 'bell pepper',
    'champignons': 'mushrooms',
    'épinard': 'spinach',
    'oeuf': 'egg',
    'oeufs': 'eggs',
    'œuf': 'egg',
    'œufs': 'eggs',
    'farine': 'flour',
    'huile d\'olive': 'olive oil',
    'huile olive': 'olive oil',
    'persil': 'parsley',
    'coriandre': 'cilantro',
    'pois chiche': 'chickpea',
    'pois chiches': 'chickpeas',
    'haricot vert': 'green bean',
    'haricots verts': 'green beans',
    'patate douce': 'sweet potato',
    'lait d\'amande': 'almond milk',
    'lait avoine': 'oat milk',
    'sauce soja': 'soy sauce',
    'concentré de tomates': 'tomato paste',
    'bouillon légumes': 'vegetable broth',
    'bouillon de legumes': 'vegetable broth',
    'levure chimique': 'baking powder',
    'comté': 'comte cheese',
    'comte': 'comte cheese',
    'gruyère': 'gruyere cheese',
    'gruyere': 'gruyere cheese',
    'chèvre': 'goat cheese',
    'chevre': 'goat cheese',
    'emmental': 'emmental cheese',
  };

  /// Affiche un nom d'ingrédient en français (depuis l'anglais API).
  static String toFrench(String name) {
    final cleaned = name.trim().toLowerCase();
    if (cleaned.isEmpty) return name;

    final direct = _enToFr[cleaned];
    if (direct != null) return _capitalize(direct);

    // Essaie sans adjectifs courants / pluriels approximatifs
    for (final entry in _enToFr.entries) {
      if (cleaned == entry.key ||
          cleaned.endsWith(' ${entry.key}') ||
          cleaned.startsWith('${entry.key} ') ||
          cleaned.contains(' ${entry.key} ')) {
        // Remplace le terme connu dans la phrase
        final translated = cleaned.replaceAll(entry.key, entry.value);
        return _capitalize(translated);
      }
    }

    return _capitalize(name.trim());
  }

  /// Convertit un nom saisi (souvent FR) vers l'anglais pour Spoonacular.
  static String toEnglish(String name) {
    final cleaned = name.trim().toLowerCase();
    if (cleaned.isEmpty) return name;

    final direct = _frToEn[cleaned];
    if (direct != null) return direct;

    // Déjà en anglais ?
    if (_enToFr.containsKey(cleaned)) return cleaned;

    for (final entry in _frToEn.entries) {
      if (cleaned.contains(entry.key)) {
        return cleaned.replaceAll(entry.key, entry.value);
      }
    }

    return cleaned;
  }

  static List<String> listToFrench(List<String> names) =>
      names.map(toFrench).toList();

  static List<String> listToEnglish(List<String> names) =>
      names.map(toEnglish).toList();

  /// Traduit une ligne d'ingrédient complète (ex: "2 cups chopped tomato").
  static String phraseToFrench(String original) {
    final trimmed = original.trim();
    if (trimmed.isEmpty) return original;

    var result = trimmed.toLowerCase();
    // Remplace les termes connus (les plus longs d'abord)
    final keys = _enToFr.keys.toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    for (final en in keys) {
      if (result.contains(en)) {
        result = result.replaceAll(en, _enToFr[en]!);
      }
    }

    // Unités courantes
    result = result
        .replaceAll(RegExp(r'\bcups?\b'), 'tasse(s)')
        .replaceAll(RegExp(r'\btbsp\b'), 'c. à s.')
        .replaceAll(RegExp(r'\btablespoons?\b'), 'c. à s.')
        .replaceAll(RegExp(r'\btsp\b'), 'c. à c.')
        .replaceAll(RegExp(r'\bteaspoons?\b'), 'c. à c.')
        .replaceAll(RegExp(r'\boz\b'), 'oz')
        .replaceAll(RegExp(r'\bpounds?\b'), 'livre(s)')
        .replaceAll(RegExp(r'\blbs?\b'), 'lb')
        .replaceAll(RegExp(r'\bcloves?\b'), 'gousse(s)')
        .replaceAll(RegExp(r'\bslices?\b'), 'tranche(s)')
        .replaceAll(RegExp(r'\bchopped\b'), 'haché(e)')
        .replaceAll(RegExp(r'\bdiced\b'), 'en dés')
        .replaceAll(RegExp(r'\bsliced\b'), 'en tranches')
        .replaceAll(RegExp(r'\bminced\b'), 'émincé(e)')
        .replaceAll(RegExp(r'\bfresh\b'), 'frais')
        .replaceAll(RegExp(r'\bdried\b'), 'séché(e)')
        .replaceAll(RegExp(r'\bground\b'), 'moulu(e)')
        .replaceAll(RegExp(r'\boptional\b'), 'optionnel')
        .replaceAll(RegExp(r'\bto taste\b'), 'selon le goût');

    return _capitalize(result);
  }

  static String _capitalize(String s) {
    if (s.isEmpty) return s;
    return s[0].toUpperCase() + s.substring(1);
  }
}
