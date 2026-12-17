import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../domain/traffic/traffic_cycle.dart';
import '../theme/app_palette.dart';

/// El semáforo del juego «Semáforo» (HU-056 5 y 7): caja teal profundo con
/// tres luces. La encendida no depende solo del color (6): **posición** (rojo
/// arriba, verde abajo), **brillo** (las apagadas al 20 %) y **forma** (una
/// mano en la roja, una flecha en la verde). Es el único sitio, con la
/// medalla, donde van el rubí y el esmeralda (D-044).
///
/// [waitProgress] vacía el anillo alrededor de la roja (3.4). Cada cambio de
/// [rushToken] hace parpadear suave el semáforo dos veces; con [calming],
/// respira despacio (3.2). Con «reducir animaciones», sin parpadeos ni fundido.
class TrafficLightView extends StatefulWidget {
  const TrafficLightView({
    super.key,
    required this.light,
    required this.height,
    this.waitProgress,
    this.rushToken = 0,
    this.calming = false,
  });

  final LightPhase light;
  final double height;
  final double? waitProgress;
  final int rushToken;
  final bool calming;

  /// Ancho de la caja respecto a su alto.
  static const double aspect = 0.42;

  /// Brillo de una luz apagada (7).
  static const double offAlpha = 0.2;

  static const Color red = AppPalette.medalRuby;
  static const Color amber = AppPalette.amber;
  static const Color green = AppPalette.medalEmerald;

  @override
  State<TrafficLightView> createState() => _TrafficLightViewState();
}

class _TrafficLightViewState extends State<TrafficLightView> with TickerProviderStateMixin {
  late final AnimationController _blink = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
  late final AnimationController _breath =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));

  @override
  void didUpdateWidget(TrafficLightView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final bool still = MediaQuery.disableAnimationsOf(context);
    if (widget.rushToken != oldWidget.rushToken && !still) _blink.forward(from: 0);
    if (widget.calming && !still) {
      if (!_breath.isAnimating) _breath.repeat();
    } else if (_breath.isAnimating || _breath.value != 0) {
      _breath
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _blink.dispose();
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double width = widget.height * TrafficLightView.aspect;
    final bool still = MediaQuery.disableAnimationsOf(context);
    return AnimatedBuilder(
      animation: Listenable.merge([_blink, _breath]),
      builder: (context, child) {
        // Dos parpadeos suaves: la luz baja un poco y vuelve.
        final double blink = 0.25 * math.sin(_blink.value * 2 * math.pi * 2).abs() * (1 - _blink.value);
        final double breath = 0.04 * math.sin(_breath.value * 2 * math.pi);
        return Transform.scale(
          scale: 1 + breath,
          child: Opacity(opacity: 1 - blink, child: child),
        );
      },
      child: SizedBox(
        width: width,
        height: widget.height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const DecoratedBox(
              decoration: BoxDecoration(
                color: AppPalette.deepTeal,
                borderRadius: BorderRadius.all(Radius.circular(18)),
              ),
            ),
            Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _Lamp(
                  key: const ValueKey<String>('traffic-lamp-red'),
                  color: TrafficLightView.red,
                  on: widget.light == LightPhase.red,
                  size: width * 0.72,
                  icon: Icons.pan_tool_rounded,
                  ring: widget.light == LightPhase.red ? widget.waitProgress : null,
                  fade: !still,
                ),
                _Lamp(
                  key: const ValueKey<String>('traffic-lamp-amber'),
                  color: TrafficLightView.amber,
                  on: widget.light == LightPhase.amber,
                  size: width * 0.72,
                  fade: !still,
                ),
                _Lamp(
                  key: const ValueKey<String>('traffic-lamp-green'),
                  color: TrafficLightView.green,
                  on: widget.light == LightPhase.green,
                  size: width * 0.72,
                  icon: Icons.arrow_upward_rounded,
                  fade: !still,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Lamp extends StatelessWidget {
  const _Lamp({
    super.key,
    required this.color,
    required this.on,
    required this.size,
    required this.fade,
    this.icon,
    this.ring,
  });

  final Color color;
  final bool on;
  final double size;
  final bool fade;
  final IconData? icon;

  /// Lo que se ha vaciado el anillo de espera, de 0 a 1.
  final double? ring;

  @override
  Widget build(BuildContext context) {
    final Color shown =
        on ? color : Color.alphaBlend(color.withValues(alpha: TrafficLightView.offAlpha), AppPalette.deepTeal);
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (ring case final double progress)
            CustomPaint(
              key: const ValueKey<String>('traffic-wait-ring'),
              size: Size.square(size),
              painter: _RingPainter(remaining: 1 - progress.clamp(0.0, 1.0)),
            ),
          AnimatedContainer(
            duration: fade ? const Duration(milliseconds: 300) : Duration.zero,
            width: size * 0.82,
            height: size * 0.82,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: shown,
              boxShadow: on ? [BoxShadow(color: color.withValues(alpha: 0.6), blurRadius: size * 0.25)] : const [],
            ),
            child: icon == null
                ? null
                : Icon(
                    icon,
                    size: size * 0.46,
                    color: AppPalette.white.withValues(alpha: on ? 0.95 : 0.25),
                  ),
          ),
        ],
      ),
    );
  }
}

/// El anillo blanco que se vacía alrededor de la luz roja (3.4).
class _RingPainter extends CustomPainter {
  const _RingPainter({required this.remaining});

  final double remaining;

  @override
  void paint(Canvas canvas, Size size) {
    final double stroke = size.width * 0.07;
    final Rect rect = Offset.zero & size;
    canvas.drawArc(
      rect.deflate(stroke / 2),
      -math.pi / 2,
      2 * math.pi * remaining,
      false,
      Paint()
        ..color = AppPalette.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) => oldDelegate.remaining != remaining;
}
