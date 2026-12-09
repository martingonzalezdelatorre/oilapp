import 'package:flutter/material.dart';

import '../data/favorites_service.dart';
import '../models/fuel.dart';
import '../models/station.dart';

Future<void> showStationPopup(
  BuildContext context, {
  required Station station,
  required FuelType? selected,
  double? distanceKm,
  required VoidCallback onDirections,
  required VoidCallback onRefuel,
  required FavoritesService favorites,
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Cerrar',
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (_, _, _) => _StationPopup(
      station: station,
      selected: selected,
      distanceKm: distanceKm,
      onDirections: onDirections,
      onRefuel: onRefuel,
      favorites: favorites,
    ),
    transitionBuilder: (_, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutBack,
      );
      return FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: Tween(begin: .88, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// Combustible conocido de una clave del servicio, para mostrar su icono.
/// Si el combustible agrupa varias claves (E5/E10, GNC/GNL) se conserva la
/// clave del servicio para no confundirlas.
String _name(String key) {
  final fuel = FuelType.fromApiKey(key);
  return fuel != null && fuel.apiKeys.length == 1 ? fuel.short : key;
}

class _StationPopup extends StatelessWidget {
  const _StationPopup({
    required this.station,
    required this.selected,
    required this.distanceKm,
    required this.onDirections,
    required this.onRefuel,
    required this.favorites,
  });

  final Station station;
  final FuelType? selected;
  final double? distanceKm;
  final VoidCallback onDirections;
  final VoidCallback onRefuel;
  final FavoritesService favorites;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final selectedPrice = selected?.priceAt(station);
    final others =
        station.prices.entries
            .where(
              (e) =>
                  selected == null ||
                  !selected!.apiKeys.contains(e.key) ||
                  e.value != selectedPrice,
            )
            .toList()
          ..sort((a, b) => a.key.compareTo(b.key));

    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Material(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(28),
              clipBehavior: Clip.antiAlias,
              elevation: 12,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListenableBuilder(
                    listenable: favorites,
                    builder: (context, _) => _Header(
                      station: station,
                      isFavorite: favorites.isFavorite(station.id),
                      onFavorite: () =>
                          favorites.toggle(station, preferred: selected),
                    ),
                  ),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (distanceKm != null)
                                _InfoChip(
                                  icon: Icons.near_me_rounded,
                                  text: '${distanceKm!.toStringAsFixed(1)} km',
                                ),
                              if (station.schedule.isNotEmpty)
                                _InfoChip(
                                  icon: Icons.schedule_rounded,
                                  text: station.schedule,
                                ),
                            ],
                          ),
                          if (selected != null && selectedPrice != null) ...[
                            const SizedBox(height: 16),
                            _HighlightPrice(
                              label: selected!.label,
                              price: selectedPrice,
                            ),
                          ],
                          if (others.isNotEmpty) ...[
                            const SizedBox(height: 16),
                            Text(
                              selected == null
                                  ? 'Precios'
                                  : 'Otros combustibles',
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final e in others)
                                  _PriceTile(
                                    fuel: FuelType.fromApiKey(e.key),
                                    label: _name(e.key),
                                    price: e.value,
                                  ),
                              ],
                            ),
                          ],
                          if (station.prices.isEmpty)
                            const Text('Sin precios disponibles'),
                          ListenableBuilder(
                            listenable: favorites,
                            builder: (context, _) {
                              final fav = favorites.byId(station.id);
                              if (fav == null) return const SizedBox.shrink();
                              return SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                value: fav.alert,
                                onChanged: (on) =>
                                    favorites.setAlert(station, on),
                                title: const Text('Avisarme si baja el precio'),
                                subtitle: Text(
                                  '${fav.fuel.label} · se comprueba al '
                                  'actualizar los precios',
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                    child: SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(context).pop();
                          onRefuel();
                        },
                        icon: const Icon(Icons.receipt_long_rounded),
                        label: const Text('Registrar repostaje'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () {
                          Navigator.of(context).pop();
                          onDirections();
                        },
                        icon: const Icon(Icons.directions_rounded),
                        label: const Text('Cómo llegar'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(52),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.station,
    required this.isFavorite,
    required this.onFavorite,
  });

  final Station station;
  final bool isFavorite;
  final VoidCallback onFavorite;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final subtitle = [
      station.address,
      '${station.postalCode} ${station.municipality}'.trim(),
    ].where((e) => e.isNotEmpty).join(' · ');
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 8, 20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(scheme.primary, Colors.white, .15)!,
            Color.lerp(scheme.primary, const Color(0xFF1D3F91), .35)!,
          ],
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              Icons.local_gas_station_rounded,
              color: scheme.primary,
              size: 28,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  station.name.isEmpty ? 'Gasolinera' : station.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onFavorite,
            icon: Icon(
              isFavorite ? Icons.star_rounded : Icons.star_border_rounded,
              color: isFavorite ? const Color(0xFFFFC83D) : Colors.white,
            ),
            tooltip: isFavorite
                ? 'Quitar de favoritas'
                : 'Guardar en favoritas',
          ),
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded, color: Colors.white),
            tooltip: 'Cerrar',
          ),
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: scheme.onPrimaryContainer),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: scheme.onPrimaryContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HighlightPrice extends StatelessWidget {
  const _HighlightPrice({required this.label, required this.price});

  final String label;
  final double price;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: scheme.onPrimaryContainer,
              ),
            ),
          ),
          Text(
            formatPrice(price),
            style: TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w900,
              color: scheme.onPrimaryContainer,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            '€/l',
            style: TextStyle(
              color: scheme.onPrimaryContainer,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _PriceTile extends StatelessWidget {
  const _PriceTile({
    required this.fuel,
    required this.label,
    required this.price,
  });

  final FuelType? fuel;
  final String label;
  final double price;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      constraints: const BoxConstraints(minWidth: 110),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: .6),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (fuel != null) ...[
                Icon(fuel!.icon, size: 14, color: fuel!.color),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            '${formatPrice(price)} €',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}
