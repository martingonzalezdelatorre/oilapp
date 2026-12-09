import 'package:flutter/material.dart';

import 'screens/map_screen.dart';
import 'data/map_config.dart';

void main() {
  warnIfMaptilerKeyMissing();
  runApp(const GasolinerasApp());
}

class GasolinerasApp extends StatelessWidget {
  const GasolinerasApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Gasolineras Cerca',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF4F86E8))
            .copyWith(
              primary: const Color(0xFF4F86E8),
              onPrimary: Colors.white,
              primaryContainer: const Color(0xFFDCE8FF),
              onPrimaryContainer: const Color(0xFF0F2A5C),
            ),
        useMaterial3: true,
      ),
      home: const MapScreen(),
    );
  }
}
