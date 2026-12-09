import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import 'map_config.dart';

class RouteStep {
  const RouteStep({
    required this.instruction,
    required this.distanceM,
    required this.icon,
  });

  final String instruction;
  final double distanceM;
  final IconData icon;
}

class RouteInfo {
  const RouteInfo({
    required this.points,
    required this.distanceM,
    required this.durationS,
    required this.steps,
  });

  final List<LatLng> points;
  final double distanceM;
  final double durationS;
  final List<RouteStep> steps;
}

/// Calcula rutas en coche con OpenRouteService (clave `ORS_KEY`).
class RouteService {
  Future<RouteInfo> drive(LatLng from, LatLng to) async {
    if (!hasOrsKey) throw StateError('Falta ORS_KEY');
    final url = Uri.https(
      'api.openrouteservice.org',
      '/v2/directions/driving-car/geojson',
    );
    final response = await http
        .post(
          url,
          headers: {
            'Authorization': orsKey,
            'Content-Type': 'application/json; charset=utf-8',
          },
          body: jsonEncode({
            'coordinates': [
              [from.longitude, from.latitude],
              [to.longitude, to.latitude],
            ],
            'language': 'es',
            'instructions': true,
          }),
        )
        .timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) {
      throw http.ClientException('HTTP ${response.statusCode}', url);
    }
    final data =
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    final features = data['features'] as List<dynamic>?;
    if (features == null || features.isEmpty) throw StateError('Sin ruta');
    final feature = features.first as Map<String, dynamic>;
    final props = feature['properties'] as Map<String, dynamic>;
    final summary = props['summary'] as Map<String, dynamic>;
    final coords =
        (feature['geometry'] as Map<String, dynamic>)['coordinates']
            as List<dynamic>;
    final steps = <RouteStep>[];
    for (final seg in props['segments'] as List<dynamic>) {
      for (final raw
          in (seg as Map<String, dynamic>)['steps'] as List<dynamic>) {
        final step = raw as Map<String, dynamic>;
        steps.add(
          RouteStep(
            instruction: step['instruction'] as String? ?? '',
            distanceM: (step['distance'] as num).toDouble(),
            icon: _icon(step['type'] as int? ?? 6),
          ),
        );
      }
    }
    return RouteInfo(
      points: [
        for (final c in coords)
          LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()),
      ],
      distanceM: (summary['distance'] as num).toDouble(),
      durationS: (summary['duration'] as num).toDouble(),
      steps: steps,
    );
  }
}

/// Icono para el tipo de maniobra de OpenRouteService.
IconData _icon(int type) => switch (type) {
  0 => Icons.turn_left_rounded,
  1 => Icons.turn_right_rounded,
  2 => Icons.turn_sharp_left_rounded,
  3 => Icons.turn_sharp_right_rounded,
  4 => Icons.turn_slight_left_rounded,
  5 => Icons.turn_slight_right_rounded,
  7 || 8 => Icons.roundabout_right_rounded,
  9 => Icons.u_turn_left_rounded,
  10 => Icons.flag_rounded,
  11 => Icons.navigation_rounded,
  12 => Icons.turn_slight_left_rounded,
  13 => Icons.turn_slight_right_rounded,
  _ => Icons.straight_rounded,
};

String formatDistance(double meters) => meters < 1000
    ? '${(meters / 10).round() * 10} m'
    : '${(meters / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';

String formatDuration(double seconds) {
  final minutes = (seconds / 60).round().clamp(1, 100000);
  if (minutes < 60) return '$minutes min';
  final h = minutes ~/ 60;
  final m = minutes % 60;
  return m == 0 ? '$h h' : '$h h $m min';
}
