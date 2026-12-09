import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Pantalla de carga temática: un surtidor que se llena de combustible sobre
/// un fondo azul con etiquetas de precio flotando.
class LoadingView extends StatefulWidget {
  const LoadingView({super.key, required this.message});

  final String message;

  @override
  State<LoadingView> createState() => _LoadingViewState();
}

class _LoadingViewState extends State<LoadingView>
    with TickerProviderStateMixin {
  late final AnimationController _fill = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  )..repeat(reverse: true);

  late final AnimationController _float = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  )..repeat();

  @override
  void dispose() {
    _fill.dispose();
    _float.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      type: MaterialType.transparency,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.lerp(scheme.primary, Colors.white, .25)!,
              scheme.primary,
              Color.lerp(scheme.primary, const Color(0xFF1D3F91), .65)!,
            ],
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            _FloatingPrices(animation: _float),
            SafeArea(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _Pump(animation: _fill),
                    const SizedBox(height: 28),
                    const Text(
                      'Gasolineras Cerca',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        letterSpacing: .5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Los precios más baratos, cerca de ti',
                      style: TextStyle(color: Colors.white70, fontSize: 15),
                    ),
                    const SizedBox(height: 44),
                    const _ProgressBar(),
                    const SizedBox(height: 16),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      layoutBuilder: (current, _) =>
                          current ?? const SizedBox.shrink(),
                      child: Text(
                        widget.message,
                        key: ValueKey(widget.message),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Surtidor con un nivel de combustible que sube y baja.
class _Pump extends StatelessWidget {
  const _Pump({required this.animation});

  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 190,
      height: 190,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  Colors.white.withValues(alpha: .28),
                  Colors.white.withValues(alpha: 0),
                ],
              ),
            ),
          ),
          Container(
            width: 148,
            height: 148,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: .14),
              border: Border.all(
                color: Colors.white.withValues(alpha: .35),
                width: 2,
              ),
            ),
          ),
          AnimatedBuilder(
            animation: animation,
            builder: (context, _) {
              final level = Curves.easeInOut.transform(animation.value);
              // Zona rellena (blanca) de abajo arriba; el resto, tenue.
              final edge = 1 - (.12 + .76 * level);
              return ShaderMask(
                blendMode: BlendMode.srcIn,
                shaderCallback: (bounds) => LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.white.withValues(alpha: .3),
                    Colors.white.withValues(alpha: .3),
                    Colors.white,
                    Colors.white,
                  ],
                  stops: [0, edge, edge, 1],
                ).createShader(bounds),
                child: const Icon(
                  Icons.local_gas_station_rounded,
                  size: 96,
                  color: Colors.white,
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 180,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: LinearProgressIndicator(
          minHeight: 6,
          color: Colors.white,
          backgroundColor: Colors.white.withValues(alpha: .25),
        ),
      ),
    );
  }
}

/// Etiquetas de precio que suben despacio por el fondo.
class _FloatingPrices extends StatelessWidget {
  const _FloatingPrices({required this.animation});

  final Animation<double> animation;

  // (x en 0..1, fase en 0..1, precio)
  static const _chips = [
    (.08, .00, '1,689'),
    (.70, .15, '1,759'),
    (.30, .32, '1,829'),
    (.82, .48, '1,649'),
    (.14, .62, '1,899'),
    (.55, .78, '1,719'),
    (.90, .90, '1,799'),
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final h = constraints.maxHeight;
        final w = constraints.maxWidth;
        return AnimatedBuilder(
          animation: animation,
          builder: (context, _) => Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              for (final (x, phase, price) in _chips)
                Builder(
                  builder: (context) {
                    final t = (animation.value + phase) % 1;
                    // Sube de abajo arriba y aparece/desaparece suavemente.
                    final opacity = math.sin(t * math.pi) * .32;
                    return Positioned(
                      left: x * (w - 90),
                      top: h - t * (h + 60),
                      child: Opacity(
                        opacity: opacity,
                        child: _PriceChip(price: price),
                      ),
                    );
                  },
                ),
            ],
          ),
        );
      },
    );
  }
}

class _PriceChip extends StatelessWidget {
  const _PriceChip({required this.price});

  final String price;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .25),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: .5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.local_gas_station, size: 14, color: Colors.white),
          const SizedBox(width: 4),
          Text(
            price,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}
