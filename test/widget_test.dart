import 'package:flutter_test/flutter_test.dart';
import 'package:oilapp/data/favorites_service.dart';
import 'package:oilapp/models/favorite.dart';
import 'package:oilapp/models/fuel.dart';
import 'package:oilapp/models/station.dart';

void main() {
  test(
    'Station.fromApi convierte comas decimales y descarta precios vacíos',
    () {
      final s = Station.fromApi({
        'IDEESS': '4375',
        'Rótulo': 'Nº 10.935',
        'Dirección': 'AVENIDA CASTILLA LA MANCHA, 26',
        'Latitud': '39,211417',
        'Longitud (WGS84)': '-1,539167',
        'Precio Gasoleo A': '1,849',
        'Precio Gasolina 95 E5': '',
      })!;

      expect(s.lat, 39.211417);
      expect(s.lon, -1.539167);
      expect(s.prices, {'Gasoleo A': 1.849});
      expect(Station.fromJson(s.toJson()).prices, s.prices);
    },
  );

  test('Station.fromApi descarta estaciones sin coordenadas', () {
    expect(Station.fromApi({'IDEESS': '1', 'Latitud': ''}), isNull);
  });

  test('dropBetween avisa solo de bajadas de 0,5 céntimos o más', () {
    expect(dropBetween(1.500, 1.480), closeTo(0.02, 1e-9));
    expect(dropBetween(1.500, 1.495), isNotNull);
    expect(dropBetween(1.500, 1.498), isNull);
    expect(dropBetween(1.500, 1.520), isNull);
    expect(dropBetween(null, 1.4), isNull);
    expect(dropBetween(1.5, null), isNull);
  });

  test('defaultFuel prefiere el elegido si la estación lo vende', () {
    final s = Station.fromApi({
      'IDEESS': '1',
      'Latitud': '40,0',
      'Longitud (WGS84)': '-3,0',
      'Precio Gasoleo A': '1,5',
      'Precio Gasolina 98 E5': '1,7',
    })!;
    expect(
      FavoritesService.defaultFuel(s, FuelType.gasolina98),
      FuelType.gasolina98,
    );
    // Gasolina 95 no la vende: cae al primer combustible principal que sí.
    expect(
      FavoritesService.defaultFuel(s, FuelType.gasolina95),
      FuelType.gasolina98,
    );
    expect(FavoritesService.defaultFuel(s, null), FuelType.gasolina98);
  });
}
