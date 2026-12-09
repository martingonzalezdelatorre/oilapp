import 'dart:async';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../data/geocoding_service.dart';

class PlannedTrip {
  const PlannedTrip({required this.origin, required this.destination});

  final Place origin;
  final Place destination;
}

/// Pantalla para elegir origen (por defecto la ubicación actual, editable) y
/// destino. Devuelve un [PlannedTrip] al pulsar "Calcular ruta".
class RoutePlannerScreen extends StatefulWidget {
  const RoutePlannerScreen({
    super.key,
    required this.user,
    required this.locate,
  });

  final LatLng? user;

  /// Vuelve a pedir la ubicación actual (null si no se pudo obtener).
  final Future<LatLng?> Function() locate;

  @override
  State<RoutePlannerScreen> createState() => _RoutePlannerScreenState();
}

class _RoutePlannerScreenState extends State<RoutePlannerScreen> {
  static const _myLocation = 'Mi ubicación';

  final _geocoder = GeocodingService();
  final _originCtrl = TextEditingController();
  final _destCtrl = TextEditingController();
  final _originFocus = FocusNode();
  final _destFocus = FocusNode();

  Place? _origin;
  Place? _dest;
  bool _editingOrigin = false;
  List<Place> _suggestions = const [];
  bool _searching = false;
  bool _calculating = false;
  String? _error;
  Timer? _debounce;
  int _searchId = 0;

  @override
  void initState() {
    super.initState();
    final user = widget.user;
    if (user != null) _setOrigin(_currentPlace(user));
    _originFocus.addListener(_onFocus);
    _destFocus.addListener(_onFocus);
    if (user == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _originFocus.requestFocus();
      });
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _destFocus.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _originCtrl.dispose();
    _destCtrl.dispose();
    _originFocus.dispose();
    _destFocus.dispose();
    super.dispose();
  }

  Place _currentPlace(LatLng p) =>
      Place(label: _myLocation, point: p, isCurrentLocation: true);

  void _setOrigin(Place? place) {
    _origin = place;
    _originCtrl.text = place?.label ?? '';
  }

  void _onFocus() {
    if (!(_originFocus.hasFocus || _destFocus.hasFocus)) return;
    final editingOrigin = _originFocus.hasFocus;
    // Al entrar en el origen con "Mi ubicación" se selecciona para sobrescribir.
    if (editingOrigin && _origin?.isCurrentLocation == true) {
      _originCtrl.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _originCtrl.text.length,
      );
    }
    setState(() {
      _editingOrigin = editingOrigin;
      _suggestions = const [];
    });
    _scheduleSearch(editingOrigin ? _originCtrl.text : _destCtrl.text);
  }

  void _onChanged(String text, {required bool origin}) {
    setState(() {
      _error = null;
      if (origin) {
        _origin = null;
      } else {
        _dest = null;
      }
    });
    _scheduleSearch(text);
  }

  void _scheduleSearch(String text) {
    _debounce?.cancel();
    final id = ++_searchId;
    if (text.trim().length < 3 || text.trim() == _myLocation) {
      setState(() {
        _suggestions = const [];
        _searching = false;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 400), () async {
      if (!mounted) return;
      setState(() => _searching = true);
      try {
        final results = await _geocoder.search(text, near: widget.user);
        if (!mounted || id != _searchId) return;
        setState(() {
          _suggestions = results;
          _searching = false;
        });
      } catch (_) {
        if (!mounted || id != _searchId) return;
        setState(() {
          _suggestions = const [];
          _searching = false;
          _error = 'No se pudo buscar. Revisa tu conexión.';
        });
      }
    });
  }

  void _pick(Place place) {
    setState(() {
      _suggestions = const [];
      _error = null;
      if (_editingOrigin) {
        _setOrigin(place);
        _destFocus.requestFocus();
      } else {
        _dest = place;
        _destCtrl.text = place.label;
        FocusScope.of(context).unfocus();
      }
    });
  }

  Future<void> _useMyLocation() async {
    setState(() => _error = null);
    final p = await widget.locate();
    if (!mounted) return;
    if (p == null) {
      setState(() => _error = 'No se pudo obtener tu ubicación.');
      return;
    }
    setState(() {
      _suggestions = const [];
      _setOrigin(_currentPlace(p));
    });
  }

  void _swap() {
    final o = _origin, d = _dest;
    if (o == null && d == null) return;
    setState(() {
      _error = null;
      _suggestions = const [];
      _setOrigin(d);
      _dest = o;
      _destCtrl.text = o?.label ?? '';
    });
  }

  /// Si el usuario escribió algo sin elegir sugerencia, usa el primer resultado.
  Future<Place?> _resolve(Place? chosen, String text) async {
    if (chosen != null) return chosen;
    final results = await _geocoder.search(text, near: widget.user);
    return results.isEmpty ? null : results.first;
  }

  Future<void> _calculate() async {
    FocusScope.of(context).unfocus();
    if (_originCtrl.text.trim().isEmpty || _destCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Indica un origen y un destino.');
      return;
    }
    setState(() {
      _calculating = true;
      _error = null;
    });
    try {
      final origin = await _resolve(_origin, _originCtrl.text);
      final dest = await _resolve(_dest, _destCtrl.text);
      if (!mounted) return;
      if (origin == null || dest == null) {
        setState(() {
          _calculating = false;
          _error = origin == null
              ? 'No se encontró el origen.'
              : 'No se encontró el destino.';
        });
        return;
      }
      Navigator.of(context).pop(PlannedTrip(origin: origin, destination: dest));
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _calculating = false;
        _error = 'No se pudo buscar. Revisa tu conexión.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Calcular ruta')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                children: [
                  Column(
                    children: [
                      Icon(Icons.trip_origin_rounded, color: scheme.primary),
                      Container(
                        width: 2,
                        height: 28,
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        color: scheme.outlineVariant,
                      ),
                      Icon(Icons.location_on_rounded, color: scheme.error),
                    ],
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      children: [
                        TextField(
                          controller: _originCtrl,
                          focusNode: _originFocus,
                          textInputAction: TextInputAction.next,
                          onChanged: (t) => _onChanged(t, origin: true),
                          decoration: InputDecoration(
                            labelText: 'Origen',
                            isDense: true,
                            border: const OutlineInputBorder(),
                            suffixIcon: IconButton(
                              tooltip: 'Usar mi ubicación',
                              onPressed: _useMyLocation,
                              icon: Icon(
                                Icons.my_location,
                                color: _origin?.isCurrentLocation == true
                                    ? scheme.primary
                                    : null,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _destCtrl,
                          focusNode: _destFocus,
                          textInputAction: TextInputAction.search,
                          onChanged: (t) => _onChanged(t, origin: false),
                          onSubmitted: (_) {
                            if (_suggestions.isNotEmpty) {
                              _pick(_suggestions.first);
                            }
                          },
                          decoration: const InputDecoration(
                            labelText: 'Destino',
                            hintText: 'Ciudad, dirección o lugar',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Intercambiar',
                    onPressed: _swap,
                    icon: const Icon(Icons.swap_vert_rounded),
                  ),
                ],
              ),
            ),
            if (_searching) const LinearProgressIndicator(minHeight: 2),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text(_error!, style: TextStyle(color: scheme.error)),
              ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.only(top: 8),
                itemCount: _suggestions.length,
                itemBuilder: (_, i) {
                  final s = _suggestions[i];
                  return ListTile(
                    leading: const Icon(Icons.place_outlined),
                    title: Text(s.label),
                    subtitle: s.subtitle.isEmpty ? null : Text(s.subtitle),
                    onTap: () => _pick(s),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: FilledButton.icon(
                onPressed: _calculating ? null : _calculate,
                icon: _calculating
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      )
                    : const Icon(Icons.alt_route_rounded),
                label: const Text('Calcular ruta'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
