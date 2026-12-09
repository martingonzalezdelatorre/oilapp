import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../data/refuels_service.dart';
import '../models/fuel.dart';
import '../models/refuel.dart';
import '../models/station.dart';

enum _Field { liters, amount, price }

/// Número con [decimals] decimales y coma decimal, como se muestra en la app.
String _fmt(double v, int decimals) =>
    v.toStringAsFixed(decimals).replaceAll('.', ',');

/// Interpreta un número escrito con coma o punto decimal.
double? parseNumber(String text) =>
    double.tryParse(text.trim().replaceAll(',', '.'));

/// Alta y edición de un repostaje. Basta con rellenar dos de los tres datos
/// (litros, importe, precio por litro): el tercero se calcula solo.
class RefuelFormScreen extends StatefulWidget {
  const RefuelFormScreen({
    super.key,
    required this.service,
    required this.stationId,
    required this.stationName,
    required this.initialFuel,
    this.station,
    this.existing,
  });

  final RefuelsService service;
  final String stationId;
  final String stationName;
  final FuelType initialFuel;

  /// Estación donde se reposta: de ella sale el precio actual de cada
  /// combustible. Sin ella (o al editar) el precio no se rellena solo.
  final Station? station;
  final Refuel? existing;

  @override
  State<RefuelFormScreen> createState() => _RefuelFormScreenState();
}

class _RefuelFormScreenState extends State<RefuelFormScreen> {
  final _liters = TextEditingController();
  final _amount = TextEditingController();
  final _price = TextEditingController();
  final _km = TextEditingController();
  final _notes = TextEditingController();

  /// Los dos últimos campos que ha escrito el usuario; el otro se calcula.
  final _order = <_Field>[];

  late FuelType _fuel = widget.initialFuel;
  late DateTime _date = widget.existing?.date ?? DateTime.now();
  String? _pickedPhoto; // foto nueva, aún fuera de la carpeta de la app
  bool _removePhoto = false;
  String? _error;
  bool _saving = false;

  Refuel? get _existing => widget.existing;

  @override
  void initState() {
    super.initState();
    final r = _existing;
    if (r != null) {
      _fuel = r.fuel;
      _liters.text = _fmt(r.liters, 2);
      _amount.text = _fmt(r.amount, 2);
      _price.text = _fmt(r.pricePerLiter, 3);
      _km.text = r.odometerKm?.toString() ?? '';
      _notes.text = r.notes;
      _order.addAll([_Field.liters, _Field.amount]);
    } else {
      _applyTodayPrice();
    }
  }

  /// Combustibles ofrecidos: los que la estación vende (más el elegido, por si
  /// dejó de venderlo). Sin estación, todos.
  List<FuelType> get _fuelOptions {
    final s = widget.station;
    if (s == null) return FuelType.values;
    return [
      for (final f in FuelType.values)
        if (f == _fuel || f.priceAt(s) != null) f,
    ];
  }

  /// Precio actual del combustible elegido en la estación, si lo vende.
  double? get _todayPrice =>
      widget.station == null ? null : _fuel.priceAt(widget.station!);

  /// Pone en «Precio por litro» el precio de hoy del combustible elegido y
  /// recalcula el campo que dependa de él. Si la estación no lo vende, vacía
  /// el precio para no dejar el de otro combustible.
  void _applyTodayPrice() {
    final price = _todayPrice;
    if (widget.station == null) return;
    if (price == null) {
      _price.text = '';
      _order.remove(_Field.price);
      return;
    }
    _price.text = _fmt(price, 3);
    _order
      ..remove(_Field.price)
      ..add(_Field.price);
    if (_order.length > 2) _order.removeAt(0);
    _recalculate();
  }

  @override
  void dispose() {
    for (final c in [_liters, _amount, _price, _km, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _controller(_Field f) => switch (f) {
    _Field.liters => _liters,
    _Field.amount => _amount,
    _Field.price => _price,
  };

  double? _value(_Field f) {
    final v = parseNumber(_controller(f).text);
    return v != null && v > 0 ? v : null;
  }

  void _onEdited(_Field f) {
    _order
      ..remove(f)
      ..add(f);
    if (_order.length > 2) _order.removeAt(0);
    setState(() => _error = null);
    _recalculate();
  }

  void _recalculate() {
    if (_order.length < 2) return;
    final target = _Field.values.firstWhere((f) => !_order.contains(f));
    final l = _value(_Field.liters);
    final a = _value(_Field.amount);
    final p = _value(_Field.price);
    final text = switch (target) {
      _Field.liters => a != null && p != null ? _fmt(a / p, 2) : '',
      _Field.amount => l != null && p != null ? _fmt(l * p, 2) : '',
      _Field.price => a != null && l != null ? _fmt(a / l, 3) : '',
    };
    _controller(target).text = text;
  }

  bool _isAuto(_Field f) => _order.length >= 2 && !_order.contains(f);

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.isAfter(now) ? now : _date,
      firstDate: DateTime(2000),
      lastDate: now,
    );
    if (picked == null) return;
    setState(
      () => _date = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _date.hour,
        _date.minute,
      ),
    );
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 85,
      );
      if (file == null || !mounted) return;
      setState(() {
        _pickedPhoto = file.path;
        _removePhoto = false;
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            source == ImageSource.camera
                ? 'No se pudo abrir la cámara.'
                : 'No se pudo abrir la galería.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _photoSheet() {
    final hasPhoto =
        _pickedPhoto != null || (_existing?.photoPath != null && !_removePhoto);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Hacer foto'),
              onTap: () {
                Navigator.pop(ctx);
                _pickPhoto(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Elegir de la galería'),
              onTap: () {
                Navigator.pop(ctx);
                _pickPhoto(ImageSource.gallery);
              },
            ),
            if (hasPhoto)
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded),
                title: const Text('Quitar foto'),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() {
                    _pickedPhoto = null;
                    _removePhoto = true;
                  });
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _save() async {
    final l = _value(_Field.liters);
    final a = _value(_Field.amount);
    final p = _value(_Field.price);
    String? error;
    if (l == null || a == null || p == null) {
      error = 'Indica al menos dos de estos datos: litros, importe y precio.';
    } else if (l < 0.1 || l > 300) {
      error = 'Los litros deben estar entre 0,1 y 300.';
    } else if (a < 0.1 || a > 2000) {
      error = 'El importe debe estar entre 0,10 € y 2.000 €.';
    } else if (p < 0.3 || p > 5) {
      error = 'El precio por litro debe estar entre 0,300 y 5,000 €.';
    }
    final kmText = _km.text.trim();
    final km = kmText.isEmpty ? null : int.tryParse(kmText);
    if (error == null && kmText.isNotEmpty && (km == null || km < 0)) {
      error = 'Los kilómetros deben ser un número entero.';
    }
    if (error != null) {
      setState(() => _error = error);
      return;
    }

    setState(() => _saving = true);
    final old = _existing;
    final refuel = Refuel(
      id: old?.id,
      stationId: widget.stationId,
      stationName: widget.stationName,
      fuel: _fuel,
      liters: l!,
      amount: a!,
      pricePerLiter: p!,
      date: _date,
      photoPath: old?.photoPath,
      odometerKm: km,
      notes: _notes.text.trim(),
    );
    try {
      if (old == null) {
        await widget.service.add(refuel, pickedPhoto: _pickedPhoto);
      } else {
        await widget.service.update(
          refuel,
          pickedPhoto: _pickedPhoto,
          removePhoto: _removePhoto,
        );
      }
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'No se pudo guardar el repostaje. Inténtalo de nuevo.';
      });
    }
  }

  Widget _numberField({
    required _Field field,
    required String label,
    required String suffix,
    String? helper,
  }) {
    final auto = _isAuto(field);
    return TextField(
      controller: _controller(field),
      onChanged: (_) => _onEdited(field),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
      decoration: InputDecoration(
        labelText: label,
        suffixText: suffix,
        helperText: auto ? 'Calculado automáticamente' : helper,
        filled: auto,
        border: const OutlineInputBorder(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dateText =
        '${_date.day.toString().padLeft(2, '0')}/'
        '${_date.month.toString().padLeft(2, '0')}/${_date.year}';
    final photoFile =
        _pickedPhoto ??
        (_removePhoto || _existing == null
            ? null
            : widget.service.photoFile(_existing!));

    return Scaffold(
      appBar: AppBar(
        title: Text(_existing == null ? 'Nuevo repostaje' : 'Editar repostaje'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                Icon(Icons.local_gas_station_rounded, color: scheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.stationName,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<FuelType>(
              initialValue: _fuel,
              decoration: const InputDecoration(
                labelText: 'Combustible',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final f in _fuelOptions)
                  DropdownMenuItem(
                    value: f,
                    child: Row(
                      children: [
                        Icon(f.icon, size: 18, color: f.color),
                        const SizedBox(width: 8),
                        Text(f.label),
                      ],
                    ),
                  ),
              ],
              onChanged: (f) => setState(() {
                _fuel = f ?? _fuel;
                // Al editar un repostaje ya hecho se respeta el precio pagado.
                if (_existing == null) _applyTodayPrice();
              }),
            ),
            const SizedBox(height: 16),
            Text(
              'Rellena dos datos y se calcula el tercero.',
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            _numberField(field: _Field.liters, label: 'Litros', suffix: 'l'),
            const SizedBox(height: 12),
            _numberField(field: _Field.amount, label: 'Importe', suffix: '€'),
            const SizedBox(height: 12),
            _numberField(
              field: _Field.price,
              label: 'Precio por litro',
              suffix: '€/l',
              helper: widget.station == null
                  ? null
                  : _todayPrice == null
                  ? 'Esta estación no tiene precio de ${_fuel.label}'
                  : 'Hoy en esta estación: ${formatPrice(_todayPrice!)} €/l',
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              shape: RoundedRectangleBorder(
                side: BorderSide(color: scheme.outline),
                borderRadius: BorderRadius.circular(4),
              ),
              leading: const Icon(Icons.event_rounded),
              title: const Text('Fecha'),
              trailing: Text(
                dateText,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              onTap: _pickDate,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _km,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Kilómetros del coche (opcional)',
                helperText: 'Permite calcular tu consumo en l/100 km',
                suffixText: 'km',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notes,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Notas (opcional)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            InkWell(
              onTap: _photoSheet,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  border: Border.all(color: scheme.outline),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    if (photoFile != null)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.file(
                          File(photoFile),
                          width: 64,
                          height: 64,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const SizedBox(
                            width: 64,
                            height: 64,
                            child: Icon(Icons.broken_image_outlined),
                          ),
                        ),
                      )
                    else
                      Icon(
                        Icons.add_a_photo_outlined,
                        size: 32,
                        color: scheme.primary,
                      ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        photoFile == null
                            ? 'Añadir foto del surtidor (opcional)'
                            : 'Cambiar o quitar la foto',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: TextStyle(color: scheme.error)),
            ],
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _saving ? null : _save,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              child: _saving
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    )
                  : const Text('Guardar repostaje'),
            ),
          ],
        ),
      ),
    );
  }
}
