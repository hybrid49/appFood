import 'package:flutter_dotenv/flutter_dotenv.dart';

class Env {
  static String get spoonacularApiKey {
    final key = dotenv.env['SPOONACULAR_API_KEY']?.trim() ?? '';
    if (key.isEmpty || key == 'YOUR_API_KEY_HERE') {
      throw StateError(
        'Clé Spoonacular manquante. Copiez .env.example vers .env et renseignez SPOONACULAR_API_KEY.',
      );
    }
    return key;
  }

  static bool get hasApiKey {
    final key = dotenv.env['SPOONACULAR_API_KEY']?.trim() ?? '';
    return key.isNotEmpty && key != 'YOUR_API_KEY_HERE';
  }

  /// URL du backend d'analyse. Vide si l'analyse IA n'est pas configurée.
  /// La clé OpenAI ne doit jamais figurer ici.
  static String? get appfoodApiBaseUrl {
    final raw = dotenv.env['APPFOOD_API_BASE_URL']?.trim() ?? '';
    if (raw.isEmpty) return null;
    return raw.endsWith('/') ? raw.substring(0, raw.length - 1) : raw;
  }
}
