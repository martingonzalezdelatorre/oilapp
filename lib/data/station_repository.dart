import 'package:latlong2/latlong.dart';

import '../models/station.dart';
import 'station_api.dart';
import 'station_db.dart';

class StationRepository {
  StationRepository({StationApi? api, StationDb? db})
    : _api = api ?? StationApi(),
      _db = db ?? StationDb();

  final StationApi _api;
  final StationDb _db;

  static const _maxAge = Duration(hours: 6);

  /// Descarga y guarda los datos si no hay copia local o está caducada.
  /// Si la descarga falla pero hay copia local, se sigue usando esa copia.
  /// Devuelve `true` si se actualizaron datos.
  Future<bool> refreshIfNeeded() async {
    final last = await _db.lastUpdate();
    final stale = last == null || DateTime.now().difference(last) > _maxAge;
    if (!stale) return false;
    try {
      await refresh();
      return true;
    } catch (_) {
      if (last == null) rethrow;
      return false;
    }
  }

  /// Actualización manual: descarga primero y, solo si tiene éxito, borra la
  /// base de datos local y la graba de nuevo. Lanza si la descarga falla.
  Future<void> refresh() async => _db.replaceAll(await _api.fetchAll());

  Future<bool> hasLocalData() async => await _db.lastUpdate() != null;

  Future<DateTime?> lastUpdate() => _db.lastUpdate();

  Future<List<Station>> nearby(
    double lat,
    double lon, {
    double radiusKm = 10,
  }) => _db.nearby(lat, lon, radiusKm: radiusKm);

  Future<List<Station>> byIds(List<String> ids) => _db.byIds(ids);

  Future<List<Station>> alongRoute(List<LatLng> route) => _db.alongRoute(route);

  Future<List<Station>> inBounds({
    required double south,
    required double west,
    required double north,
    required double east,
  }) => _db.inBounds(south: south, west: west, north: north, east: east);
}
