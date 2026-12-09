import 'fuel.dart';

/// Un repostaje registrado por el usuario.
class Refuel {
  const Refuel({
    this.id,
    required this.stationId,
    required this.stationName,
    required this.fuel,
    required this.liters,
    required this.amount,
    required this.pricePerLiter,
    required this.date,
    this.photoPath,
    this.odometerKm,
    this.notes = '',
  });

  final int? id;
  final String stationId;

  /// Copia del nombre, para mostrarlo aunque la estación desaparezca.
  final String stationName;
  final FuelType fuel;
  final double liters;

  /// Importe total en €.
  final double amount;

  /// Precio pagado por litro, en €/l.
  final double pricePerLiter;
  final DateTime date;

  /// Ruta de la foto del surtidor dentro de la carpeta de la app.
  final String? photoPath;
  final int? odometerKm;
  final String notes;

  Refuel copyWith({int? id, String? photoPath, bool clearPhoto = false}) =>
      Refuel(
        id: id ?? this.id,
        stationId: stationId,
        stationName: stationName,
        fuel: fuel,
        liters: liters,
        amount: amount,
        pricePerLiter: pricePerLiter,
        date: date,
        photoPath: clearPhoto ? null : (photoPath ?? this.photoPath),
        odometerKm: odometerKm,
        notes: notes,
      );
}
