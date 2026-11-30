import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../domain/counting/counting_catalog.dart';
import '../../l10n/app_localizations.dart';
import '../theme/app_palette.dart';

/// El contenido de una carta de «¿Cuántos hay?» (HU-026 3.4): sus objetos en
/// la plantilla de su cantidad, sin solaparse. Con [flashToken] distinto de 0
/// (una pareja recién juntada, solo en el tutorial y en bronce, P5), los
/// objetos se iluminan uno a uno en ámbar: el niño ve que hay los mismos, sin
/// números. Con «reducir animaciones», nunca.
class CountCard extends StatelessWidget {
  const CountCard({super.key, required this.group, required this.side, this.flashToken = 0});

  final CountGroup group;
  final double side;
  final int flashToken;

  /// Lo que dura el destello de cada objeto.
  static const Duration flashStep = Duration(milliseconds: 260);

  /// «3 manzanas»; si la carta mezcla objetos (diamante), «2 manzanas y 1 pez».
  static String describe(AppLocalizations l10n, CountGroup group) {
    final Map<CountObject, int> counts = {};
    for (final CountObject object in group.objects) {
      counts[object] = (counts[object] ?? 0) + 1;
    }
    return counts.entries
        .map((entry) => l10n.countingGroupSemantics(
              entry.value,
              l10n.countingObjectOne(entry.key.name),
              l10n.countingObjectMany(entry.key.name),
            ))
        .reduce((a, b) => l10n.countingAnd(a, b));
  }

  @override
  Widget build(BuildContext context) {
    // El hueco de dentro de la carta: su borde lo encoge, y con [side] los
    // objetos de las esquinas pisaban el borde (visto en el emulador).
    return LayoutBuilder(
      builder: (context, constraints) => _build(
        context,
        math.min(side, math.min(constraints.maxWidth, constraints.maxHeight)),
      ),
    );
  }

  Widget _build(BuildContext context, double side) {
    final bool reduceMotion = MediaQuery.disableAnimationsOf(context);
    final List<(double, double)> positions = CountTemplates.positions(group.pattern, group.quantity, variant: group.variant);
    final double object = side * CountTemplates.objectFraction;
    final bool flashing = flashToken != 0 && !reduceMotion;
    return SizedBox.square(
      dimension: side,
      child: TweenAnimationBuilder<double>(
        key: ValueKey<int>(flashing ? flashToken : 0),
        tween: Tween<double>(begin: 0, end: flashing ? group.quantity.toDouble() : 0),
        duration: flashing ? flashStep * group.quantity : Duration.zero,
        builder: (context, t, _) => Stack(
          children: [
            for (var index = 0; index < positions.length; index++)
              Positioned(
                key: ValueKey<String>('count-object-$index'),
                left: positions[index].$1 * side - object / 2,
                top: positions[index].$2 * side - object / 2,
                width: object,
                height: object,
                child: _Object(
                  symbol: group.objects[index].symbol,
                  size: object,
                  // Del 0 al 1 mientras le toca a este objeto.
                  glow: flashing ? math.sin(((t - index).clamp(0.0, 1.0)) * math.pi) : 0,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Object extends StatelessWidget {
  const _Object({required this.symbol, required this.size, required this.glow});

  final String symbol;
  final double size;
  final double glow;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          if (glow > 0) BoxShadow(color: AppPalette.amber.withValues(alpha: 0.8 * glow), blurRadius: size * 0.5 * glow),
        ],
      ),
      child: Transform.scale(
        scale: 1 + 0.25 * glow,
        child: FittedBox(
          child: Text(symbol, textScaler: TextScaler.noScaling, style: const TextStyle(height: 1)),
        ),
      ),
    );
  }
}
