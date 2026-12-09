import 'package:flutter/material.dart';

import 'station.dart';

/// Orden = orden de aparición en el selector.
enum FuelType {
  gasolina95(
    Icons.local_gas_station_rounded,
    Color(0xFF2E9E4F),
    'Gasolina 95',
    '95',
    'Gasolina sin plomo 95',
    ['Gasolina 95 E5', 'Gasolina 95 E10', 'Gasolina 95 E5 Premium'],
  ),
  gasolina98(
    Icons.local_gas_station_outlined,
    Color(0xFFC62828),
    'Gasolina 98',
    '98',
    'Gasolina sin plomo 98',
    ['Gasolina 98 E5', 'Gasolina 98 E10'],
  ),
  gasoleoA(
    Icons.oil_barrel_rounded,
    Color(0xFFEF8F00),
    'Gasóleo A',
    'Diésel',
    'Diésel de automoción',
    ['Gasoleo A'],
  ),
  gasoleoAPlus(
    Icons.oil_barrel_outlined,
    Color(0xFFB26A00),
    'Gasóleo A+ / Premium',
    'Diésel +',
    'Diésel premium',
    ['Gasoleo Premium'],
  ),
  gasoleoB(
    Icons.local_shipping_rounded,
    Color(0xFF6D4C41),
    'Gasóleo B',
    'Diésel B',
    'Diésel agrícola/profesional',
    ['Gasoleo B'],
  ),
  gasoleoC(
    Icons.agriculture_rounded,
    Color(0xFF8E24AA),
    'Gasóleo C',
    'Diésel C',
    'Calefacción',
    ['Gasoleo C'],
  ),
  glp(Icons.propane_tank_rounded, Color(0xFF1E64D6), 'GLP', 'GLP', 'Autogas', [
    'Gases licuados del petróleo',
  ]),
  gas(
    Icons.local_fire_department_rounded,
    Color(0xFF00897B),
    'GNC/GNL',
    'GNC/GNL',
    'Gas natural',
    ['Gas Natural Comprimido', 'Gas Natural Licuado'],
  ),
  electricidad(
    Icons.bolt_rounded,
    Color(0xFFF9A825),
    'Electricidad',
    'Carga',
    'Recarga eléctrica',
    ['Electricidad'],
  ),
  biocombustibles(
    Icons.eco_rounded,
    Color(0xFF558B2F),
    'Biocombustibles',
    'Bio',
    'Bioetanol / biodiésel',
    ['Bioetanol', 'Biodiesel'],
  );

  const FuelType(
    this.icon,
    this.color,
    this.label,
    this.short,
    this.description,
    this.apiKeys,
  );

  /// Icono y color que identifican al combustible en el selector, el modal y
  /// las tarjetas de precio.
  final IconData icon;
  final Color color;
  final String label;

  /// Nombre corto para la barra inferior.
  final String short;
  final String description;

  /// Claves del servicio que cubre este combustible.
  final List<String> apiKeys;

  /// Los que caben en la barra inferior; el resto salen en el modal.
  static const primary = [gasolina95, gasolina98, gasoleoA, gasoleoAPlus];

  /// Combustible al que pertenece una clave del servicio, si lo conocemos.
  static FuelType? fromApiKey(String key) => _byKey[key];

  static final _byKey = {
    for (final f in values)
      for (final k in f.apiKeys) k: f,
  };

  /// Precio más bajo de la estación para este combustible, o null si no lo vende.
  double? priceAt(Station s) {
    double? best;
    for (final key in apiKeys) {
      final p = s.prices[key];
      if (p != null && (best == null || p < best)) best = p;
    }
    return best;
  }
}

String formatPrice(double price) =>
    price.toStringAsFixed(3).replaceAll('.', ',');
