import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/fuel.dart';
import '../models/refuel.dart';

/// Diario de repostajes. Vive en su propio archivo: `stations.db` se borra en
/// cada actualización de precios.
class RefuelsDb {
  Database? _db;

  Future<Database> get _database async => _db ??= await _open();

  Future<Database> _open() async => openDatabase(
    p.join(await getDatabasesPath(), 'refuels.db'),
    version: 1,
    onCreate: (db, _) async {
      await db.execute('''
        CREATE TABLE refuels (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          station_id TEXT NOT NULL,
          station_name TEXT NOT NULL,
          fuel TEXT NOT NULL,
          liters REAL NOT NULL,
          amount REAL NOT NULL,
          price_per_liter REAL NOT NULL,
          date TEXT NOT NULL,
          photo_path TEXT,
          odometer_km INTEGER,
          notes TEXT NOT NULL DEFAULT ''
        )''');
      await db.execute('CREATE INDEX idx_refuels_date ON refuels (date)');
    },
  );

  Future<List<Refuel>> all() async {
    final db = await _database;
    final rows = await db.query('refuels', orderBy: 'date DESC, id DESC');
    return [for (final r in rows) _fromRow(r)];
  }

  Future<int> insert(Refuel r) async {
    final db = await _database;
    return db.insert('refuels', _toRow(r));
  }

  Future<void> update(Refuel r) async {
    final db = await _database;
    await db.update('refuels', _toRow(r), where: 'id = ?', whereArgs: [r.id]);
  }

  Future<void> delete(int id) async {
    final db = await _database;
    await db.delete('refuels', where: 'id = ?', whereArgs: [id]);
  }

  Map<String, Object?> _toRow(Refuel r) => {
    'station_id': r.stationId,
    'station_name': r.stationName,
    'fuel': r.fuel.name,
    'liters': r.liters,
    'amount': r.amount,
    'price_per_liter': r.pricePerLiter,
    'date': r.date.toIso8601String(),
    'photo_path': r.photoPath,
    'odometer_km': r.odometerKm,
    'notes': r.notes,
  };

  Refuel _fromRow(Map<String, Object?> r) => Refuel(
    id: r['id'] as int,
    stationId: r['station_id'] as String,
    stationName: r['station_name'] as String,
    fuel: FuelType.values.firstWhere(
      (f) => f.name == r['fuel'],
      orElse: () => FuelType.gasolina95,
    ),
    liters: (r['liters'] as num).toDouble(),
    amount: (r['amount'] as num).toDouble(),
    pricePerLiter: (r['price_per_liter'] as num).toDouble(),
    date: DateTime.parse(r['date'] as String),
    photoPath: r['photo_path'] as String?,
    odometerKm: r['odometer_km'] as int?,
    notes: (r['notes'] as String?) ?? '',
  );
}
