import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../data/recipe_image_store.dart';
import '../../shared/models/recipe.dart';

class CookedRecipe {
  const CookedRecipe({
    required this.recipeId,
    required this.title,
    this.image,
    required this.cookedAt,
    this.readyInMinutes,
    this.vegetarian = false,
    this.vegan = false,
  });

  final int recipeId;
  final String title;
  final String? image;
  final DateTime cookedAt;
  final int? readyInMinutes;
  final bool vegetarian;
  final bool vegan;

  RecipeSummary toSummary() => RecipeSummary(
        id: recipeId,
        title: title,
        image: image,
        readyInMinutes: readyInMinutes,
        vegetarian: vegetarian,
        vegan: vegan,
      );
}

class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  static const int schemaVersion = 5;

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _open();
    return _db!;
  }

  Future<Database> _open() async {
    final dir = await getApplicationDocumentsDirectory();
    final path = join(dir.path, 'app_food.db');
    return openDatabase(
      path,
      version: schemaVersion,
      onCreate: (db, version) async {
        await _createV1(db);
        await _upgradeToV2(db);
        await _upgradeToV3(db);
        await _upgradeToV4(db);
        await _upgradeToV5(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) await _upgradeToV2(db);
        if (oldVersion < 3) await _upgradeToV3(db);
        if (oldVersion < 4) await _upgradeToV4(db);
        if (oldVersion < 5) await _upgradeToV5(db);
      },
    );
  }

  Future<void> _createV1(Database db) async {
    await db.execute('''
      CREATE TABLE recipes_cache (
        id INTEGER PRIMARY KEY,
        title TEXT NOT NULL,
        image TEXT,
        ready_in_minutes INTEGER,
        servings INTEGER,
        vegetarian INTEGER NOT NULL DEFAULT 0,
        vegan INTEGER NOT NULL DEFAULT 0,
        detail_json TEXT,
        cached_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE favorites (
        recipe_id INTEGER PRIMARY KEY,
        title TEXT NOT NULL,
        image TEXT,
        ready_in_minutes INTEGER,
        servings INTEGER,
        vegetarian INTEGER NOT NULL DEFAULT 0,
        vegan INTEGER NOT NULL DEFAULT 0,
        added_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE fridge_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE
      )
    ''');
    await db.execute('''
      CREATE TABLE meal_plan_entries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT NOT NULL,
        slot TEXT NOT NULL,
        recipe_id INTEGER NOT NULL,
        recipe_title TEXT NOT NULL,
        recipe_image TEXT,
        UNIQUE(date, slot)
      )
    ''');
  }

  Future<void> _upgradeToV2(Database db) async {
    try {
      await db.execute(
        'ALTER TABLE meal_plan_entries ADD COLUMN servings INTEGER',
      );
    } catch (_) {}
  }

  Future<void> _upgradeToV3(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS cooked_history (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        recipe_id INTEGER NOT NULL,
        title TEXT NOT NULL,
        image TEXT,
        ready_in_minutes INTEGER,
        vegetarian INTEGER NOT NULL DEFAULT 0,
        vegan INTEGER NOT NULL DEFAULT 0,
        cooked_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS shopping_checked (
        name TEXT PRIMARY KEY,
        checked_at INTEGER NOT NULL
      )
    ''');
  }

  Future<void> _upgradeToV4(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS user_recipes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        image TEXT,
        ready_in_minutes INTEGER,
        servings INTEGER,
        vegetarian INTEGER NOT NULL DEFAULT 1,
        vegan INTEGER NOT NULL DEFAULT 0,
        detail_json TEXT NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
  }

  Future<void> _upgradeToV5(Database db) async {
    await _addColumnIfMissing(db, 'user_recipes', 'source_type', 'TEXT');
    await _addColumnIfMissing(db, 'user_recipes', 'source_url', 'TEXT');
    await _addColumnIfMissing(db, 'user_recipes', 'source_external_id', 'TEXT');
    await _addColumnIfMissing(db, 'user_recipes', 'source_author', 'TEXT');
    await _addColumnIfMissing(db, 'user_recipes', 'video_path', 'TEXT');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_user_recipes_source '
      'ON user_recipes(source_type, source_url)',
    );
  }

  Future<void> _addColumnIfMissing(
    Database db,
    String table,
    String column,
    String type,
  ) async {
    final info = await db.rawQuery('PRAGMA table_info($table)');
    final exists = info.any((row) => row['name'] == column);
    if (exists) return;
    await db.execute('ALTER TABLE $table ADD COLUMN $column $type');
  }

  @visibleForTesting
  static Future<void> createLegacyV4Schema(Database db) async {
    final helper = AppDatabase._();
    await helper._createV1(db);
    await helper._upgradeToV2(db);
    await helper._upgradeToV3(db);
    await helper._upgradeToV4(db);
  }

  @visibleForTesting
  static Future<void> upgradeToV5(Database db) {
    return AppDatabase._()._upgradeToV5(db);
  }

  // --- Recipes cache ---

  Future<void> cacheRecipeDetail(RecipeDetail detail) async {
    final db = await database;
    await db.insert(
      'recipes_cache',
      {
        'id': detail.id,
        'title': detail.title,
        'image': detail.image,
        'ready_in_minutes': detail.readyInMinutes,
        'servings': detail.servings,
        'vegetarian': detail.vegetarian ? 1 : 0,
        'vegan': detail.vegan ? 1 : 0,
        'detail_json': jsonEncode(detail.toJson()),
        'cached_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<RecipeDetail?> getCachedRecipe(int id, {Duration ttl = const Duration(days: 7)}) async {
    final db = await database;
    final rows = await db.query(
      'recipes_cache',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final row = rows.first;
    final jsonStr = row['detail_json'] as String?;
    if (jsonStr == null || jsonStr.isEmpty) return null;
    final cachedAt = DateTime.fromMillisecondsSinceEpoch(row['cached_at'] as int);
    if (DateTime.now().difference(cachedAt) > ttl) return null;
    return RecipeDetail.fromJson(jsonDecode(jsonStr) as Map<String, dynamic>);
  }

  Future<List<RecipeSummary>> getCachedSummaries({int limit = 40}) async {
    final db = await database;
    final rows = await db.query(
      'recipes_cache',
      orderBy: 'cached_at DESC',
      limit: limit,
    );
    return rows.map(_summaryFromCacheRow).toList();
  }

  /// Enregistre les résumés d'une recherche sans écraser un détail déjà en cache.
  Future<void> upsertRecipeSummaries(List<RecipeSummary> recipes) async {
    if (recipes.isEmpty) return;
    final db = await database;
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final r in recipes) {
      final existing = await db.query(
        'recipes_cache',
        columns: ['id', 'detail_json', 'image'],
        where: 'id = ?',
        whereArgs: [r.id],
        limit: 1,
      );
      if (existing.isEmpty) {
        await db.insert('recipes_cache', {
          'id': r.id,
          'title': r.title,
          'image': r.image,
          'ready_in_minutes': r.readyInMinutes,
          'servings': r.servings,
          'vegetarian': r.vegetarian ? 1 : 0,
          'vegan': r.vegan ? 1 : 0,
          'detail_json': null,
          'cached_at': now,
        });
      } else {
        await db.update(
          'recipes_cache',
          {
            'title': r.title,
            'image': r.image ?? existing.first['image'],
            'ready_in_minutes': r.readyInMinutes,
            'servings': r.servings,
            'vegetarian': r.vegetarian ? 1 : 0,
            'vegan': r.vegan ? 1 : 0,
            'cached_at': now,
          },
          where: 'id = ?',
          whereArgs: [r.id],
        );
      }
    }
  }

  /// Bibliothèque locale : favoris + cache + historique + menu + recettes perso.
  /// [diet] : null = tous, 'vegan', 'vegetarian'
  /// [source] : all | favorites | cooked | viewed | mine
  Future<List<RecipeSummary>> searchLocalLibrary({
    String? query,
    String? diet,
    int? maxReadyTime,
    String source = 'all',
  }) async {
    final byId = <int, RecipeSummary>{};
    final favoriteIds = <int>{};
    final cookedIds = <int>{};
    final viewedIds = <int>{};
    final mineIds = <int>{};

    void put(RecipeSummary r) {
      final existing = byId[r.id];
      if (existing == null) {
        byId[r.id] = r;
        return;
      }
      byId[r.id] = RecipeSummary(
        id: r.id,
        title: r.title.isNotEmpty ? r.title : existing.title,
        image: r.image ?? existing.image,
        readyInMinutes: r.readyInMinutes ?? existing.readyInMinutes,
        servings: r.servings ?? existing.servings,
        vegetarian: r.vegetarian || existing.vegetarian,
        vegan: r.vegan || existing.vegan,
      );
    }

    final favorites = await getFavorites();
    for (final r in favorites) {
      favoriteIds.add(r.id);
      put(r);
    }

    final db = await database;
    final cacheRows = await db.query('recipes_cache', orderBy: 'cached_at DESC');
    for (final row in cacheRows) {
      final summary = _summaryFromCacheRow(row);
      viewedIds.add(summary.id);
      put(summary);
    }

    final cooked = await getCookedHistory(limit: 100);
    for (final c in cooked) {
      cookedIds.add(c.recipeId);
      put(c.toSummary());
    }

    for (final entry in await getAllMealPlan()) {
      put(
        RecipeSummary(
          id: entry.recipeId,
          title: entry.recipeTitle,
          image: entry.recipeImage,
          servings: entry.servings,
        ),
      );
    }

    final mine = await listUserRecipes();
    for (final r in mine) {
      mineIds.add(r.id);
      put(r);
    }

    var results = byId.values.toList();

    switch (source) {
      case 'favorites':
        results = results.where((r) => favoriteIds.contains(r.id)).toList();
      case 'cooked':
        results = results.where((r) => cookedIds.contains(r.id)).toList();
      case 'viewed':
        results = results.where((r) => viewedIds.contains(r.id)).toList();
      case 'mine':
        results = results.where((r) => mineIds.contains(r.id)).toList();
      default:
        break;
    }

    final q = query?.trim().toLowerCase();
    if (q != null && q.isNotEmpty) {
      results = results.where((r) => r.title.toLowerCase().contains(q)).toList();
    }

    if (diet == 'vegan') {
      results = results.where((r) => r.vegan).toList();
    }

    if (maxReadyTime != null) {
      results = results
          .where(
            (r) => r.readyInMinutes == null || r.readyInMinutes! <= maxReadyTime,
          )
          .toList();
    }

    // Mes recettes / favoris d'abord, puis alpha
    results.sort((a, b) {
      final aMine = mineIds.contains(a.id) ? 0 : 1;
      final bMine = mineIds.contains(b.id) ? 0 : 1;
      if (source == 'all' && aMine != bMine) return aMine.compareTo(bMine);
      final aFav = favoriteIds.contains(a.id) ? 0 : 1;
      final bFav = favoriteIds.contains(b.id) ? 0 : 1;
      if (aFav != bFav) return aFav.compareTo(bFav);
      return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    });
    return results;
  }

  Future<int> localLibraryCount() async {
    return (await searchLocalLibrary()).length;
  }

  RecipeSummary _summaryFromCacheRow(Map<String, Object?> r) {
    return RecipeSummary(
      id: r['id'] as int,
      title: r['title'] as String,
      image: r['image'] as String?,
      readyInMinutes: r['ready_in_minutes'] as int?,
      servings: r['servings'] as int?,
      vegetarian: (r['vegetarian'] as int) == 1,
      vegan: (r['vegan'] as int) == 1,
    );
  }

  // --- Favorites ---

  Future<void> addFavorite(RecipeSummary recipe) async {
    final db = await database;
    await db.insert(
      'favorites',
      {
        'recipe_id': recipe.id,
        'title': recipe.title,
        'image': recipe.image,
        'ready_in_minutes': recipe.readyInMinutes,
        'servings': recipe.servings,
        'vegetarian': recipe.vegetarian ? 1 : 0,
        'vegan': recipe.vegan ? 1 : 0,
        'added_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> removeFavorite(int recipeId) async {
    final db = await database;
    await db.delete('favorites', where: 'recipe_id = ?', whereArgs: [recipeId]);
  }

  Future<bool> isFavorite(int recipeId) async {
    final db = await database;
    final rows = await db.query(
      'favorites',
      where: 'recipe_id = ?',
      whereArgs: [recipeId],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<List<RecipeSummary>> getFavorites() async {
    final db = await database;
    final rows = await db.query('favorites', orderBy: 'added_at DESC');
    return rows
        .map(
          (r) => RecipeSummary(
            id: r['recipe_id'] as int,
            title: r['title'] as String,
            image: r['image'] as String?,
            readyInMinutes: r['ready_in_minutes'] as int?,
            servings: r['servings'] as int?,
            vegetarian: (r['vegetarian'] as int) == 1,
            vegan: (r['vegan'] as int) == 1,
          ),
        )
        .toList();
  }

  // --- Fridge ---

  Future<List<FridgeItem>> getFridgeItems() async {
    final db = await database;
    final rows = await db.query('fridge_items', orderBy: 'name COLLATE NOCASE ASC');
    return rows
        .map((r) => FridgeItem(id: r['id'] as int, name: r['name'] as String))
        .toList();
  }

  Future<void> addFridgeItem(String name) async {
    final db = await database;
    final cleaned = name.trim().toLowerCase();
    if (cleaned.isEmpty) return;
    await db.insert(
      'fridge_items',
      {'name': cleaned},
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<void> removeFridgeItem(int id) async {
    final db = await database;
    await db.delete('fridge_items', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> clearFridge() async {
    final db = await database;
    await db.delete('fridge_items');
  }

  // --- Meal plan ---

  Future<List<MealPlanEntry>> getMealPlanBetween(DateTime start, DateTime end) async {
    final db = await database;
    final startKey = _dateKey(start);
    final endKey = _dateKey(end);
    final rows = await db.query(
      'meal_plan_entries',
      where: 'date >= ? AND date <= ?',
      whereArgs: [startKey, endKey],
      orderBy: 'date ASC, slot ASC',
    );
    return rows.map(_mealFromRow).toList();
  }

  Future<List<MealPlanEntry>> getAllMealPlan() async {
    final db = await database;
    final rows = await db.query('meal_plan_entries', orderBy: 'date ASC, slot ASC');
    return rows.map(_mealFromRow).toList();
  }

  Future<void> upsertMealPlan({
    required DateTime date,
    required MealSlot slot,
    required RecipeSummary recipe,
    int? servings,
  }) async {
    final db = await database;
    await db.insert(
      'meal_plan_entries',
      {
        'date': _dateKey(date),
        'slot': slot.storageValue,
        'recipe_id': recipe.id,
        'recipe_title': recipe.title,
        'recipe_image': recipe.image,
        'servings': servings ?? recipe.servings,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> removeMealPlan(int id) async {
    final db = await database;
    await db.delete('meal_plan_entries', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> clearMealPlanDay(DateTime date) async {
    final db = await database;
    await db.delete('meal_plan_entries', where: 'date = ?', whereArgs: [_dateKey(date)]);
  }

  Future<void> clearMealPlanBetween(DateTime start, DateTime end) async {
    final db = await database;
    await db.delete(
      'meal_plan_entries',
      where: 'date >= ? AND date <= ?',
      whereArgs: [_dateKey(start), _dateKey(end)],
    );
  }

  /// Copie le menu d'une semaine source vers une semaine cible.
  Future<int> copyWeekPlan({
    required DateTime fromStart,
    required DateTime toStart,
  }) async {
    final source = await getMealPlanBetween(
      fromStart,
      fromStart.add(const Duration(days: 6)),
    );
    await clearMealPlanBetween(toStart, toStart.add(const Duration(days: 6)));
    var count = 0;
    for (final entry in source) {
      final dayOffset = entry.date.difference(
        DateTime(fromStart.year, fromStart.month, fromStart.day),
      ).inDays;
      final targetDate = toStart.add(Duration(days: dayOffset));
      await upsertMealPlan(
        date: targetDate,
        slot: entry.slot,
        recipe: RecipeSummary(
          id: entry.recipeId,
          title: entry.recipeTitle,
          image: entry.recipeImage,
          servings: entry.servings,
        ),
        servings: entry.servings,
      );
      count++;
    }
    return count;
  }

  MealPlanEntry _mealFromRow(Map<String, Object?> r) {
    final dateStr = r['date'] as String;
    final parts = dateStr.split('-');
    return MealPlanEntry(
      id: r['id'] as int,
      date: DateTime(int.parse(parts[0]), int.parse(parts[1]), int.parse(parts[2])),
      slot: MealSlotX.fromStorage(r['slot'] as String),
      recipeId: r['recipe_id'] as int,
      recipeTitle: r['recipe_title'] as String,
      recipeImage: r['recipe_image'] as String?,
      servings: r['servings'] as int?,
    );
  }

  // --- Cooked history ---

  Future<void> markCooked(RecipeSummary recipe) async {
    final db = await database;
    await db.insert('cooked_history', {
      'recipe_id': recipe.id,
      'title': recipe.title,
      'image': recipe.image,
      'ready_in_minutes': recipe.readyInMinutes,
      'vegetarian': recipe.vegetarian ? 1 : 0,
      'vegan': recipe.vegan ? 1 : 0,
      'cooked_at': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Future<List<CookedRecipe>> getCookedHistory({int limit = 50}) async {
    final db = await database;
    final rows = await db.query(
      'cooked_history',
      orderBy: 'cooked_at DESC',
      limit: limit,
    );
    return rows
        .map(
          (r) => CookedRecipe(
            recipeId: r['recipe_id'] as int,
            title: r['title'] as String,
            image: r['image'] as String?,
            cookedAt: DateTime.fromMillisecondsSinceEpoch(r['cooked_at'] as int),
            readyInMinutes: r['ready_in_minutes'] as int?,
            vegetarian: (r['vegetarian'] as int) == 1,
            vegan: (r['vegan'] as int) == 1,
          ),
        )
        .toList();
  }

  Future<Set<int>> getRecentlyCookedIds({int withinDays = 14}) async {
    final db = await database;
    final since = DateTime.now()
        .subtract(Duration(days: withinDays))
        .millisecondsSinceEpoch;
    final rows = await db.query(
      'cooked_history',
      columns: ['recipe_id'],
      where: 'cooked_at >= ?',
      whereArgs: [since],
    );
    return rows.map((r) => r['recipe_id'] as int).toSet();
  }

  Future<void> clearCookedHistory() async {
    final db = await database;
    await db.delete('cooked_history');
  }

  // --- Shopping checked (persistant) ---

  Future<Set<String>> getCheckedShoppingItems() async {
    final db = await database;
    final rows = await db.query('shopping_checked');
    return rows.map((r) => (r['name'] as String).toLowerCase()).toSet();
  }

  Future<void> setShoppingItemChecked(String name, bool checked) async {
    final db = await database;
    final key = name.trim().toLowerCase();
    if (key.isEmpty) return;
    if (checked) {
      await db.insert(
        'shopping_checked',
        {
          'name': key,
          'checked_at': DateTime.now().millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } else {
      await db.delete('shopping_checked', where: 'name = ?', whereArgs: [key]);
    }
  }

  Future<void> clearCheckedShoppingItems() async {
    final db = await database;
    await db.delete('shopping_checked');
  }

  Future<void> setAllShoppingChecked(Iterable<String> names) async {
    final db = await database;
    final batch = db.batch();
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final name in names) {
      final key = name.trim().toLowerCase();
      if (key.isEmpty) continue;
      batch.insert(
        'shopping_checked',
        {'name': key, 'checked_at': now},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  // --- Recettes personnelles ---

  Future<List<RecipeSummary>> listUserRecipes() async {
    final db = await database;
    final rows = await db.query('user_recipes', orderBy: 'updated_at DESC');
    return rows.map((row) {
      final dbId = row['id'] as int;
      return RecipeSummary(
        id: UserRecipeIds.toAppId(dbId),
        title: row['title'] as String,
        image: row['image'] as String?,
        readyInMinutes: row['ready_in_minutes'] as int?,
        servings: row['servings'] as int?,
        vegetarian: (row['vegetarian'] as int) == 1,
        vegan: (row['vegan'] as int) == 1,
      );
    }).toList();
  }

  Future<RecipeDetail?> getUserRecipe(int appId) async {
    final dbId = UserRecipeIds.toDbId(appId);
    if (dbId == null) return null;
    final db = await database;
    final rows = await db.query(
      'user_recipes',
      where: 'id = ?',
      whereArgs: [dbId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final row = rows.first;
    final json = jsonDecode(row['detail_json'] as String) as Map<String, dynamic>;
    return RecipeDetail.fromJson({
      ...json,
      'id': appId,
      'sourceType': row['source_type'] ?? json['sourceType'],
      'sourceUrl': row['source_url'] ?? json['sourceUrl'],
      'sourceExternalId': row['source_external_id'] ?? json['sourceExternalId'],
      'sourceAuthor': row['source_author'] ?? json['sourceAuthor'],
      'videoPath': row['video_path'] ?? json['videoPath'],
      'summary': json['summary'],
    });
  }

  Future<RecipeSummary?> findUserRecipeBySource({
    required RecipeSourceType sourceType,
    required String sourceUrl,
  }) async {
    final db = await database;
    final rows = await db.query(
      'user_recipes',
      where: 'source_type = ? AND source_url = ?',
      whereArgs: [sourceType.storageValue, sourceUrl],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final row = rows.first;
    return RecipeSummary(
      id: UserRecipeIds.toAppId(row['id'] as int),
      title: row['title'] as String,
      image: row['image'] as String?,
      readyInMinutes: row['ready_in_minutes'] as int?,
      servings: row['servings'] as int?,
      vegetarian: (row['vegetarian'] as int) == 1,
      vegan: (row['vegan'] as int) == 1,
    );
  }

  RecipeDetail _userRecipeWithId(RecipeDetail detail, int appId) {
    return detail.copyWith(
      id: appId,
      diets: [
        if (detail.vegan) 'vegan',
        if (detail.vegetarian) 'vegetarian',
      ],
    );
  }

  Map<String, Object?> _userRecipePayload(RecipeDetail detail, int now) {
    return {
      'title': detail.title,
      'image': detail.image,
      'ready_in_minutes': detail.readyInMinutes,
      'servings': detail.servings,
      'vegetarian': detail.vegetarian ? 1 : 0,
      'vegan': detail.vegan ? 1 : 0,
      'source_type': detail.sourceType.storageValue,
      'source_url': detail.sourceUrl,
      'source_external_id': detail.sourceExternalId,
      'source_author': detail.sourceAuthor,
      'video_path': detail.videoPath,
      'updated_at': now,
    };
  }

  /// Crée ou met à jour. [detail.id] < 0 existant = update ; sinon insert.
  Future<RecipeDetail> saveUserRecipe(RecipeDetail detail) async {
    final db = await database;
    final now = DateTime.now().millisecondsSinceEpoch;
    final existingDbId = UserRecipeIds.toDbId(detail.id);
    final payload = _userRecipePayload(detail, now);

    late int dbId;
    late int appId;

    if (existingDbId != null) {
      dbId = existingDbId;
      appId = detail.id;
      final withId = _userRecipeWithId(detail, appId);
      await db.update(
        'user_recipes',
        {...payload, 'detail_json': jsonEncode(withId.toJson())},
        where: 'id = ?',
        whereArgs: [dbId],
      );
      await cacheRecipeDetail(withId);
      return withId;
    }

    dbId = await db.insert('user_recipes', {
      ...payload,
      'detail_json': '{}',
    });
    appId = UserRecipeIds.toAppId(dbId);
    final withId = _userRecipeWithId(detail, appId);
    await db.update(
      'user_recipes',
      {'detail_json': jsonEncode(withId.toJson())},
      where: 'id = ?',
      whereArgs: [dbId],
    );
    await cacheRecipeDetail(withId);
    return withId;
  }

  Future<void> deleteUserRecipe(int appId) async {
    final dbId = UserRecipeIds.toDbId(appId);
    if (dbId == null) return;
    final existing = await getUserRecipe(appId);
    if (existing != null) {
      await RecipeImageStore.instance.deleteIfLocal(existing.image);
      await RecipeImageStore.instance.deleteIfLocal(existing.videoPath);
      for (final step in existing.steps) {
        await RecipeImageStore.instance.deleteIfLocal(step.imagePath);
      }
    }
    final db = await database;
    await db.delete('user_recipes', where: 'id = ?', whereArgs: [dbId]);
    await db.delete('recipes_cache', where: 'id = ?', whereArgs: [appId]);
    await db.delete('favorites', where: 'recipe_id = ?', whereArgs: [appId]);
  }

  String _dateKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
