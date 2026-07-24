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
}
