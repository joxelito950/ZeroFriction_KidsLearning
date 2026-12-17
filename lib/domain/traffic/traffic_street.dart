/// La calle del juego «Semáforo» (HU-056 3.2): la fila de coches de cada
/// carril, los que cruzan y los aparcados, los toques en rojo, los patitos y
/// lo que pasa para distraer.
/// Es pura: la pantalla le dice qué hora es ([advanceTo]) y qué carril se
/// tocó ([tap]); no tiene reloj.
library;

import 'dart:math';

import '../vehicles/vehicle_catalog.dart';
import 'traffic_cycle.dart';

/// Qué pasó con un toque.
enum TrafficTap {
  /// En verde: el primer coche de la fila arranca.
  departed,

  /// En verde, pero el coche anterior acaba de salir: se espera un poco, sin
  /// que cuente como prisa.
  tooSoon,

  /// En rojo o ámbar: el coche no se mueve y cuenta como prisa (P5).
  rush,

  /// Desde el tercer toque seguido en un mismo rojo: no cuenta (3.2).
  ignored,

  /// No queda nadie en la fila de ese carril.
  empty;

  /// Cuenta como movimiento (HU-039): todos menos los que no cuentan.
  bool get isMove => this == departed || this == tooSoon || this == rush;
}

/// Un coche que salió de su fila en [departedAt].
/// Lo que pasa por la calle para distraer (4.2): solo pasa; nunca cambia el
/// semáforo ni se puede tocar.
enum TrafficPasser {
  /// Un pájaro que cruza volando, rápido (rubí).
  bird(Duration(milliseconds: 2500)),

  /// Una mariposa que cruza despacio, ondulando (rubí).
  butterfly(Duration(seconds: 4)),

  /// Una pelota que rueda por la acera (esmeralda).
  ball(Duration(seconds: 3));

  const TrafficPasser(this.duration);

  /// Lo que tarda en cruzar la calle.
  final Duration duration;
}

/// Una distracción que pasa desde [start].
final class TrafficPass {
  const TrafficPass(this.passer, this.start);

  final TrafficPasser passer;
  final Duration start;

  Duration get end => start + passer.duration;

  /// Cuánto ha cruzado en [time], de 0 a 1, o `null` si no está.
  double? progressAt(Duration time) =>
      time < start || time >= end ? null : (time - start).inMicroseconds / passer.duration.inMicroseconds;

  @override
  bool operator ==(Object other) => other is TrafficPass && other.passer == passer && other.start == start;

  @override
  int get hashCode => Object.hash(passer, start);

  @override
  String toString() => 'TrafficPass(${passer.name}, $start)';
}

final class CrossingCar {
  const CrossingCar({required this.vehicle, required this.lane, required this.departedAt});

  final Vehicle vehicle;
  final int lane;
  final Duration departedAt;

  Duration get arrivesAt => departedAt + TrafficRules.crossing;

  /// Cuánto ha cruzado, de 0 a 1.
  double progressAt(Duration time) =>
      ((time - departedAt).inMicroseconds / TrafficRules.crossing.inMicroseconds).clamp(0.0, 1.0);
}

final class TrafficStreet {
  TrafficStreet({required List<Vehicle> cars, required this.rules, required Random random})
      : schedule = TrafficSchedule(rules, random),
        queues = List.generate(rules.lanes, (_) => <Vehicle>[]),
        _lastDeparture = List.filled(rules.lanes, null),
        _rushStop = List.filled(rules.lanes, null),
        _rushesInStop = List.filled(rules.lanes, 0) {
    if (cars.isEmpty) throw ArgumentError.value(cars, 'cars', 'at least one car');
    // Los coches se reparten por turnos entre los carriles.
    for (int i = 0; i < cars.length; i++) {
      queues[i % rules.lanes].add(cars[i]);
    }
  }

  /// Los coches de fila: los de calle de `Vehicle` que se ven de lado (sección
  /// 5). Sin 🚙, que no está en el catálogo de HU-052.
  static const List<Vehicle> carsInLine = [
    Vehicle.car,
    Vehicle.taxi,
    Vehicle.bus,
    Vehicle.minibus,
    Vehicle.police,
    Vehicle.ambulance,
    Vehicle.fireEngine,
    Vehicle.truck,
    Vehicle.lorry,
    Vehicle.tractor,
  ];

  /// Un tablero de [count] coches distintos, sorteados con [random].
  factory TrafficStreet.deal({required int count, required TrafficRules rules, required Random random}) {
    RangeError.checkValueInInterval(count, 1, carsInLine.length, 'count');
    final List<Vehicle> cars = [...carsInLine]..shuffle(random);
    return TrafficStreet(cars: cars.take(count).toList(), rules: rules, random: random);
  }

  final TrafficRules rules;
  final TrafficSchedule schedule;

  /// La fila de cada carril; el primero es el que sale.
  final List<List<Vehicle>> queues;

  final List<CrossingCar> crossing = [];
  final List<CrossingCar> parked = [];

  final List<Duration?> _lastDeparture;

  /// La espera en la que se contaron los últimos toques de cada carril.
  final List<LightSpan?> _rushStop;
  final List<int> _rushesInStop;

  Duration _now = Duration.zero;
  int rushes = 0;
  int moves = 0;

  /// Lo que tardan los patitos en cruzar, como mucho y como poco (3.1).
  static const Duration ducksWalk = Duration(seconds: 3);
  static const Duration ducksShortestWalk = Duration(milliseconds: 1500);

  /// Los patitos terminan antes de que se ponga verde (3.2).
  static const Duration ducksMargin = Duration(milliseconds: 300);

  Duration get now => _now;

  int get lanes => rules.lanes;

  /// Todos los coches aparcados: el tablero está superado.
  bool get done => crossing.isEmpty && queues.every((queue) => queue.isEmpty);

  LightPhase lightAt(int lane) => schedule.lightAt(lane, _now);

  /// Pasa el tiempo hasta [time]: los coches que terminan de cruzar aparcan.
  /// Devuelve los que aparcaron ahora.
  List<CrossingCar> advanceTo(Duration time) {
    if (time < _now) throw ArgumentError.value(time, 'time', 'the street never goes back in time');
    _now = time;
    final List<CrossingCar> arrived = [
      for (final CrossingCar car in crossing)
        if (car.arrivesAt <= time) car
    ];
    crossing.removeWhere(arrived.contains);
    parked.addAll(arrived);
    return arrived;
  }

  /// El niño toca un coche de la fila de [lane]: si está en verde, sale el
  /// primero. Un coche que ya salió termina de cruzar aunque cambie la luz.
  TrafficTap tap(int lane) {
    final TrafficTap outcome = _tap(lane);
    if (outcome.isMove) moves++;
    if (outcome == TrafficTap.rush) rushes++;
    return outcome;
  }

  TrafficTap _tap(int lane) {
    RangeError.checkValidIndex(lane, queues, 'lane');
    final List<Vehicle> queue = queues[lane];
    if (queue.isEmpty) return TrafficTap.empty;
    final LightSpan? stop = schedule.stopAt(lane, _now);
    if (stop == null) {
      final Duration? last = _lastDeparture[lane];
      if (last != null && _now - last < TrafficRules.departureGap) return TrafficTap.tooSoon;
      crossing.add(CrossingCar(vehicle: queue.removeAt(0), lane: lane, departedAt: _now));
      _lastDeparture[lane] = _now;
      return TrafficTap.departed;
    }
    if (_rushStop[lane] == stop) {
      _rushesInStop[lane]++;
    } else {
      _rushStop[lane] = stop;
      _rushesInStop[lane] = 1;
    }
    return _rushesInStop[lane] >= 3 ? TrafficTap.ignored : TrafficTap.rush;
  }

  /// Toques seguidos en la espera actual de [lane]: desde el tercero, el
  /// semáforo hace un pulso lento (3.2).
  bool isCalming(int lane) {
    final LightSpan? stop = schedule.stopAt(lane, _now);
    return stop != null && _rushStop[lane] == stop && _rushesInStop[lane] >= 3;
  }

  /// Cuánto se ha vaciado el anillo de espera de [lane], de 0 a 1, o `null`
  /// en verde o en las rondas sin anillo (3.4).
  double? waitProgress(int lane) {
    if (!rules.waitRing) return null;
    final LightSpan? stop = schedule.stopAt(lane, _now);
    if (stop == null) return null;
    return (_now - stop.start).inMicroseconds / stop.length.inMicroseconds;
  }

  /// Los patitos en el paso de cebra de [lane]: cuánto han cruzado, de 0 a 1,
  /// o `null` si no están. Solo cruzan en rojo, con la calle vacía, y terminan
  /// antes del verde: nunca coinciden con un coche (3.2). Si el rojo no da
  /// para cruzar despacio, esperan al siguiente.
  double? ducksAt(int lane) {
    final (Duration, Duration)? walk = ducksWalkOf(lane, _now);
    if (walk == null) return null;
    final (Duration start, Duration end) = walk;
    if (_now < start || _now >= end) return null;
    return (_now - start).inMicroseconds / (end - start).inMicroseconds;
  }

  /// Una distracción empieza como muy tarde este tiempo antes del verde.
  static const Duration passLatestStart = Duration(milliseconds: 500);

  /// La distracción del rojo [red] de [lane], o `null` si la ronda no tiene
  /// (hasta oro). Cada rojo trae una, sorteada con su propio principio: así es
  /// determinista sin tocar el sorteo de las luces. Empieza en algún momento
  /// del rojo y puede seguir pasando ya en verde.
  TrafficPass? passOf(int lane, LightSpan red) {
    final List<TrafficDistraction> extras = [
      for (final TrafficDistraction kind in TrafficDistraction.values)
        if (kind != TrafficDistraction.ducks && rules.distractions.contains(kind)) kind,
    ];
    if (extras.isEmpty) return null;
    final Random random = Random(red.start.inMilliseconds * 31 + lane);
    final TrafficPasser passer = switch (extras[random.nextInt(extras.length)]) {
      TrafficDistraction.ball => TrafficPasser.ball,
      _ => random.nextBool() ? TrafficPasser.bird : TrafficPasser.butterfly,
    };
    final Duration room = red.end - red.start - passLatestStart;
    final int steps = max(1, room.inMilliseconds ~/ TrafficRules.step.inMilliseconds + 1);
    return TrafficPass(passer, red.start + TrafficRules.step * random.nextInt(steps));
  }

  /// Lo que pasa ahora por [lane], con cuánto ha cruzado: la distracción de
  /// este rojo o la del anterior, que puede seguir pasando en verde.
  List<(TrafficPasser, double)> passersAt(int lane) {
    final List<(TrafficPasser, double)> passing = [];
    Duration probe = _now;
    for (int reds = 0; reds < 2;) {
      final LightSpan span = schedule.spanAt(lane, probe);
      if (span.light == LightPhase.red) {
        reds++;
        final TrafficPass? pass = passOf(lane, span);
        final double? progress = pass?.progressAt(_now);
        if (progress != null) passing.add((pass!.passer, progress));
      }
      if (span.start == Duration.zero) break;
      probe = span.start - const Duration(milliseconds: 1);
    }
    return passing;
  }

  /// Cuándo cruzan los patitos en la espera de [lane] en la que cae [time].
  (Duration, Duration)? ducksWalkOf(int lane, Duration time) {
    final LightSpan? red = schedule.redOf(lane, time);
    if (red == null) return null;
    Duration start = red.start;
    // Esperan a que llegue el último coche que salió antes de este rojo.
    for (final CrossingCar car in [...crossing, ...parked]) {
      if (car.lane == lane && car.departedAt < red.start && car.arrivesAt > start) start = car.arrivesAt;
    }
    final Duration available = red.end - ducksMargin - start;
    if (available < ducksShortestWalk) return null;
    return (start, start + (available < ducksWalk ? available : ducksWalk));
  }
}
