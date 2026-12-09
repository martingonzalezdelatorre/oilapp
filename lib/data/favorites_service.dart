import 'package:flutter/foundation.dart';

import '../models/favorite.dart';
import '../models/fuel.dart';
import '../models/station.dart';
import 'favorites_db.dart';
import 'station_repository.dart';

/// Favoritos y avisos de bajada de precio. Los avisos se evalúan cada vez que
/// se actualizan los precios con la app abierta.
class FavoritesService extends ChangeNotifier {
  FavoritesService(this._repo, {FavoritesDb? db}) : _db = db ?? FavoritesDb();

  final StationRepository _repo;
  final FavoritesDb _db;

  List<Favorite> _items = const [];
  List<PriceDrop> _drops = const [];

  List<Favorite> get items => _items;

  /// Bajadas detectadas en la última comprobación.
  List<PriceDrop> get drops => _drops;

  Future<void> load() async {
    _items = await _db.all();
    notifyListeners();
  }

  Favorite? byId(String id) {
    for (final f in _items) {
      if (f.id == id) return f;
    }
    return null;
  }

  bool isFavorite(String id) => byId(id) != null;

  /// Combustible por defecto para una estación: el que el usuario tiene
  /// elegido en el mapa si la estación lo vende, si no el primero que venda.
  static FuelType defaultFuel(Station s, FuelType? preferred) {
    if (preferred != null && preferred.priceAt(s) != null) return preferred;
    for (final f in [...FuelType.primary, ...FuelType.values]) {
      if (f.priceAt(s) != null) return f;
    }
    return FuelType.gasolina95;
  }

  Future<void> toggle(Station s, {FuelType? preferred}) async {
    if (isFavorite(s.id)) {
      await _db.remove(s.id);
    } else {
      final fuel = defaultFuel(s, preferred);
      await _db.upsert(
        Favorite(
          id: s.id,
          name: s.name.isEmpty ? 'Gasolinera' : s.name,
          fuel: fuel,
          baseline: fuel.priceAt(s),
        ),
      );
    }
    await load();
  }

  Future<void> setAlert(Station s, bool enabled) async {
    final f = byId(s.id);
    if (f == null) return;
    await _db.upsert(
      f.copyWith(alert: enabled, baseline: f.fuel.priceAt(s) ?? f.baseline),
    );
    await load();
  }

  Future<void> setFuel(Favorite f, FuelType fuel, Station? s) async {
    // El precio de referencia pertenece al combustible anterior: se reinicia.
    await _db.upsert(
      Favorite(
        id: f.id,
        name: f.name,
        fuel: fuel,
        alert: f.alert,
        baseline: s == null ? null : fuel.priceAt(s),
      ),
    );
    await load();
  }

  Future<void> remove(String id) async {
    await _db.remove(id);
    await load();
  }

  /// Estaciones actuales de los favoritos, por id. Falta la que haya
  /// desaparecido del servicio.
  Future<Map<String, Station>> stations() async {
    final found = await _repo.byIds([for (final f in _items) f.id]);
    return {for (final s in found) s.id: s};
  }

  /// Compara el precio actual de cada favorita con aviso activado contra el
  /// último visto. Devuelve las que han bajado y deja el precio actual como
  /// nueva referencia (también si ha subido, para avisar de la siguiente bajada).
  Future<List<PriceDrop>> checkDrops() async {
    final alerting = [
      for (final f in _items)
        if (f.alert) f,
    ];
    if (alerting.isEmpty) {
      _drops = const [];
      return _drops;
    }
    final current = {
      for (final s in await _repo.byIds([for (final f in alerting) f.id]))
        s.id: s,
    };
    final drops = <PriceDrop>[];
    for (final f in alerting) {
      final station = current[f.id];
      final price = station == null ? null : f.fuel.priceAt(station);
      if (price == null) continue;
      final drop = dropBetween(f.baseline, price);
      if (drop != null) {
        drops.add(PriceDrop(favorite: f, from: f.baseline!, to: price));
      }
      if (price != f.baseline) await _db.upsert(f.copyWith(baseline: price));
    }
    _drops = drops;
    await load();
    return drops;
  }
}
