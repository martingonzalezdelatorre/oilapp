import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

/// Un lugar elegido por el usuario (dirección, ciudad…) o su ubicación actual.
class Place {
  const Place({
    required this.label,
    required this.point,
    this.subtitle = '',
    this.isCurrentLocation = false,
  });

  final String label;
  final String subtitle;
  final LatLng point;
  final bool isCurrentLocation;
}

/// Busca direcciones y lugares con Photon (geocodificador público sobre
/// datos de OpenStreetMap, sin clave).
class GeocodingService {
  // Rectángulo aproximado de España (incluye Canarias y Baleares).
  static const _spainBbox = '-18.5,27.4,4.8,43.9';

  Future<List<Place>> search(String query, {LatLng? near}) async {
    final text = query.trim();
    if (text.length < 3) return const [];
    final url = Uri.https('photon.komoot.io', '/api/', {
      'q': text,
      'limit': '6',
      'bbox': _spainBbox,
      if (near != null) ...{
        'lat': '${near.latitude}',
        'lon': '${near.longitude}',
      },
    });
    // Photon bloquea (403) el User-Agent por defecto de Dart.
    final response = await http
        .get(url, headers: const {'User-Agent': 'OilApp/1.0 (Flutter)'})
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) {
      throw http.ClientException('HTTP ${response.statusCode}', url);
    }
    final data =
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    final places = <Place>[];
    for (final raw in data['features'] as List<dynamic>? ?? const []) {
      final feature = raw as Map<String, dynamic>;
      final coords =
          (feature['geometry'] as Map<String, dynamic>)['coordinates']
              as List<dynamic>;
      final props = feature['properties'] as Map<String, dynamic>;
      String? text(String key) {
        final v = (props[key] as String?)?.trim();
        return v == null || v.isEmpty ? null : v;
      }

      final street = text('street');
      final number = text('housenumber');
      final streetLine = street == null
          ? null
          : number == null
          ? street
          : '$street, $number';
      final name = text('name') ?? streetLine;
      if (name == null) continue;
      final subtitle = <String>{
        if (streetLine != null && streetLine != name) streetLine,
        ?text('city') ?? text('district'),
        ?text('state'),
      }.join(', ');
      places.add(
        Place(
          label: name,
          subtitle: subtitle,
          point: LatLng(
            (coords[1] as num).toDouble(),
            (coords[0] as num).toDouble(),
          ),
        ),
      );
    }
    return places;
  }
}
