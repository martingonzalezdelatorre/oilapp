import '../models/refuel.dart';

class MonthStat {
  const MonthStat(this.month, this.amount, this.liters, this.count);

  /// Primer día del mes.
  final DateTime month;
  final double amount;
  final double liters;
  final int count;

  /// Precio medio pagado por litro ese mes.
  double get avgPrice => liters == 0 ? 0 : amount / liters;
}

class StationStat {
  const StationStat(this.name, this.count, this.amount, this.liters);

  final String name;
  final int count;
  final double amount;
  final double liters;

  double get avgPrice => liters == 0 ? 0 : amount / liters;
}

class RefuelStats {
  const RefuelStats({
    required this.count,
    required this.totalAmount,
    required this.totalLiters,
    required this.months,
    required this.stations,
    required this.cheapest,
    required this.priciest,
    this.consumption,
  });

  final int count;
  final double totalAmount;
  final double totalLiters;

  /// Meses con repostajes, del más antiguo al más reciente.
  final List<MonthStat> months;

  /// Estaciones ordenadas por número de repostajes (y luego por gasto).
  final List<StationStat> stations;

  /// Repostajes con el precio por litro más bajo y más alto pagados.
  final Refuel? cheapest;
  final Refuel? priciest;

  /// Consumo medio estimado en l/100 km, o null si no hay datos suficientes.
  final double? consumption;

  double get avgPrice => totalLiters == 0 ? 0 : totalAmount / totalLiters;
  double get avgAmount => count == 0 ? 0 : totalAmount / count;

  static RefuelStats of(List<Refuel> refuels) {
    if (refuels.isEmpty) {
      return const RefuelStats(
        count: 0,
        totalAmount: 0,
        totalLiters: 0,
        months: [],
        stations: [],
        cheapest: null,
        priciest: null,
      );
    }

    var amount = 0.0, liters = 0.0;
    final byMonth = <DateTime, (double, double, int)>{};
    final byStation = <String, (String, int, double, double)>{};
    Refuel? cheapest, priciest;
    for (final r in refuels) {
      amount += r.amount;
      liters += r.liters;
      final m = DateTime(r.date.year, r.date.month);
      final cur = byMonth[m] ?? (0.0, 0.0, 0);
      byMonth[m] = (cur.$1 + r.amount, cur.$2 + r.liters, cur.$3 + 1);
      final s = byStation[r.stationId] ?? (r.stationName, 0, 0.0, 0.0);
      byStation[r.stationId] = (
        s.$1,
        s.$2 + 1,
        s.$3 + r.amount,
        s.$4 + r.liters,
      );
      if (cheapest == null || r.pricePerLiter < cheapest.pricePerLiter) {
        cheapest = r;
      }
      if (priciest == null || r.pricePerLiter > priciest.pricePerLiter) {
        priciest = r;
      }
    }

    final months = [
      for (final e in byMonth.entries)
        MonthStat(e.key, e.value.$1, e.value.$2, e.value.$3),
    ]..sort((a, b) => a.month.compareTo(b.month));

    final stations =
        [for (final s in byStation.values) StationStat(s.$1, s.$2, s.$3, s.$4)]
          ..sort((a, b) {
            final c = b.count.compareTo(a.count);
            return c != 0 ? c : b.amount.compareTo(a.amount);
          });

    return RefuelStats(
      count: refuels.length,
      totalAmount: amount,
      totalLiters: liters,
      months: months,
      stations: stations,
      cheapest: cheapest,
      priciest: priciest,
      consumption: consumptionLPer100(refuels),
    );
  }
}

/// Consumo medio en l/100 km a partir de los repostajes con kilometraje.
///
/// Supone que cada repostaje llena el depósito: los litros de uno reponen lo
/// gastado desde el anterior. Por eso el primero con kilometraje solo sirve de
/// punto de partida y sus litros no se cuentan. Devuelve null si hay menos de
/// dos repostajes con kilometraje o no avanzan los kilómetros.
double? consumptionLPer100(List<Refuel> refuels) {
  final withKm =
      [
        for (final r in refuels)
          if (r.odometerKm != null) r,
      ]..sort((a, b) {
        final c = a.odometerKm!.compareTo(b.odometerKm!);
        return c != 0 ? c : a.date.compareTo(b.date);
      });
  if (withKm.length < 2) return null;
  final km = withKm.last.odometerKm! - withKm.first.odometerKm!;
  if (km <= 0) return null;
  final liters = withKm.skip(1).fold<double>(0, (s, r) => s + r.liters);
  return liters / km * 100;
}

/// Exporta los repostajes a CSV (separador `;`, coma decimal, para Excel en español).
String refuelsToCsv(List<Refuel> refuels) {
  String num(double v, int d) => v.toStringAsFixed(d).replaceAll('.', ',');
  String text(String s) => '"${s.replaceAll('"', '""')}"';
  final sorted = [...refuels]..sort((a, b) => a.date.compareTo(b.date));
  final b = StringBuffer(
    'Fecha;Estación;Combustible;Litros;Importe (€);Precio (€/l);Kilómetros;Notas\n',
  );
  for (final r in sorted) {
    final d = r.date;
    b.writeln(
      [
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}',
        text(r.stationName),
        text(r.fuel.label),
        num(r.liters, 2),
        num(r.amount, 2),
        num(r.pricePerLiter, 3),
        r.odometerKm?.toString() ?? '',
        text(r.notes),
      ].join(';'),
    );
  }
  return b.toString();
}
