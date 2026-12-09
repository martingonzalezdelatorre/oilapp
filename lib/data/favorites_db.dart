import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/favorite.dart';
import '../models/fuel.dart';

/// Favoritos del usuario. Vive en su propio archivo porque `StationDb` se
/// borra entero en cada actualización de precios.
class FavoritesDb {
  Database? _db;

  Future<Database> get _database async => _db ??= await _open();

  Future<Database> _open() async => openDatabase(
    p.join(await getDatabasesPath(), 'favorites.db'),
    version: 1,
    onCreate: (db, _) => db.execute('''
      CREATE TABLE favorites (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        fuel TEXT NOT NULL,
        alert INTEGER NOT NULL DEFAULT 0,
        baseline REAL,
        added_at TEXT NOT NULL
      )'''),
  );

  Future<List<Favorite>> all() async {
    final db = await _database;
    final rows = await db.query('favorites', orderBy: 'added_at DESC');
    return [
      for (final r in rows)
        Favorite(
          id: r['id'] as String,
          name: r['name'] as String,
          fuel: FuelType.values.firstWhere(
            (f) => f.name == r['fuel'],
            orElse: () => FuelType.gasolina95,
          ),
          alert: (r['alert'] as int) == 1,
          baseline: (r['baseline'] as num?)?.toDouble(),
        ),
    ];
  }

  Future<void> upsert(Favorite f) async {
    final db = await _database;
    await db.insert('favorites', {
      'id': f.id,
      'name': f.name,
      'fuel': f.fuel.name,
      'alert': f.alert ? 1 : 0,
      'baseline': f.baseline,
      'added_at': DateTime.now().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
    await db.update(
      'favorites',
      {
        'name': f.name,
        'fuel': f.fuel.name,
        'alert': f.alert ? 1 : 0,
        'baseline': f.baseline,
      },
      where: 'id = ?',
      whereArgs: [f.id],
    );
  }

  Future<void> remove(String id) async {
    final db = await _database;
    await db.delete('favorites', where: 'id = ?', whereArgs: [id]);
  }
}
