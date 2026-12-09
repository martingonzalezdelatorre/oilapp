import 'dart:convert';
import 'dart:math' as math;

import 'package:latlong2/latlong.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/station.dart';

class StationDb {
  Database? _db;

  Future<Database> get _database async => _db ??= await _open();

  Future<String> get _path async =>
      p.join(await getDatabasesPath(), 'stations.db');

  Future<Database> _open() async => openDatabase(
    await _path,
    version: 1,
    onCreate: (db, _) async {
      await db.execute('''
            CREATE TABLE stations (
              id TEXT PRIMARY KEY,
              lat REAL NOT NULL,
              lon REAL NOT NULL,
              data TEXT NOT NULL
            )''');
      await db.execute('CREATE INDEX idx_stations_pos ON stations (lat, lon)');
      await db.execute(
        'CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
      );
    },
  );

  /// Borra la base de datos actual y la vuelve a crear con [stations].
  /// Si algo falla a mitad, no queda fecha de actualización y la próxima
  /// apertura vuelve a descargar los datos.
  Future<void> replaceAll(List<Station> stations) async {
    await _db?.close();
    _db = null;
    await deleteDatabase(await _path);

    final db = await _database;
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (final s in stations) {
        batch.insert('stations', {
          'id': s.id,
          'lat': s.lat,
          'lon': s.lon,
          'data': s.encode(),
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      batch.insert('meta', {
        'key': 'updated_at',
        'value': DateTime.now().toIso8601String(),
      });
      await batch.commit(noResult: true);
    });
  }

  Future<DateTime?> lastUpdate() async {
    final db = await _database;
    final rows = await db.query(
      'meta',
      where: 'key = ?',
      whereArgs: ['updated_at'],
    );
    return rows.isEmpty
        ? null
        : DateTime.tryParse(rows.first['value'] as String);
  }

  /// Estaciones dentro de [radiusKm] del punto, ordenadas por distancia.
  Future<List<Station>> nearby(
    double lat,
    double lon, {
    double radiusKm = 10,
    int limit = 300,
  }) async {
    final db = await _database;
    final dLat = radiusKm / 111.0;
    final dLon = radiusKm / (111.0 * math.cos(lat * math.pi / 180));
    final rows = await db.query(
      'stations',
      columns: ['data'],
      where: 'lat BETWEEN ? AND ? AND lon BETWEEN ? AND ?',
      whereArgs: [lat - dLat, lat + dLat, lon - dLon, lon + dLon],
    );
    final withDistance =
        [
            for (final row in rows)
              Station.fromJson(
                jsonDecode(row['data'] as String) as Map<String, dynamic>,
              ),
          ].map((s) => (s, distanceKm(lat, lon, s.lat, s.lon))).toList()
          ..sort((a, b) => a.$2.compareTo(b.$2));
    return [
      for (final (s, d) in withDistance)
        if (d <= radiusKm) s,
    ].take(limit).toList();
  }

  /// Estaciones con los ids dados (las que ya no existen se omiten).
  Future<List<Station>> byIds(List<String> ids) async {
    if (ids.isEmpty) return const [];
    final db = await _database;
    final out = <Station>[];
    const chunk = 500; // SQLite admite como mucho 999 parámetros
    for (var i = 0; i < ids.length; i += chunk) {
      final part = ids.skip(i).take(chunk).toList();
      final rows = await db.query(
        'stations',
        columns: ['data'],
        where: 'id IN (${List.filled(part.length, '?').join(',')})',
        whereArgs: part,
      );
      for (final row in rows) {
        out.add(
          Station.fromJson(
            jsonDecode(row['data'] as String) as Map<String, dynamic>,
          ),
        );
      }
    }
    return out;
  }

  /// Estaciones a menos de [corridorKm] de la ruta, en el orden en que se
  /// encuentran al recorrerla. Solo se decodifican las que quedan dentro.
  Future<List<Station>> alongRoute(
    List<LatLng> route, {
    double corridorKm = 1.5,
  }) async {
    if (route.isEmpty) return const [];
    final samples = _resample(route, corridorKm / 3);

    var south = 90.0, north = -90.0, west = 180.0, east = -180.0;
    for (final p in samples) {
      south = math.min(south, p.latitude);
      north = math.max(north, p.latitude);
      west = math.min(west, p.longitude);
      east = math.max(east, p.longitude);
    }
    final midLat = (south + north) / 2;
    final kmPerLat = 111.0;
    final kmPerLon = 111.0 * math.cos(midLat * math.pi / 180);
    final dLat = corridorKm / kmPerLat;
    final dLon = corridorKm / kmPerLon;

    // Rejilla de celdas del tamaño del pasillo: cada estación solo se compara
    // con las muestras de su celda y las ocho vecinas.
    final grid = <(int, int), List<int>>{};
    for (var i = 0; i < samples.length; i++) {
      final key = (
        (samples[i].latitude / dLat).floor(),
        (samples[i].longitude / dLon).floor(),
      );
      (grid[key] ??= []).add(i);
    }

    final db = await _database;
    final rows = await db.query(
      'stations',
      columns: ['id', 'lat', 'lon'],
      where: 'lat BETWEEN ? AND ? AND lon BETWEEN ? AND ?',
      whereArgs: [south - dLat, north + dLat, west - dLon, east + dLon],
    );

    final limit2 = corridorKm * corridorKm;
    final hits = <(String, int)>[]; // id, índice de la muestra más cercana
    for (final row in rows) {
      final lat = (row['lat'] as num).toDouble();
      final lon = (row['lon'] as num).toDouble();
      final cy = (lat / dLat).floor();
      final cx = (lon / dLon).floor();
      var best = limit2;
      int? bestIndex;
      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          for (final i in grid[(cy + dy, cx + dx)] ?? const <int>[]) {
            final y = (lat - samples[i].latitude) * kmPerLat;
            final x = (lon - samples[i].longitude) * kmPerLon;
            final d2 = x * x + y * y;
            if (d2 <= best) {
              best = d2;
              bestIndex = i;
            }
          }
        }
      }
      if (bestIndex != null) hits.add((row['id'] as String, bestIndex));
    }
    hits.sort((a, b) => a.$2.compareTo(b.$2));

    final byId = <String, Station>{};
    const chunk = 500; // SQLite admite como mucho 999 parámetros
    for (var i = 0; i < hits.length; i += chunk) {
      final ids = [for (final h in hits.skip(i).take(chunk)) h.$1];
      final found = await db.query(
        'stations',
        columns: ['id', 'data'],
        where: 'id IN (${List.filled(ids.length, '?').join(',')})',
        whereArgs: ids,
      );
      for (final row in found) {
        byId[row['id'] as String] = Station.fromJson(
          jsonDecode(row['data'] as String) as Map<String, dynamic>,
        );
      }
    }
    return [for (final (id, _) in hits) ?byId[id]];
  }

  /// Estaciones dentro del rectángulo dado, las más cercanas a su centro primero.
  /// Se ordena con las columnas de posición y solo se decodifican las [limit]
  /// elegidas.
  Future<List<Station>> inBounds({
    required double south,
    required double west,
    required double north,
    required double east,
    int limit = 300,
  }) async {
    final db = await _database;
    final rows = await db.query(
      'stations',
      columns: ['lat', 'lon', 'data'],
      where: 'lat BETWEEN ? AND ? AND lon BETWEEN ? AND ?',
      whereArgs: [south, north, west, east],
    );
    final cLat = (south + north) / 2;
    final cLon = (west + east) / 2;
    final sorted = [
      for (final row in rows)
        (
          row,
          distanceKm(
            cLat,
            cLon,
            (row['lat'] as num).toDouble(),
            (row['lon'] as num).toDouble(),
          ),
        ),
    ]..sort((a, b) => a.$2.compareTo(b.$2));
    return [
      for (final (row, _) in sorted.take(limit))
        Station.fromJson(
          jsonDecode(row['data'] as String) as Map<String, dynamic>,
        ),
    ];
  }
}

/// Puntos de [route] separados como mucho [stepKm] entre sí, interpolando los
/// tramos largos (p. ej. autovías) para no dejar huecos.
List<LatLng> _resample(List<LatLng> route, double stepKm) {
  final out = <LatLng>[route.first];
  for (var i = 1; i < route.length; i++) {
    final a = route[i - 1];
    final b = route[i];
    final d = distanceKm(a.latitude, a.longitude, b.latitude, b.longitude);
    final n = (d / stepKm).ceil();
    for (var k = 1; k <= n; k++) {
      final t = k / n;
      out.add(
        LatLng(
          a.latitude + (b.latitude - a.latitude) * t,
          a.longitude + (b.longitude - a.longitude) * t,
        ),
      );
    }
  }
  return out;
}

double distanceKm(double lat1, double lon1, double lat2, double lon2) {
  const r = 6371.0;
  double rad(double d) => d * math.pi / 180;
  final a =
      math.pow(math.sin(rad(lat2 - lat1) / 2), 2) +
      math.cos(rad(lat1)) *
          math.cos(rad(lat2)) *
          math.pow(math.sin(rad(lon2 - lon1) / 2), 2);
  return 2 * r * math.asin(math.sqrt(a));
}
