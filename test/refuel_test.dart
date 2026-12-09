import 'package:flutter_test/flutter_test.dart';
import 'package:oilapp/data/refuel_stats.dart';
import 'package:oilapp/models/fuel.dart';
import 'package:oilapp/models/refuel.dart';
import 'package:oilapp/screens/refuel_form_screen.dart' show parseNumber;

Refuel r(
  String station,
  DateTime date,
  double liters,
  double price, {
  int? km,
}) => Refuel(
  stationId: station,
  stationName: 'Est $station',
  fuel: FuelType.gasolina95,
  liters: liters,
  amount: liters * price,
  pricePerLiter: price,
  date: date,
  odometerKm: km,
);

void main() {
  test('parseNumber acepta coma y punto', () {
    expect(parseNumber('1,619'), 1.619);
    expect(parseNumber(' 40.5 '), 40.5);
    expect(parseNumber('abc'), isNull);
  });

  test('RefuelStats vacío', () {
    final s = RefuelStats.of(const []);
    expect(s.count, 0);
    expect(s.avgPrice, 0);
    expect(s.consumption, isNull);
  });

  test('RefuelStats agrega totales, meses y estaciones', () {
    final s = RefuelStats.of([
      r('A', DateTime(2026, 1, 10), 40, 1.5),
      r('A', DateTime(2026, 1, 25), 20, 1.6),
      r('B', DateTime(2026, 3, 2), 30, 1.4),
    ]);
    expect(s.count, 3);
    expect(s.totalLiters, 90);
    expect(s.totalAmount, closeTo(60 + 32 + 42, 1e-9));
    expect(s.avgPrice, closeTo(134 / 90, 1e-9));
    expect(s.months.map((m) => m.month.month), [1, 3]);
    expect(s.months.first.count, 2);
    expect(s.stations.first.name, 'Est A');
    expect(s.stations.first.count, 2);
    expect(s.cheapest!.pricePerLiter, 1.4);
    expect(s.priciest!.pricePerLiter, 1.6);
  });

  test('consumo: no cuenta los litros del primer repostaje con km', () {
    final c = consumptionLPer100([
      r('A', DateTime(2026, 1, 1), 40, 1.5, km: 10000),
      r('A', DateTime(2026, 1, 15), 30, 1.5, km: 10500),
      r('A', DateTime(2026, 2, 1), 35, 1.5, km: 11000),
    ]);
    // (30 + 35) l en 1000 km = 6,5 l/100 km
    expect(c, closeTo(6.5, 1e-9));
  });

  test('consumo: null con menos de dos kilometrajes o sin avance', () {
    expect(
      consumptionLPer100([r('A', DateTime(2026, 1, 1), 40, 1.5, km: 1)]),
      isNull,
    );
    expect(
      consumptionLPer100([
        r('A', DateTime(2026, 1, 1), 40, 1.5, km: 500),
        r('A', DateTime(2026, 1, 2), 40, 1.5, km: 500),
      ]),
      isNull,
    );
  });

  test('CSV con coma decimal, comillas escapadas y orden cronológico', () {
    final csv = refuelsToCsv([
      r('B', DateTime(2026, 3, 2), 30, 1.4),
      Refuel(
        stationId: 'A',
        stationName: 'Est "A"',
        fuel: FuelType.gasoleoA,
        liters: 10,
        amount: 15.5,
        pricePerLiter: 1.55,
        date: DateTime(2026, 1, 5),
        odometerKm: 1234,
        notes: 'a;b',
      ),
    ]);
    final lines = csv.trim().split('\n');
    expect(lines.length, 3);
    expect(
      lines[1],
      '2026-01-05;"Est ""A""";"Gasóleo A";10,00;15,50;1,550;1234;"a;b"',
    );
    expect(lines[2], startsWith('2026-03-02;'));
  });
}
