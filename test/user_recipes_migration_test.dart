import 'dart:ffi';
import 'dart:io';

import 'package:app_food/core/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqlite3/open.dart';

void main() {
  setUpAll(() {
    if (Platform.isLinux) {
      open.overrideFor(OperatingSystem.linux, () {
        return DynamicLibrary.open('libsqlite3.so.0');
      });
    }
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  test('migration SQLite v4 → v5 conserve les recettes et ajoute les colonnes',
      () async {
    final dir = await Directory.systemTemp.createTemp('appfood_mig_');
    final path = p.join(dir.path, 'app_food.db');

    final v4 = await databaseFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 4,
        onCreate: (db, version) async {
          await AppDatabase.createLegacyV4Schema(db);
        },
      ),
    );

    final insertedId = await v4.insert('user_recipes', {
      'title': 'Tarte aux poireaux',
      'image': null,
      'ready_in_minutes': 40,
      'servings': 4,
      'vegetarian': 1,
      'vegan': 0,
      'detail_json':
          '{"id":-500001,"title":"Tarte aux poireaux","vegetarian":true,"vegan":false}',
      'updated_at': 1,
    });
    await v4.close();

    final v5 = await databaseFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 5,
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 5) {
            await AppDatabase.upgradeToV5(db);
          }
        },
      ),
    );

    final info = await v5.rawQuery('PRAGMA table_info(user_recipes)');
    final columns = info.map((row) => row['name'] as String).toSet();
    expect(
      columns,
      containsAll([
        'source_type',
        'source_url',
        'source_external_id',
        'source_author',
        'video_path',
      ]),
    );

    final rows = await v5.query(
      'user_recipes',
      where: 'id = ?',
      whereArgs: [insertedId],
    );
    expect(rows, hasLength(1));
    expect(rows.first['title'], 'Tarte aux poireaux');
    expect(rows.first['source_type'], isNull);
    expect(rows.first['source_url'], isNull);
    expect(rows.first['video_path'], isNull);

    await v5.insert('user_recipes', {
      'title': 'Recette Instagram',
      'detail_json': '{"id":-500002,"title":"Recette Instagram"}',
      'updated_at': 2,
      'vegetarian': 1,
      'vegan': 0,
      'source_type': 'instagram',
      'source_url': 'https://www.instagram.com/reel/ABC123/',
      'source_external_id': 'ABC123',
      'video_path': '/tmp/reel.mp4',
    });

    final dup = await v5.query(
      'user_recipes',
      where: 'source_type = ? AND source_url = ?',
      whereArgs: [
        'instagram',
        'https://www.instagram.com/reel/ABC123/',
      ],
    );
    expect(dup, hasLength(1));
    expect(dup.first['source_external_id'], 'ABC123');

    await v5.close();
    await dir.delete(recursive: true);
  });
}
