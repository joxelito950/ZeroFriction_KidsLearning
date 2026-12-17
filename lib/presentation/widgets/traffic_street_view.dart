import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../../domain/traffic/traffic_cycle.dart';
import '../../domain/traffic/traffic_street.dart';
import '../../domain/vehicles/vehicle_catalog.dart';
import '../../l10n/app_localizations.dart';
import '../theme/app_palette.dart';
import 'traffic_light_view.dart';

/// Un carril del «Semáforo» (HU-056 3.1). Arriba, fuera de la calzada, el
/// aparcamiento y el semáforo, con el paso de los patitos libre entre los dos.
/// Abajo, la calzada de dos carriles con su línea blanca: los coches llegan
/// conduciendo, esperan en fila en la línea de parada, cruzan el paso de cebra
/// y giran hasta su hueco. Todo se lee de [street] en cada fotograma.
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

  /// Para la mano del tutorial: el sitio del primer coche, en la línea de
  /// parada (no el coche, que llega conduciendo).
  final GlobalKey? firstCarKey;

  /// Huecos del aparcamiento por fila.
  static const int slotsPerRow = 3;

  /// Coches de la fila a la vista; los demás llegan conduciendo cuando hay
  /// sitio, a medida que se llena el aparcamiento.
  static const int visibleCars = 3;

  /// Lo que tarda la fila en avanzar un puesto cuando sale el primero.
  static const Duration queueShift = Duration(milliseconds: 500);

  /// Al empezar, cada coche llega conduciendo un poco después del anterior.
  static const Duration arrivalStagger = Duration(milliseconds: 300);
  static const Duration arrivalDrive = Duration(milliseconds: 900);

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return LayoutBuilder(builder: (context, constraints) {
      final _LaneGeometry g = _LaneGeometry.fit(
        constraints.biggest,
        carsInLane: street.queues[lane].length + _crossingOrParked.length,
      );
      final List<Vehicle> queue = street.queues[lane];
      final Duration now = street.now;
      final double? ducks = street.ducksAt(lane);
      final bool still = MediaQuery.disableAnimationsOf(context);
      final Duration? lastDeparture = _lastDeparture;
      final double shift = lastDeparture == null ? 1 : _progress(now - lastDeparture, queueShift);
      final Widget scene = Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned.fromRect(rect: g.lot, child: const _Lot()),
          for (int slot = 0; slot < g.slots; slot++)
            Positioned.fromRect(rect: g.slot(slot), child: const _ParkingSlot()),
          Positioned.fromRect(rect: g.sidewalk, child: const _Lot()),
          Positioned.fromRect(rect: g.road, child: _Road(g)),
          Positioned.fromRect(rect: g.zebra, child: const _Zebra()),
          if (firstCarKey != null)
            Positioned.fromRect(
              rect: Rect.fromCenter(center: g.queueSpot(0), width: g.car, height: g.car),
              child: SizedBox(key: firstCarKey),
            ),
          // Los aparcados, en su hueco; los que cruzan, de la línea a su hueco.
          for (final (int index, CrossingCar car) in _crossingOrParked.indexed)
            _crossing(g, car, index, Curves.easeInOut.transform(car.progressAt(now))),
          for (final (int index, Vehicle vehicle) in queue.indexed)
            if (index <= g.visible) _car(g, vehicle, _queued(g, index, shift, now)),
          if (ducks != null) ..._ducks(g, ducks),
          for (final (TrafficPasser passer, double progress) in street.passersAt(lane))
            _passer(g, passer, progress, still: still),
          Positioned.fromRect(
            rect: g.light,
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
            size: g.size,
            child: Transform.flip(flipX: leftHanded, child: scene),
          ),
        ),
      );
    });
  }

  List<CrossingCar> get _crossingOrParked => [
        for (final CrossingCar car in [...street.parked, ...street.crossing])
          if (car.lane == lane) car,
      ]..sort((a, b) => a.departedAt.compareTo(b.departedAt));

  /// La última salida de este carril: desde ahí, la fila avanza un puesto.
  Duration? get _lastDeparture {
    final List<CrossingCar> gone = _crossingOrParked;
    return gone.isEmpty ? null : gone.last.departedAt;
  }

  static double _progress(Duration elapsed, Duration total) =>
      (elapsed.inMicroseconds / total.inMicroseconds).clamp(0.0, 1.0);

  /// Dónde va el coche [index] de la fila: avanzando un puesto tras la última
  /// salida ([shift]) y, al empezar, llegando conduciendo desde el borde.
  Offset _queued(_LaneGeometry g, int index, double shift, Duration now) {
    final double eased = Curves.easeOut.transform(shift);
    final Offset spot = Offset.lerp(g.queueSpot(index + 1), g.queueSpot(index), eased)!;
    final double arrival = Curves.easeOut.transform(_progress(now - arrivalStagger * index, arrivalDrive));
    return Offset(lerpDouble(g.offscreen, spot.dx, arrival)!, spot.dy);
  }

  /// Un coche que sale: cruza el paso de cebra por su carril y gira hasta su
  /// hueco ([t] 0 en la línea, 1 aparcado), encogiendo hasta caber.
  Widget _crossing(_LaneGeometry g, CrossingCar car, int index, double t) {
    final Rect slot = g.slot(index);
    final Offset start = g.queueSpot(0);
    final Offset corner = Offset(slot.center.dx, start.dy);
    final double along = start.dx - corner.dx;
    final double up = corner.dy - slot.center.dy;
    final double travelled = t * (along + up);
    final Offset center = travelled <= along
        ? Offset(start.dx - travelled, start.dy)
        : Offset(corner.dx, corner.dy - (travelled - along));
    final double parked = math.min(g.car, math.min(slot.width, slot.height) - 6);
    final double turning = along + up == 0 ? 1 : ((travelled - along) / up).clamp(0.0, 1.0);
    return _car(g, car.vehicle, center, size: g.car + (parked - g.car) * turning);
  }

  Widget _car(_LaneGeometry g, Vehicle vehicle, Offset center, {double? size}) => Positioned(
        left: center.dx - (size ?? g.car) / 2,
        top: center.dy - (size ?? g.car) / 2,
        width: size ?? g.car,
        height: size ?? g.car,
        child: ExcludeSemantics(
          child: FittedBox(
            child: Text(vehicle.symbol, style: const TextStyle(fontSize: 64, height: 1)),
          ),
        ),
      );

  /// Una mamá pata y tres patitos detrás, más pequeños (5): bajan por el paso
  /// de cebra, entre el aparcamiento y el semáforo.
  List<Widget> _ducks(_LaneGeometry g, double progress) {
    final double size = g.car * 0.6;
    final double x = g.zebra.center.dx;
    final double from = g.road.top - size * 1.5;
    final double to = g.sidewalk.center.dy - size / 2;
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

  /// Lo que pasa para distraer (4.2): el pájaro y la mariposa vuelan por
  /// arriba, sobre el aparcamiento; la pelota rueda por la acera. No se
  /// tocan ni se anuncian. Con «reducir animaciones», sin ondular ni girar.
  Widget _passer(_LaneGeometry g, TrafficPasser passer, double progress, {required bool still}) {
    final bool ball = passer == TrafficPasser.ball;
    final double size = g.car * (ball ? 0.5 : 0.6);
    final double x;
    final double y;
    double turn = 0;
    if (ball) {
      x = lerpDouble(-size, g.width + size, progress)!;
      y = g.sidewalk.center.dy;
      if (!still) turn = (x + size) / (size / 2);
    } else {
      final bool butterfly = passer == TrafficPasser.butterfly;
      x = lerpDouble(g.width + size, -size, progress)!;
      final double wave = math.sin(progress * math.pi * (butterfly ? 6 : 3)) * g.car * (butterfly ? 0.3 : 0.15);
      y = g.road.top * 0.35 + (still ? 0 : wave);
    }
    return Positioned(
      key: ValueKey<String>('traffic-passer-${passer.name}'),
      left: x - size / 2,
      top: y - size / 2,
      width: size,
      height: size,
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: Transform.rotate(
            angle: turn,
            child: FittedBox(child: Text(_symbols[passer]!, style: const TextStyle(fontSize: 64, height: 1))),
          ),
        ),
      ),
    );
  }

  static const Map<TrafficPasser, String> _symbols = {
    TrafficPasser.bird: '🐦',
    TrafficPasser.butterfly: '🦋',
    TrafficPasser.ball: '⚽',
  };
}

/// Dónde va cada cosa, en tamaños de coche ([car]).
final class _LaneGeometry {
  _LaneGeometry(this.width, this.car, {required int carsInLane}) : slots = math.max(1, carsInLane) {
    road = Rect.fromLTWH(0, band * car, width, roadHeight * car);
    sidewalk =
        Rect.fromLTRB(0.15 * car, road.bottom + 0.12 * car, width - 0.15 * car, road.bottom + sidewalkHeight * car);
    final double laneHeight = road.height / 2;
    laneY = road.top + laneHeight / 2;
    centerLine = road.top + laneHeight;
    lot = Rect.fromLTRB(0.15 * car, 0.1 * car, lotRight * car, road.top - 0.12 * car);
    zebra = Rect.fromLTRB(zebraLeft * car, road.top, (zebraLeft + 0.9) * car, road.bottom);
    stopX = zebra.right + 0.25 * car;
    final double lightHeight = (band - 0.2) * car;
    light = Rect.fromLTWH(stopX, road.top - lightHeight, lightHeight * TrafficLightView.aspect, lightHeight);
    queueArea = Rect.fromLTRB(stopX - 0.2 * car, road.top, width, road.bottom);
    final int fits = ((width - stopX - 0.2 * car) / (spacing * car)).floor();
    visible = fits.clamp(1, TrafficLaneView.visibleCars);
    offscreen = width + car;
  }

  /// El mayor coche con el que cabe todo en [size]; la escena, centrada.
  factory _LaneGeometry.fit(Size size, {required int carsInLane}) {
    final double car = math.min(size.width / widthInCars, size.height / heightInCars);
    return _LaneGeometry(size.width, car, carsInLane: carsInLane);
  }

  /// Aparcamiento (3 huecos), paso de cebra y 3 coches en fila.
  static const double widthInCars = 9.2;

  /// Franja de arriba (aparcamiento y semáforo), calzada de dos carriles y
  /// acera.
  static const double band = 2.7;
  static const double roadHeight = 2.5;
  static const double sidewalkHeight = 0.8;
  static const double heightInCars = band + roadHeight + sidewalkHeight;
  static const double lotRight = 3.9;
  static const double zebraLeft = 4.2;
  static const double spacing = 1.15;

  final double width;
  final double car;
  final int slots;
  late final Rect road;
  late final Rect sidewalk;
  late final Rect lot;
  late final Rect zebra;
  late final Rect light;
  late final Rect queueArea;
  late final double laneY;
  late final double centerLine;
  late final double stopX;
  late final double offscreen;
  late final int visible;

  Size get size => Size(width, heightInCars * car);

  /// El sitio del coche [index] de la fila, uno detrás de otro desde la línea
  /// de parada; los que no caben esperan fuera, a la derecha.
  Offset queueSpot(int index) {
    if (index >= visible) return Offset(offscreen, laneY);
    return Offset(stopX + 0.15 * car + car / 2 + index * spacing * car, laneY);
  }

  /// El hueco [index] del aparcamiento, junto a la calzada.
  Rect slot(int index) {
    final int columns = TrafficLaneView.slotsPerRow;
    final double slotWidth = (lot.width - 0.2 * car) / columns;
    final double slotHeight = math.min(1.3 * car, (lot.height - 0.2 * car) / 2);
    // Con dos hileras se llena primero la de arriba: así nadie pasa por
    // encima de un coche ya aparcado.
    final int rows = (slots / columns).ceil();
    final int fromRoad = rows - 1 - index ~/ columns;
    return Rect.fromLTWH(
      lot.left + 0.1 * car + (index % columns) * slotWidth,
      lot.bottom - 0.1 * car - (fromRoad + 1) * slotHeight,
      slotWidth,
      slotHeight,
    ).deflate(3);
  }
}

/// El aparcamiento y la acera, fuera de la calzada: crema con borde ámbar (7).
class _Lot extends StatelessWidget {
  const _Lot();

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: AppPalette.white.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppPalette.amber.withValues(alpha: 0.5), width: 2),
        ),
      );
}

/// La calzada: teal profundo al 15 % sobre crema, con bordes blancos, la
/// línea discontinua entre los dos carriles y la línea de parada (7).
class _Road extends StatelessWidget {
  const _Road(this.g);

  final _LaneGeometry g;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: Color.alphaBlend(AppPalette.deepTeal.withValues(alpha: 0.15), AppPalette.warmCream),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppPalette.white, width: 3),
        ),
        child: CustomPaint(painter: _RoadPainter(g)),
      );
}

class _RoadPainter extends CustomPainter {
  _RoadPainter(this.g);

  final _LaneGeometry g;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()..color = AppPalette.white;
    final double y = g.centerLine - g.road.top;
    final double dash = g.car * 0.5;
    final double thickness = math.max(3, g.car * 0.06);
    for (double x = dash / 2; x < size.width; x += dash * 2) {
      if (x + dash > g.zebra.left && x < g.zebra.right) continue;
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y - thickness / 2, dash, thickness), const Radius.circular(2)),
        paint,
      );
    }
    // La línea de parada, solo en el carril de la fila.
    canvas.drawRect(Rect.fromLTWH(g.stopX - thickness, 0, thickness * 2, y), paint);
  }

  @override
  bool shouldRepaint(_RoadPainter oldDelegate) => oldDelegate.g.car != g.car || oldDelegate.g.width != g.width;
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
