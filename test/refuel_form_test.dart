import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oilapp/data/refuels_service.dart';
import 'package:oilapp/models/fuel.dart';
import 'package:oilapp/models/station.dart';
import 'package:oilapp/screens/refuel_form_screen.dart';

final shell = Station.fromApi({
  'IDEESS': '1',
  'Rótulo': 'SHELL',
  'Latitud': '40,0',
  'Longitud (WGS84)': '-3,0',
  'Precio Gasolina 95 E5': '1,739',
  'Precio Gasoleo A': '1,894',
})!;

Future<void> pump(WidgetTester tester, {Station? station}) => tester.pumpWidget(
  MaterialApp(
    home: RefuelFormScreen(
      service: RefuelsService(),
      stationId: '1',
      stationName: 'Test',
      initialFuel: FuelType.gasolina95,
      station: station,
    ),
  ),
);

String textOf(WidgetTester tester, String label) {
  final field = find.widgetWithText(TextField, label);
  return tester.widget<TextField>(field).controller!.text;
}

void main() {
  testWidgets('litros + precio calculan el importe', (tester) async {
    await pump(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Litros'), '40');
    await tester.enterText(
      find.widgetWithText(TextField, 'Precio por litro'),
      '1,739',
    );
    await tester.pump();
    expect(textOf(tester, 'Importe'), '69,56');
    expect(find.text('Calculado automáticamente'), findsOneWidget);
  });

  testWidgets('importe + litros calculan el precio', (tester) async {
    await pump(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Importe'), '50');
    await tester.enterText(find.widgetWithText(TextField, 'Litros'), '30');
    await tester.pump();
    expect(textOf(tester, 'Precio por litro'), '1,667');
  });

  testWidgets('al editar un tercer campo se recalcula el más antiguo', (
    tester,
  ) async {
    await pump(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Litros'), '40');
    await tester.enterText(find.widgetWithText(TextField, 'Importe'), '60');
    await tester.pump();
    expect(textOf(tester, 'Precio por litro'), '1,500');
    // Ahora se corrige el precio: litros (el más antiguo) pasa a calcularse.
    await tester.enterText(
      find.widgetWithText(TextField, 'Precio por litro'),
      '1,6',
    );
    await tester.pump();
    expect(textOf(tester, 'Litros'), '37,50');
  });

  testWidgets('guardar sin datos suficientes muestra error', (tester) async {
    await pump(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Litros'), '40');
    await tester.scrollUntilVisible(
      find.text('Guardar repostaje'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pump();
    await tester.tap(find.text('Guardar repostaje'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('al menos dos', skipOffstage: false),
      findsOneWidget,
    );
  });

  testWidgets('el precio de hoy se rellena solo al abrir', (tester) async {
    await pump(tester, station: shell);
    expect(textOf(tester, 'Precio por litro'), '1,739');
    expect(find.text('Hoy en esta estación: 1,739 €/l'), findsOneWidget);
    // Con el precio ya puesto, basta con indicar los litros.
    await tester.enterText(find.widgetWithText(TextField, 'Litros'), '40');
    await tester.pump();
    expect(textOf(tester, 'Importe'), '69,56');
  });

  testWidgets('cambiar de combustible actualiza el precio por litro', (
    tester,
  ) async {
    await pump(tester, station: shell);
    await tester.enterText(find.widgetWithText(TextField, 'Litros'), '40');
    await tester.pump();
    expect(textOf(tester, 'Importe'), '69,56');

    await tester.tap(find.text('Gasolina 95'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gasóleo A').last);
    await tester.pumpAndSettle();

    expect(textOf(tester, 'Precio por litro'), '1,894');
    expect(find.text('Hoy en esta estación: 1,894 €/l'), findsOneWidget);
    // Se mantienen los litros y se recalcula el importe: 40 × 1,894.
    expect(textOf(tester, 'Litros'), '40');
    expect(textOf(tester, 'Importe'), '75,76');
  });

  testWidgets('el desplegable solo ofrece combustibles que la estación vende', (
    tester,
  ) async {
    await pump(tester, station: shell);
    await tester.tap(find.text('Gasolina 95'));
    await tester.pumpAndSettle();
    expect(find.text('Gasóleo A'), findsOneWidget);
    expect(find.text('Gasolina 98'), findsNothing);
    expect(find.text('Electricidad'), findsNothing);
  });
}
