import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'app.dart';
import 'core/config/env.dart';
import 'core/prefs/user_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // sqflite natif = Android/iOS. Sur Linux/Windows/macOS, il faut FFI.
  if (!kIsWeb && (Platform.isLinux || Platform.isWindows || Platform.isMacOS)) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  final prefs = await SharedPreferences.getInstance();

  try {
    await dotenv.load(fileName: '.env');
  } catch (e) {
    throw StateError(
      'Impossible de charger .env. Copiez .env.example vers .env et ajoutez votre clé Spoonacular.',
    );
  }

  final router = createRouter();

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
      child: Env.hasApiKey
          ? AppFoodApp(router: router)
          : const _MissingKeyApp(),
    ),
  );
}

class _MissingKeyApp extends StatelessWidget {
  const _MissingKeyApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.vpn_key, size: 64, color: Colors.green.shade700),
                const SizedBox(height: 16),
                const Text(
                  'Clé API Spoonacular requise',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                const Text(
                  '1. Créez un compte gratuit sur spoonacular.com/food-api\n'
                  '2. Copiez .env.example vers .env\n'
                  '3. Remplacez YOUR_API_KEY_HERE par votre clé\n'
                  '4. Relancez l\'application',
                  textAlign: TextAlign.left,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
