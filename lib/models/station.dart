import 'dart:convert';

class Station {
  const Station({
    required this.id,
    required this.name,
    required this.address,
    required this.locality,
    required this.municipality,
    required this.province,
    required this.postalCode,
    required this.schedule,
    required this.lat,
    required this.lon,
    required this.prices,
  });

  final String id;
  final String name;
  final String address;
  final String locality;
  final String municipality;
  final String province;
  final String postalCode;
  final String schedule;
  final double lat;
  final double lon;

  /// Nombre del combustible (p. ej. "Gasolina 95 E5") -> precio en €/l.
  final Map<String, double> prices;

  /// Convierte la respuesta del servicio, que usa coma decimal y textos vacíos.
  static Station? fromApi(Map<String, dynamic> json) {
    final lat = _num(json['Latitud']);
    final lon = _num(json['Longitud (WGS84)']);
    final id = json['IDEESS'] as String?;
    if (lat == null || lon == null || id == null) return null;

    final prices = <String, double>{};
    json.forEach((key, value) {
      if (key.startsWith('Precio ')) {
        final price = _num(value);
        if (price != null) prices[key.substring(7)] = price;
      }
    });

    String text(String key) => (json[key] as String? ?? '').trim();
    return Station(
      id: id,
      name: text('Rótulo'),
      address: text('Dirección'),
      locality: text('Localidad'),
      municipality: text('Municipio'),
      province: text('Provincia'),
      postalCode: text('C.P.'),
      schedule: text('Horario'),
      lat: lat,
      lon: lon,
      prices: prices,
    );
  }

  factory Station.fromJson(Map<String, dynamic> json) => Station(
    id: json['id'] as String,
    name: json['name'] as String,
    address: json['address'] as String,
    locality: json['locality'] as String,
    municipality: json['municipality'] as String,
    province: json['province'] as String,
    postalCode: json['postalCode'] as String,
    schedule: json['schedule'] as String,
    lat: (json['lat'] as num).toDouble(),
    lon: (json['lon'] as num).toDouble(),
    prices: (json['prices'] as Map<String, dynamic>).map(
      (k, v) => MapEntry(k, (v as num).toDouble()),
    ),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'address': address,
    'locality': locality,
    'municipality': municipality,
    'province': province,
    'postalCode': postalCode,
    'schedule': schedule,
    'lat': lat,
    'lon': lon,
    'prices': prices,
  };

  String encode() => jsonEncode(toJson());

  static double? _num(Object? value) {
    if (value is! String || value.isEmpty) return null;
    return double.tryParse(value.replaceAll(',', '.'));
  }
}
