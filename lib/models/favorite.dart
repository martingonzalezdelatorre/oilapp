import 'fuel.dart';

/// Gasolinera guardada por el usuario, con el combustible que le interesa y,
/// opcionalmente, un aviso de bajada de precio.
class Favorite {
  const Favorite({
    required this.id,
    required this.name,
    required this.fuel,
    this.alert = false,
    this.baseline,
  });

  final String id;

  /// Nombre guardado para mostrarlo aunque la estación desaparezca del servicio.
  final String name;
  final FuelType fuel;
  final bool alert;

  /// Último precio visto de [fuel]; las bajadas se miden contra él.
  final double? baseline;

  Favorite copyWith({FuelType? fuel, bool? alert, double? baseline}) =>
      Favorite(
        id: id,
        name: name,
        fuel: fuel ?? this.fuel,
        alert: alert ?? this.alert,
        baseline: baseline ?? this.baseline,
      );
}

/// Bajada de precio detectada en una favorita al actualizar los datos.
class PriceDrop {
  const PriceDrop({
    required this.favorite,
    required this.from,
    required this.to,
  });

  final Favorite favorite;
  final double from;
  final double to;

  double get amount => from - to;
}

/// Una bajada menor que esto (0,5 céntimos) se considera ruido.
const minDrop = 0.005;

/// Bajada entre [baseline] y [current], o null si no hay una que merezca aviso.
double? dropBetween(double? baseline, double? current) {
  if (baseline == null || current == null) return null;
  final d = baseline - current;
  return d >= minDrop - 1e-9 ? d : null;
}
