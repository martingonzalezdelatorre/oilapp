import 'package:flutter/foundation.dart';

import 'secrets.dart';

/// Clave de MapTiler: `--dart-define=MAPTILER_KEY=xxxx` o, si no se pasa,
/// la de `secrets.dart` (ignorado por git).
const _maptilerKey = String.fromEnvironment(
  'MAPTILER_KEY',
  defaultValue: Secrets.maptiler,
);

/// Clave de OpenRouteService, inyectada con `--dart-define=ORS_KEY=xxxx`.
const orsKey = String.fromEnvironment('ORS_KEY', defaultValue: Secrets.ors);

bool get hasOrsKey => orsKey.isNotEmpty;

bool get hasMaptilerKey => _maptilerKey.isNotEmpty;

/// Plantilla de teselas raster XYZ del estilo "streets" de MapTiler.
String get tileUrlTemplate =>
    'https://api.maptiler.com/maps/streets-v2/256/{z}/{x}/{y}.png'
    '?key=$_maptilerKey';

void warnIfMaptilerKeyMissing() {
  if (kDebugMode && !hasMaptilerKey) {
    debugPrint(
      '⚠️ MAPTILER_KEY vacía: el mapa no cargará teselas. '
      'Rellena lib/data/secrets.dart',
    );
  }
  if (kDebugMode && !hasOrsKey) {
    debugPrint(
      '⚠️ ORS_KEY vacía: no se podrán calcular rutas. '
      'Rellena lib/data/secrets.dart',
    );
  }
}
