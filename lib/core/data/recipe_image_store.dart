import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Copie les photos utilisateur dans le dossier documents de l'app.
class RecipeImageStore {
  RecipeImageStore._();
  static final RecipeImageStore instance = RecipeImageStore._();

  Future<Directory> _dir() async {
    final root = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(root.path, 'user_recipe_images'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<Directory> _videoDir() async {
    final root = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(root.path, 'user_recipe_videos'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Copie [sourcePath] et retourne le chemin persistant.
  Future<String> persist(String sourcePath, {String? prefix}) async {
    final dir = await _dir();
    final ext = p.extension(sourcePath).isEmpty ? '.jpg' : p.extension(sourcePath);
    final name =
        '${prefix ?? 'img'}_${DateTime.now().millisecondsSinceEpoch}$ext';
    final dest = p.join(dir.path, name);
    await File(sourcePath).copy(dest);
    return dest;
  }

  /// Copie la vidéo seulement si elle n'est pas déjà dans le dossier privé.
  Future<String> persistVideoIfOutside(String sourcePath) async {
    final dir = await _videoDir();
    final normalized = p.normalize(sourcePath);
    if (p.isWithin(dir.path, normalized)) return normalized;
    return persistVideo(sourcePath);
  }

  /// Copie une vidéo partagée dans le stockage privé de l'app.
  Future<String> persistVideo(String sourcePath, {String? prefix}) async {
    final dir = await _videoDir();
    final ext = p.extension(sourcePath).isEmpty ? '.mp4' : p.extension(sourcePath);
    final name =
        '${prefix ?? 'vid'}_${DateTime.now().millisecondsSinceEpoch}$ext';
    final dest = p.join(dir.path, name);
    await File(sourcePath).copy(dest);
    return dest;
  }

  Future<void> deleteIfLocal(String? path) async {
    if (path == null || path.isEmpty) return;
    if (path.startsWith('http')) return;
    final file = File(path);
    if (await file.exists()) {
      await file.delete();
    }
  }
}

/// IDs des recettes créées par l'utilisateur : ≤ -500001
class UserRecipeIds {
  static const int base = 500000;

  static bool isUser(int id) => id <= -base - 1;

  static int toAppId(int dbId) => -(base + dbId);

  static int? toDbId(int appId) {
    if (!isUser(appId)) return null;
    return -appId - base;
  }
}
