import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

enum MapsApp { apple, google, waze }

/// Abre la navegación hasta [lat],[lon] en [app].
/// Si se indica [origin] la ruta sale de ahí; si no, de la ubicación actual.
/// Devuelve `true` si alguna opción se pudo abrir.
Future<bool> openNavigation(
  double lat,
  double lon, {
  LatLng? origin,
  MapsApp app = MapsApp.google,
}) async {
  final dest = '$lat,$lon';
  final from = origin == null ? null : '${origin.latitude},${origin.longitude}';
  final options = <Uri>[
    if (app == MapsApp.apple)
      Uri.parse(
        'https://maps.apple.com/?${from == null ? '' : 'saddr=$from&'}'
        'daddr=$dest&dirflg=d',
      ),
    if (app == MapsApp.waze) ...[
      Uri.parse('waze://?ll=$dest&navigate=yes'),
      Uri.parse('https://waze.com/ul?ll=$dest&navigate=yes'),
    ],
    if (app == MapsApp.google) ...[
      if (Platform.isIOS)
        Uri.parse(
          'comgooglemaps://?${from == null ? '' : 'saddr=$from&'}'
          'daddr=$dest&directionsmode=driving',
        ),
      if (Platform.isAndroid && from == null)
        Uri.parse('google.navigation:q=$dest&mode=d'),
      Uri.parse(
        'https://www.google.com/maps/dir/?api=1'
        '${from == null ? '' : '&origin=$from'}&destination=$dest'
        '&travelmode=driving${from == null ? '&dir_action=navigate' : ''}',
      ),
    ],
  ];
  for (final uri in options) {
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        return true;
      }
    } catch (_) {}
  }
  return false;
}

/// Deja elegir entre Apple Maps (solo iOS), Google Maps y Waze (Waze no admite
/// origen: siempre sale de la ubicación actual). Avisa si no se pudo abrir.
Future<void> chooseAndNavigate(
  BuildContext context,
  double lat,
  double lon, {
  LatLng? origin,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final app = await showModalBottomSheet<MapsApp>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Abrir con',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            if (Platform.isIOS)
              const _AppOption(
                app: MapsApp.apple,
                name: 'Apple Maps',
                icon: Icons.map_rounded,
                color: Color(0xFF34C759),
              ),
            const _AppOption(
              app: MapsApp.google,
              name: 'Google Maps',
              icon: Icons.location_on_rounded,
              color: Color(0xFF4285F4),
            ),
            const _AppOption(
              app: MapsApp.waze,
              name: 'Waze',
              icon: Icons.sentiment_satisfied_alt_rounded,
              color: Color(0xFF33CCFF),
            ),
          ],
        ),
      ),
    ),
  );
  if (app == null) return;
  final opened = await openNavigation(lat, lon, origin: origin, app: app);
  if (!opened) {
    messenger.showSnackBar(
      const SnackBar(
        content: Text('No se pudo abrir ninguna app de mapas.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

class _AppOption extends StatelessWidget {
  const _AppOption({
    required this.app,
    required this.name,
    required this.icon,
    required this.color,
  });

  final MapsApp app;
  final String name;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.pop(context, app),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: Colors.white),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    name,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
