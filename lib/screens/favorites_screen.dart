import 'package:flutter/material.dart';

import '../data/favorites_service.dart';
import '../models/favorite.dart';
import '../models/fuel.dart';
import '../models/station.dart';

/// Lista de gasolineras favoritas con su precio actual y el aviso de bajada.
/// Al tocar una se devuelve la [Station] para que el mapa la muestre.
class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key, required this.service});

  final FavoritesService service;

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  Map<String, Station> _stations = const {};
  bool _loaded = false;

  FavoritesService get _service => widget.service;

  @override
  void initState() {
    super.initState();
    _service.addListener(_reload);
    _reload();
  }

  @override
  void dispose() {
    _service.removeListener(_reload);
    super.dispose();
  }

  Future<void> _reload() async {
    final stations = await _service.stations();
    if (!mounted) return;
    setState(() {
      _stations = stations;
      _loaded = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final items = _service.items;
    return Scaffold(
      appBar: AppBar(title: const Text('Mis favoritas')),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : items.isEmpty
          ? const _Empty()
          : ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                final f = items[i];
                final s = _stations[f.id];
                PriceDrop? drop;
                for (final d in _service.drops) {
                  if (d.favorite.id == f.id) drop = d;
                }
                return Dismissible(
                  key: ValueKey(f.id),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 24),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Icon(Icons.delete_outline_rounded),
                  ),
                  onDismissed: (_) => _service.remove(f.id),
                  child: _FavoriteCard(
                    favorite: f,
                    station: s,
                    drop: drop,
                    onTap: s == null ? null : () => Navigator.pop(context, s),
                    onAlert: (on) =>
                        s == null ? null : _service.setAlert(s, on),
                    onFuel: (fuel) => _service.setFuel(f, fuel, s),
                  ),
                );
              },
            ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.star_border_rounded, size: 56, color: scheme.primary),
            const SizedBox(height: 12),
            const Text(
              'Aún no tienes favoritas',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              'Toca una gasolinera en el mapa y pulsa la estrella para '
              'guardarla. Podrás activar un aviso para saber cuándo baja de '
              'precio.',
              textAlign: TextAlign.center,
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class _FavoriteCard extends StatelessWidget {
  const _FavoriteCard({
    required this.favorite,
    required this.station,
    required this.drop,
    required this.onTap,
    required this.onAlert,
    required this.onFuel,
  });

  final Favorite favorite;
  final Station? station;
  final PriceDrop? drop;
  final VoidCallback? onTap;
  final ValueChanged<bool> onAlert;
  final ValueChanged<FuelType> onFuel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final s = station;
    final price = s == null ? null : favorite.fuel.priceAt(s);
    final subtitle = s == null
        ? 'Ya no aparece en el servicio de precios'
        : [s.address, s.municipality].where((e) => e.isNotEmpty).join(' · ');
    // Combustibles que vende la estación (más el elegido, por si dejó de venderlo).
    final fuels = [
      for (final f in FuelType.values)
        if (f == favorite.fuel || (s != null && f.priceAt(s) != null)) f,
    ];

    return Material(
      color: scheme.surfaceContainerHighest.withValues(alpha: .5),
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          favorite.name,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: TextStyle(
                            fontSize: 13,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 8, top: 2),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          price == null ? '—' : '${formatPrice(price)} €/l',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        if (drop case final d?)
                          Text(
                            '▼ ${formatPrice(d.amount)} €',
                            style: const TextStyle(
                              color: Color(0xFF2E9E4F),
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: DropdownButton<FuelType>(
                      value: favorite.fuel,
                      underline: const SizedBox.shrink(),
                      isDense: true,
                      isExpanded: true,
                      items: [
                        for (final f in fuels)
                          DropdownMenuItem(
                            value: f,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(f.icon, size: 16, color: f.color),
                                const SizedBox(width: 6),
                                Text(f.label),
                              ],
                            ),
                          ),
                      ],
                      onChanged: (f) {
                        if (f != null) onFuel(f);
                      },
                    ),
                  ),
                  const Icon(Icons.notifications_active_outlined, size: 18),
                  const SizedBox(width: 4),
                  Text(
                    'Avisarme',
                    style: TextStyle(fontSize: 13, color: scheme.onSurface),
                  ),
                  Switch(
                    value: favorite.alert,
                    onChanged: s == null ? null : onAlert,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
