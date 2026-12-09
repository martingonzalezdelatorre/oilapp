import 'package:flutter/material.dart';

import '../models/fuel.dart';

/// Etiqueta de precio sobre el mapa, coloreada según lo barata que sea.
class PriceMarker extends StatelessWidget {
  const PriceMarker({
    super.key,
    required this.price,
    required this.color,
    required this.onTap,
  });

  final double price;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: const [BoxShadow(blurRadius: 5, color: Colors.black38)],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.local_gas_station, size: 15, color: Colors.white),
            const SizedBox(width: 3),
            Text(
              formatPrice(price),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Verde (barato) -> ámbar -> rojo (caro) según la posición en [min, max].
Color priceColor(double price, double min, double max) {
  final t = max - min < 0.001
      ? 0.0
      : ((price - min) / (max - min)).clamp(0.0, 1.0);
  const green = Color(0xFF1B9E4B);
  const amber = Color(0xFFE59A00);
  const red = Color(0xFFD33A2C);
  return t < .5
      ? Color.lerp(green, amber, t * 2)!
      : Color.lerp(amber, red, (t - .5) * 2)!;
}

/// Marcador sin precio, usado cuando no hay un combustible seleccionado.
class StationPin extends StatelessWidget {
  const StationPin({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.primary,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: const [BoxShadow(blurRadius: 5, color: Colors.black38)],
        ),
        child: Icon(Icons.local_gas_station, color: scheme.onPrimary, size: 22),
      ),
    );
  }
}
