import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/favorites_service.dart';
import '../data/location_service.dart';
import '../data/map_config.dart';
import '../data/refuels_service.dart';
import '../data/navigation_launcher.dart';
import '../data/route_service.dart';
import '../data/station_db.dart' show distanceKm;
import '../data/station_repository.dart';
import '../models/fuel.dart';
import '../models/station.dart';
import '../widgets/fuel_bar.dart';
import '../widgets/loading_view.dart';
import '../widgets/price_marker.dart';
import '../widgets/route_card.dart';
import '../widgets/station_popup.dart';
import 'favorites_screen.dart';
import 'refuel_form_screen.dart';
import 'refuels_screen.dart';
import 'route_planner_screen.dart';

/// Desatura y aclara el mapa y le da un tinte azul pastel.
final _pastelBlue = () {
  const sat = .45; // 0 = gris, 1 = original
  const gain = .86;
  const lr = .2126, lg = .7152, lb = .0722;
  double m(double lum, bool diag) =>
      (lum * (1 - sat) + (diag ? sat : 0)) * gain;
  return ColorFilter.matrix([
    m(lr, true),
    m(lg, false),
    m(lb, false),
    0,
    28,
    m(lr, false),
    m(lg, true),
    m(lb, false),
    0,
    40,
    m(lr, false),
    m(lg, false),
    m(lb, true),
    0,
    62,
    0,
    0,
    0,
    1,
    0,
  ]);
}();

const _madrid = LatLng(40.4168, -3.7038);

/// Máximo de marcadores que se dibujan a la vez en una ruta.
const _maxMarkers = 400;

String _stationsLabel(int n) => switch (n) {
  0 => 'Sin gasolineras en la ruta',
  1 => '1 gasolinera en la ruta',
  _ => '$n gasolineras en la ruta',
};

/// Por debajo de este zoom el área visible es demasiado grande para listar.
const _minLoadZoom = 10.0;

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final _repo = StationRepository();
  late final _favorites = FavoritesService(_repo);
  final _refuels = RefuelsService();
  final _location = LocationService();
  final _map = MapController();
  final _routes = RouteService();

  LatLng? _user;
  List<Station> _stations = const [];
  FuelType? _fuel; // null = todos
  String? _message;
  String _loadingText = 'Cargando…';
  bool _ready = false;
  bool _failed = false;
  bool _updating = false;
  bool _routing = false;
  bool _locating = false;
  RouteInfo? _route;
  Station? _routeStation; // ruta hasta una gasolinera concreta
  PlannedTrip? _trip; // ruta entre dos lugares elegidos por el usuario
  List<Station> _routeStations = const []; // gasolineras a lo largo de _trip
  bool _zoomedOut = false;
  double _zoom = 6;
  Timer? _debounce;
  int _loadId = 0;

  @override
  void initState() {
    super.initState();
    _favorites.load();
    _refuels.load();
    _init();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _favorites.dispose();
    _refuels.dispose();
    super.dispose();
  }

  /// Al terminar de mover el mapa, recarga las gasolineras del área visible.
  void _onCameraChanged(MapCamera camera, bool hasGesture) {
    // Con ruta activa, las etiquetas se reparten según el zoom.
    if (_trip != null && (camera.zoom - _zoom).abs() >= 0.1) {
      setState(() => _zoom = camera.zoom);
    }
    if (!_ready) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), _loadVisible);
  }

  Future<void> _loadVisible() async {
    if (!mounted || !_ready) return;
    final camera = _map.camera;
    final id = ++_loadId;
    if (camera.zoom < _minLoadZoom) {
      if (_stations.isNotEmpty || !_zoomedOut) {
        setState(() {
          _stations = const [];
          _zoomedOut = true;
        });
      }
      return;
    }
    final b = camera.visibleBounds;
    final stations = await _repo.inBounds(
      south: b.south,
      west: b.west,
      north: b.north,
      east: b.east,
    );
    if (!mounted || id != _loadId) return;
    setState(() {
      _stations = stations;
      _zoomedOut = false;
    });
  }

  Future<void> _init() async {
    setState(() {
      _failed = false;
      _loadingText = 'Cargando…';
    });

    // Los datos locales se muestran de inmediato; la descarga va en segundo plano.
    final hadLocal = await _repo.hasLocalData();
    final refresh = _repo.refreshIfNeeded();
    if (!hadLocal) setState(() => _loadingText = 'Descargando gasolineras…');

    try {
      if (!hadLocal) await refresh;
    } catch (_) {
      setState(() {
        _failed = true;
        _loadingText = 'No se pudieron descargar los datos';
      });
      return;
    }

    setState(() => _loadingText = 'Buscando tu ubicación…');
    await _locate();
    await _loadNearby();
    setState(() => _ready = true);

    if (hadLocal) {
      try {
        if (await refresh) {
          await _loadVisible();
          await _checkAlerts();
        }
      } catch (_) {}
    }
  }

  Future<void> _locate() async {
    try {
      final p = await _location.current();
      _user = LatLng(p.latitude, p.longitude);
      _message = null;
    } on LocationException catch (e) {
      _message = switch (e.failure) {
        LocationFailure.serviceDisabled =>
          'Activa la ubicación del dispositivo.',
        LocationFailure.denied => 'Permiso de ubicación denegado.',
        LocationFailure.deniedForever =>
          'Permiso de ubicación denegado. Actívalo en los ajustes.',
      };
    } catch (_) {
      _message = 'No se pudo obtener tu ubicación.';
    }
  }

  Future<void> _loadNearby({bool recenter = true}) async {
    final center = _user ?? _madrid;
    final stations = await _repo.nearby(center.latitude, center.longitude);
    if (!mounted) return;
    setState(() => _stations = stations);
    if (recenter && (_ready || _user != null)) _map.move(center, 14);
  }

  /// Actualización manual: descarga, borra la base local y la graba de nuevo.
  Future<void> _update() async {
    if (_updating) return;
    setState(() => _updating = true);
    String message;
    try {
      await _repo.refresh();
      await _loadVisible();
      message = 'Datos actualizados';
      await _favorites.load();
      if (await _announceDrops()) message = '';
    } catch (_) {
      message = 'No se pudo actualizar. Revisa tu conexión.';
    }
    if (!mounted) return;
    setState(() => _updating = false);
    if (message.isNotEmpty) _snack(message);
  }

  /// Tras una actualización automática, avisa de las bajadas en favoritas.
  Future<void> _checkAlerts() async {
    await _favorites.load();
    await _announceDrops();
  }

  /// Comprueba las favoritas con aviso y, si alguna ha bajado, lo muestra.
  Future<bool> _announceDrops() async {
    final drops = await _favorites.checkDrops();
    if (drops.isEmpty || !mounted) return false;
    final first = drops.first;
    final text = drops.length == 1
        ? '${first.favorite.name}: ${first.favorite.fuel.short} baja a '
              '${formatPrice(first.to)} €/l (▼ ${formatPrice(first.amount)})'
        : '${drops.length} favoritas han bajado de precio';
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 8),
          action: SnackBarAction(label: 'Ver', onPressed: _openFavorites),
        ),
      );
    return true;
  }

  Future<void> _openFavorites() async {
    final station = await Navigator.of(context).push<Station>(
      MaterialPageRoute(builder: (_) => FavoritesScreen(service: _favorites)),
    );
    if (station == null || !mounted) return;
    _map.move(LatLng(station.lat, station.lon), 16);
    _showStation(station);
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  /// Abre la ruta en coche hasta [s] en la app de mapas elegida.
  Future<void> _startRoute(Station s) =>
      chooseAndNavigate(context, s.lat, s.lon, origin: _user);

  void _clearRoute() {
    final hadTrip = _trip != null;
    setState(() {
      _route = null;
      _routeStation = null;
      _trip = null;
      _routeStations = const [];
    });
    final user = _user;
    if (user != null) {
      _map.move(user, 14);
    } else if (hadTrip) {
      _loadVisible();
    }
  }

  /// Abre el planificador y, si el usuario elige origen y destino, dibuja la
  /// ruta y las gasolineras que hay a lo largo de ella.
  Future<void> _openPlanner() async {
    final trip = await Navigator.of(context).push<PlannedTrip>(
      MaterialPageRoute(
        builder: (_) => RoutePlannerScreen(
          user: _user,
          locate: () async {
            await _locate();
            return _user;
          },
        ),
      ),
    );
    if (trip == null || !mounted) return;
    await _planRoute(trip);
  }

  Future<void> _planRoute(PlannedTrip trip) async {
    setState(() => _routing = true);
    try {
      final route = await _routes.drive(
        trip.origin.point,
        trip.destination.point,
      );
      final stations = await _repo.alongRoute(route.points);
      if (!mounted) return;
      setState(() {
        _route = route;
        _routeStation = null;
        _trip = trip;
        _routeStations = stations;
      });
      _map.fitCamera(
        CameraFit.coordinates(
          coordinates: route.points,
          padding: const EdgeInsets.fromLTRB(48, 190, 48, 80),
          maxZoom: 17,
        ),
      );
    } catch (_) {
      if (mounted) _snack('No se pudo calcular la ruta. Revisa tu conexión.');
    } finally {
      if (mounted) setState(() => _routing = false);
    }
  }

  void _zoomBy(double delta) {
    final cam = _map.camera;
    _map.move(cam.center, (cam.zoom + delta).clamp(5, 19));
  }

  /// Pide la posición GPS actual y centra el mapa sobre ella.
  Future<void> _recenter() async {
    if (_locating) return;
    setState(() => _locating = true);
    await _locate();
    if (!mounted) return;
    final user = _user;
    if (user != null) {
      _map.move(user, 16);
      await _loadVisible();
    }
    if (!mounted) return;
    setState(() => _locating = false);
    if (user == null && _message != null) {
      final forever = _message!.contains('ajustes');
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(_message!),
            behavior: SnackBarBehavior.floating,
            action: forever
                ? SnackBarAction(
                    label: 'Ajustes',
                    onPressed: Geolocator.openAppSettings,
                  )
                : null,
          ),
        );
    }
  }

  Future<void> _openRefuels() => Navigator.of(
    context,
  ).push(MaterialPageRoute(builder: (_) => RefuelsScreen(service: _refuels)));

  /// Abre el formulario para anotar un repostaje en [s].
  Future<void> _logRefuel(Station s) async {
    final fuel = FavoritesService.defaultFuel(s, _fuel);
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => RefuelFormScreen(
          service: _refuels,
          stationId: s.id,
          stationName: s.name.isEmpty ? 'Gasolinera' : s.name,
          initialFuel: fuel,
          station: s,
        ),
      ),
    );
    if (saved != true || !mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Repostaje guardado'),
          behavior: SnackBarBehavior.floating,
          action: SnackBarAction(label: 'Ver', onPressed: _openRefuels),
        ),
      );
  }

  void _showStation(Station s) {
    final user = _user;
    showStationPopup(
      context,
      station: s,
      selected: _fuel,
      distanceKm: user == null
          ? null
          : distanceKm(user.latitude, user.longitude, s.lat, s.lon),
      onDirections: () => _startRoute(s),
      onRefuel: () => _logRefuel(s),
      favorites: _favorites,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Scaffold(
          body: _buildMap(context),
          bottomNavigationBar: FuelBar(
            selected: _fuel,
            onSelected: (f) => setState(() => _fuel = f),
          ),
          floatingActionButton: FloatingActionButton(
            onPressed: _locating ? null : _recenter,
            tooltip: 'Mi ubicación',
            child: _locating
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                : const Icon(Icons.my_location),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            ignoring: _ready && !_updating,
            child: AnimatedOpacity(
              opacity: _ready && !_updating ? 0 : 1,
              duration: const Duration(milliseconds: 400),
              child: Stack(
                children: [
                  LoadingView(
                    message: _updating
                        ? 'Actualizando datos de gasolineras'
                        : _loadingText,
                  ),
                  if (_failed)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 64,
                      child: Center(
                        child: FilledButton.tonal(
                          onPressed: _init,
                          child: const Text('Reintentar'),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Quita las etiquetas que se solaparían en pantalla al zoom actual,
  /// priorizando las más baratas (la lista llega ordenada de cara a barata).
  List<(Station, double)> _declutter(
    List<(Station, double)> items,
    double zoom,
  ) {
    const w = 82.0 + 6, h = 34.0 + 6; // tamaño de la etiqueta + margen
    const crs = Epsg3857();
    final kept = <(Station, double)>[];
    final boxes = <Offset>[];
    for (var i = items.length - 1; i >= 0; i--) {
      final item = items[i];
      final o = crs.latLngToOffset(LatLng(item.$1.lat, item.$1.lon), zoom);
      final overlaps = boxes.any(
        (b) => (b.dx - o.dx).abs() < w && (b.dy - o.dy).abs() < h,
      );
      if (overlaps) continue;
      boxes.add(o);
      kept.add(item);
    }
    return kept.reversed.toList(); // las más baratas se pintan encima
  }

  Widget _buildMap(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    final fuel = _fuel;
    final route = _route;
    final routeStation = _routeStation;
    final trip = _trip;
    final shown = trip == null ? _stations : _routeStations;
    final priced = [
      for (final s in shown)
        if (fuel != null)
          if (fuel.priceAt(s) case final p?) (s, p),
    ]..sort((a, b) => b.$2.compareTo(a.$2)); // las más baratas quedan encima
    // En rutas largas hay muchas gasolineras: se dibujan las más baratas.
    var pricedShown = priced.length > _maxMarkers
        ? priced.sublist(priced.length - _maxMarkers)
        : priced;
    if (trip != null) pricedShown = _declutter(pricedShown, _zoom);
    final prices = priced.map((e) => e.$2);
    final min = prices.isEmpty ? 0.0 : prices.reduce((a, b) => a < b ? a : b);
    final max = prices.isEmpty ? 0.0 : prices.reduce((a, b) => a > b ? a : b);

    return Stack(
      children: [
        FlutterMap(
          mapController: _map,
          options: MapOptions(
            initialCenter: _madrid,
            initialZoom: 6,
            minZoom: 5,
            maxZoom: 19,
            interactionOptions: InteractionOptions(
              flags: ~InteractiveFlag.rotate,
            ),
            onPositionChanged: _onCameraChanged,
          ),
          children: [
            if (hasMaptilerKey)
              TileLayer(
                urlTemplate: tileUrlTemplate,
                errorTileCallback: (tile, error, _) => debugPrint(
                  'Tesela MapTiler fallida (${tile.coordinates}): $error',
                ),
                tileBuilder: (context, tile, _) =>
                    ColorFiltered(colorFilter: _pastelBlue, child: tile),
                userAgentPackageName: 'com.iberiatechnology.gasolinerascerca',
              ),
            if (route != null)
              PolylineLayer(
                polylines: [
                  Polyline(
                    points: route.points,
                    strokeWidth: 6,
                    color: scheme.primary,
                    borderStrokeWidth: 2.5,
                    borderColor: Colors.white,
                    strokeCap: StrokeCap.round,
                    strokeJoin: StrokeJoin.round,
                  ),
                ],
              ),
            MarkerLayer(
              markers: [
                if (_user case final u?)
                  Marker(
                    point: u,
                    width: 24,
                    height: 24,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.blue,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                        boxShadow: const [
                          BoxShadow(blurRadius: 6, color: Colors.black38),
                        ],
                      ),
                    ),
                  ),
                if (trip != null) ...[
                  if (!trip.origin.isCurrentLocation)
                    Marker(
                      point: trip.origin.point,
                      width: 28,
                      height: 28,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: scheme.primary,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                          boxShadow: const [
                            BoxShadow(blurRadius: 6, color: Colors.black38),
                          ],
                        ),
                      ),
                    ),
                  Marker(
                    point: trip.destination.point,
                    width: 44,
                    height: 44,
                    alignment: Alignment.topCenter,
                    child: Icon(
                      Icons.location_on_rounded,
                      size: 44,
                      color: scheme.error,
                      shadows: const [
                        Shadow(blurRadius: 6, color: Colors.black45),
                      ],
                    ),
                  ),
                ],
                if (routeStation != null)
                  Marker(
                    point: LatLng(routeStation.lat, routeStation.lon),
                    width: 48,
                    height: 48,
                    child: StationPin(onTap: () => _showStation(routeStation)),
                  )
                else if (fuel == null)
                  for (final s in shown.take(_maxMarkers))
                    Marker(
                      point: LatLng(s.lat, s.lon),
                      width: 40,
                      height: 40,
                      child: StationPin(onTap: () => _showStation(s)),
                    )
                else
                  for (final (s, price) in pricedShown)
                    Marker(
                      point: LatLng(s.lat, s.lon),
                      width: 82,
                      height: 34,
                      child: PriceMarker(
                        price: price,
                        color: priceColor(price, min, max),
                        onTap: () => _showStation(s),
                      ),
                    ),
              ],
            ),
            RichAttributionWidget(
              showFlutterMapAttribution: false,
              alignment: AttributionAlignment.bottomLeft,
              attributions: [
                TextSourceAttribution(
                  '© MapTiler',
                  onTap: () => launchUrl(
                    Uri.parse('https://www.maptiler.com/copyright/'),
                    mode: LaunchMode.externalApplication,
                  ),
                ),
                TextSourceAttribution(
                  'openrouteservice.org',
                  onTap: () => launchUrl(
                    Uri.parse('https://openrouteservice.org/'),
                    mode: LaunchMode.externalApplication,
                  ),
                ),
                TextSourceAttribution(
                  '© OpenStreetMap contributors',
                  onTap: () => launchUrl(
                    Uri.parse('https://www.openstreetmap.org/copyright'),
                    mode: LaunchMode.externalApplication,
                  ),
                ),
              ],
            ),
          ],
        ),
        if (route == null)
          Positioned(
            left: 12,
            bottom: 36,
            child: FloatingActionButton.extended(
              heroTag: 'plan-route',
              onPressed: _routing ? null : _openPlanner,
              icon: const Icon(Icons.alt_route_rounded),
              label: const Text('Calcular ruta'),
            ),
          ),
        Positioned(
          right: 12,
          bottom: 96,
          child: _ZoomControls(
            onZoomIn: () => _zoomBy(1),
            onZoomOut: () => _zoomBy(-1),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (route != null && trip != null)
                  RouteCard(
                    title: trip.destination.label,
                    subtitle: _stationsLabel(shown.length),
                    destination: trip.destination.point,
                    origin: trip.origin.isCurrentLocation
                        ? null
                        : trip.origin.point,
                    route: route,
                    onClose: _clearRoute,
                  )
                else if (route != null && routeStation != null)
                  RouteCard(
                    title: routeStation.name.isEmpty
                        ? 'Gasolinera'
                        : routeStation.name,
                    destination: LatLng(routeStation.lat, routeStation.lon),
                    route: route,
                    onClose: _clearRoute,
                  )
                else
                  Row(
                    children: [
                      Flexible(
                        child: Material(
                          elevation: 3,
                          borderRadius: BorderRadius.circular(16),
                          color: scheme.surface,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (fuel == null)
                                  Icon(
                                    Icons.local_gas_station_rounded,
                                    color: scheme.primary,
                                  )
                                else
                                  FuelEmoji(fuel),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    _zoomedOut
                                        ? 'Acerca el mapa para ver gasolineras'
                                        : fuel == null
                                        ? 'Todos · ${_stations.length} gasolineras'
                                        : priced.isEmpty
                                        ? '${fuel.label} · sin resultados'
                                        : '${fuel.label} · desde ${formatPrice(min)} €/l',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Material(
                        elevation: 3,
                        shape: const CircleBorder(),
                        color: scheme.surface,
                        child: IconButton(
                          onPressed: _openRefuels,
                          tooltip: 'Mis repostajes',
                          icon: Icon(
                            Icons.receipt_long_rounded,
                            color: scheme.primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Material(
                        elevation: 3,
                        shape: const CircleBorder(),
                        color: scheme.surface,
                        child: IconButton(
                          onPressed: _openFavorites,
                          tooltip: 'Mis favoritas',
                          icon: Icon(Icons.star_rounded, color: scheme.primary),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Material(
                        elevation: 3,
                        shape: const CircleBorder(),
                        color: scheme.surface,
                        child: IconButton(
                          onPressed: _updating ? null : _update,
                          tooltip: 'Actualizar precios',
                          icon: _updating
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                  ),
                                )
                              : Icon(
                                  Icons.refresh_rounded,
                                  color: scheme.primary,
                                ),
                        ),
                      ),
                    ],
                  ),
                if (_routing) ...[
                  const SizedBox(height: 10),
                  const ClipRRect(
                    borderRadius: BorderRadius.all(Radius.circular(8)),
                    child: LinearProgressIndicator(minHeight: 5),
                  ),
                ],
                if (_message != null) ...[
                  const SizedBox(height: 8),
                  Material(
                    elevation: 2,
                    borderRadius: BorderRadius.circular(12),
                    color: scheme.errorContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        _message!,
                        style: TextStyle(color: scheme.onErrorContainer),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ZoomControls extends StatelessWidget {
  const _ZoomControls({required this.onZoomIn, required this.onZoomOut});

  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      elevation: 4,
      borderRadius: BorderRadius.circular(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            onPressed: onZoomIn,
            icon: const Icon(Icons.add_rounded),
            tooltip: 'Acercar',
          ),
          SizedBox(
            width: 28,
            child: Divider(height: 1, color: scheme.outlineVariant),
          ),
          IconButton(
            onPressed: onZoomOut,
            icon: const Icon(Icons.remove_rounded),
            tooltip: 'Alejar',
          ),
        ],
      ),
    );
  }
}
