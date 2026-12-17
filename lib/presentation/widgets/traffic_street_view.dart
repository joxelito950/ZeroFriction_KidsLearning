import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../domain/traffic/traffic_cycle.dart';
import '../../domain/traffic/traffic_street.dart';
import '../../domain/vehicles/vehicle_catalog.dart';
import '../../l10n/app_localizations.dart';
import '../theme/app_palette.dart';
import 'traffic_light_view.dart';

/// Un carril del «Semáforo» (HU-056 3.1): el semáforo en la línea de espera,
/// la fila de coches del lado de la mano, el paso de cebra en medio y el
/// aparcamiento al otro lado. Lo que se mueve (coches cruzando, patitos,
/// anillo) se lee de [street] en cada fotograma.
///
/// Se dibuja siempre de izquierda a derecha, con la fila a la derecha; con la
/// mano izquierda se refleja entero ([leftHanded]). En árabe no cambia: la
/// dirección depende de la mano, no del sentido de lectura (3.1).
class TrafficLaneView extends StatelessWidget {
  const TrafficLaneView({
    super.key,
    required this.street,
    required this.lane,
    required this.light,
    required this.onTap,
    this.rushToken = 0,
    this.calming = false,
    this.leftHanded = false,
    this.firstCarKey,
  });

  final TrafficStreet street;
  final int lane;
  final LightPhase light;
  final VoidCallback onTap;
  final int rushToken;
  final bool calming;
  final bool leftHanded;

  /// Para la mano del tutorial: el primer coche de la fila.
  final GlobalKey? firstCarKey;

  /// Huecos del aparcamiento por fila.
  static const int slotsPerRow = 3;

  /// Alto máximo de la escena respecto a su ancho.
  static const double maxAspect = 0.9;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return LayoutBuilder(builder: (context, constraints) {
      // En vertical, la escena no se estira: como mucho, algo menos alta que
      // ancha, y centrada en el sitio que le toca.
      final Size scene = Size(
        constraints.maxWidth,
        math.min(constraints.maxHeight, constraints.maxWidth * maxAspect),
      );
      final _LaneGeometry g = _LaneGeometry(
        scene,
        carsInLane: street.queues[lane].length + _crossingOrParked.length,
      );
      final List<Vehicle> queue = street.queues[lane];
      final Duration now = street.now;
      final double? ducks = street.ducksAt(lane);
      final Widget lane0 = Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fromRect(rect: g.road, child: const _Road()),
          Positioned.fromRect(rect: g.zebra, child: const _Zebra()),
          for (int slot = 0; slot < g.slots; slot++)
            Positioned.fromRect(rect: g.slot(slot), child: const _ParkingSlot()),
          // Los aparcados, en su hueco; los que cruzan, de la línea a su hueco.
          for (final (int index, CrossingCar car) in _crossingOrParked.indexed)
            _crossing(g, car, index, Curves.easeInOut.transform(car.progressAt(now))),
          for (final (int index, Vehicle vehicle) in queue.indexed)
            _car(g, vehicle, g.queueSpot(index), key: index == 0 ? firstCarKey : null),
          if (ducks != null) ..._ducks(g, ducks),
          Positioned(
            left: g.light.left,
            top: g.light.top,
            child: Semantics(
              liveRegion: true,
              label: switch (light) {
                LightPhase.red => l10n.trafficLightRed,
                LightPhase.amber => l10n.trafficLightAmber,
                LightPhase.green => l10n.trafficLightGreen,
              },
              child: TrafficLightView(
                key: ValueKey<String>('traffic-light-$lane'),
                light: light,
                height: g.light.height,
                waitProgress: street.waitProgress(lane),
                rushToken: rushToken,
                calming: calming,
              ),
            ),
          ),
          // Toda la fila se toca: cualquier coche hace salir al primero (P4).
          Positioned.fromRect(
            rect: g.queueArea,
            child: Semantics(
              button: true,
              label: queue.isEmpty ? null : l10n.trafficQueueFirst(l10n.vehiclesVehicleName(queue.first.name)),
              child: GestureDetector(
                key: ValueKey<String>('traffic-queue-$lane'),
                behavior: HitTestBehavior.opaque,
                onTap: onTap,
              ),
            ),
          ),
        ],
      );
      return Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox.fromSize(
            size: scene,
            child: Transform.flip(flipX: leftHanded, child: lane0),
          ),
        ),
      );
    });
  }

  List<CrossingCar> get _crossingOrParked => [
        for (final CrossingCar car in [...street.parked, ...street.crossing])
          if (car.lane == lane) car,
      ]..sort((a, b) => a.departedAt.compareTo(b.departedAt));

  /// Un coche que cruza [t] (0 en la línea, 1 aparcado): va encogiendo hasta
  /// caber en su hueco.
  Widget _crossing(_LaneGeometry g, CrossingCar car, int index, double t) {
    final Rect slot = g.slot(index);
    final double parked = math.min(g.car, math.min(slot.width, slot.height) - 6);
    return _car(
      g,
      car.vehicle,
      Offset.lerp(g.queueSpot(0), slot.center, t)!,
      size: g.car + (parked - g.car) * t,
    );
  }

  Widget _car(_LaneGeometry g, Vehicle vehicle, Offset center, {Key? key, double? size}) => Positioned(
        left: center.dx - (size ?? g.car) / 2,
        top: center.dy - (size ?? g.car) / 2,
        width: size ?? g.car,
        height: size ?? g.car,
        child: ExcludeSemantics(
          child: FittedBox(
            key: key,
            child: Text(vehicle.symbol, style: const TextStyle(fontSize: 64, height: 1)),
          ),
        ),
      );

  /// Una mamá pata y tres patitos detrás, más pequeños (5).
  List<Widget> _ducks(_LaneGeometry g, double progress) {
    final double size = g.car * 0.6;
    final double x = g.zebra.center.dx;
    final double from = g.road.top - size;
    final double to = g.road.bottom;
    return [
      for (int i = 0; i < 4; i++)
        Positioned(
          key: ValueKey<String>('traffic-duck-$i'),
          left: x - size / 2,
          top: from + (to - from) * (progress - i * 0.12).clamp(0.0, 1.0),
          width: i == 0 ? size : size * 0.7,
          height: i == 0 ? size : size * 0.7,
          child: const ExcludeSemantics(
            child: FittedBox(child: Text('🦆', style: TextStyle(fontSize: 64, height: 1))),
          ),
        ),
    ];
  }
}

/// Dónde va cada cosa en un carril de [size].
final class _LaneGeometry {
  _LaneGeometry(this.size, {required int carsInLane}) : slots = math.max(1, carsInLane) {
    final double lightHeight = math.min(size.height * 0.5, size.width * 0.5);
    road = Rect.fromLTRB(0, lightHeight * 0.55, size.width, size.height);
    final double queueLeft = size.width * 0.6;
    queueArea = Rect.fromLTRB(queueLeft, road.top, size.width, road.bottom);
    // Hasta 3 coches por hilera.
    car = math.min(road.height * 0.42, (queueArea.width - 8) / 3);
    light = Rect.fromLTWH(
      queueLeft - lightHeight * TrafficLightView.aspect - 6,
      0,
      lightHeight * TrafficLightView.aspect,
      lightHeight,
    );
    zebra = Rect.fromLTRB(size.width * 0.36, road.top, size.width * 0.46, road.bottom);
    parking = Rect.fromLTRB(4, road.top + 6, size.width * 0.33, road.bottom - 6);
  }

  final Size size;
  final int slots;
  late final Rect road;
  late final Rect queueArea;
  late final Rect light;
  late final Rect zebra;
  late final Rect parking;
  late final double car;

  /// El sitio del coche [index] de la fila: tres por hilera, el primero en la
  /// línea de espera y abajo.
  Offset queueSpot(int index) {
    final int row = index ~/ 3;
    final int column = index % 3;
    final double y = road.bottom - car * 0.7 - row * car * 1.1;
    return Offset(queueArea.left + 4 + car * (0.5 + column), y);
  }

  /// El hueco [index] del aparcamiento.
  Rect slot(int index) {
    final int columns = math.min(slots, TrafficLaneView.slotsPerRow);
    final int rows = (slots / columns).ceil();
    final double width = parking.width / columns;
    // Huecos no mucho más altos que anchos, centrados en el aparcamiento.
    final double height = math.min(parking.height / rows, width * 1.4);
    final double top = parking.top + (parking.height - rows * height) / 2;
    return Rect.fromLTWH(
      parking.left + (index % columns) * width,
      top + (index ~/ columns) * height,
      width,
      height,
    ).deflate(3);
  }
}

/// La calle: teal profundo al 15 % sobre crema, con bordes blancos (7).
class _Road extends StatelessWidget {
  const _Road();

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: Color.alphaBlend(AppPalette.deepTeal.withValues(alpha: 0.15), AppPalette.warmCream),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppPalette.white, width: 3),
        ),
      );
}

/// El paso de cebra: franjas blancas (7).
class _Zebra extends StatelessWidget {
  const _Zebra();

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _ZebraPainter());
}

class _ZebraPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()..color = AppPalette.white;
    const int stripes = 6;
    final double step = size.height / (stripes * 2 - 1);
    for (int i = 0; i < stripes; i++) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(0, i * 2 * step, size.width, step), const Radius.circular(3)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_ZebraPainter oldDelegate) => false;
}

/// Un hueco del aparcamiento, con borde ámbar al 50 % (7).
class _ParkingSlot extends StatelessWidget {
  const _ParkingSlot();

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppPalette.amber.withValues(alpha: 0.5), width: 3),
        ),
      );
}
