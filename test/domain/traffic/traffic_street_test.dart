import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:toddler_logic/domain/settings/game_difficulty.dart';
import 'package:toddler_logic/domain/traffic/traffic_cycle.dart';
import 'package:toddler_logic/domain/traffic/traffic_street.dart';
import 'package:toddler_logic/domain/vehicles/vehicle_catalog.dart';

Duration ms(int milliseconds) => Duration(milliseconds: milliseconds);

TrafficStreet street(GameDifficulty round,
        {List<Vehicle> cars = const [Vehicle.car, Vehicle.bus, Vehicle.taxi], int seed = 1}) =>
    TrafficStreet(cars: cars, rules: TrafficRules(round: round), random: Random(seed));

/// El primer instante desde [from] en que [lane] tiene la luz [light].
Duration firstTime(TrafficStreet street, LightPhase light, {int lane = 0, Duration from = Duration.zero}) {
  Duration time = from;
  while (street.schedule.lightAt(lane, time) != light) {
    time = street.schedule.spanAt(lane, time).end;
  }
  return time;
}

void main() {
  test('deal: distinct cars of the line, split between the lanes', () {
    final TrafficStreet one =
        TrafficStreet.deal(count: 5, rules: const TrafficRules(round: GameDifficulty.gold), random: Random(4));
    expect(one.queues.single, hasLength(5));
    expect(one.queues.single.toSet(), hasLength(5));
    expect(TrafficStreet.carsInLine, containsAll(one.queues.single));
    final TrafficStreet two =
        TrafficStreet.deal(count: 5, rules: const TrafficRules(round: GameDifficulty.diamond), random: Random(4));
    expect([two.queues[0].length, two.queues[1].length], [3, 2]);
    expect(() => TrafficStreet.deal(count: 0, rules: const TrafficRules(round: GameDifficulty.gold), random: Random(1)),
        throwsRangeError);
    expect(
        () => TrafficStreet(cars: const [], rules: const TrafficRules(round: GameDifficulty.gold), random: Random(1)),
        throwsArgumentError);
  });

  test('in red nothing moves; the third tap in the same red does not count (3.2)', () {
    final TrafficStreet s = street(GameDifficulty.bronze);
    expect(s.lightAt(0), LightPhase.red);
    expect([s.tap(0), s.tap(0), s.tap(0), s.tap(0)],
        [TrafficTap.rush, TrafficTap.rush, TrafficTap.ignored, TrafficTap.ignored]);
    expect(s.queues.single, hasLength(3));
    expect(s.crossing, isEmpty);
    expect(s.rushes, 2);
    expect(s.moves, 2);
    expect(s.isCalming(0), isTrue);
    // En el rojo siguiente se vuelve a contar.
    final Duration green = firstTime(s, LightPhase.green);
    s.advanceTo(green);
    expect(s.isCalming(0), isFalse);
    s.advanceTo(firstTime(s, LightPhase.red, from: green));
    expect(s.tap(0), TrafficTap.rush);
    expect(s.rushes, 3);
  });

  test('amber counts as red (P3)', () {
    final TrafficStreet s = street(GameDifficulty.gold);
    s.advanceTo(firstTime(s, LightPhase.amber));
    expect(s.tap(0), TrafficTap.rush);
    expect(s.crossing, isEmpty);
  });

  test('in green the first car leaves; another tap right after waits, without a rush', () {
    final TrafficStreet s = street(GameDifficulty.bronze);
    final Duration green = firstTime(s, LightPhase.green);
    s.advanceTo(green);
    expect(s.tap(0), TrafficTap.departed);
    expect(s.crossing.single.vehicle, Vehicle.car);
    s.advanceTo(green + ms(300));
    expect(s.tap(0), TrafficTap.tooSoon);
    s.advanceTo(green + TrafficRules.departureGap);
    expect(s.tap(0), TrafficTap.departed);
    expect(s.queues.single, [Vehicle.taxi]);
    expect(s.rushes, 0);
    expect(s.moves, 3);
    expect(s.crossing.first.progressAt(green + ms(600)), closeTo(0.5, 1e-9));
  });

  test('a car that left finishes crossing even if the light changes, then parks', () {
    final TrafficStreet s = street(GameDifficulty.bronze, cars: const [Vehicle.bus]);
    final Duration red = firstTime(s, LightPhase.red, from: firstTime(s, LightPhase.green));
    s.advanceTo(red - ms(100));
    expect(s.tap(0), TrafficTap.departed);
    s.advanceTo(red + ms(500));
    expect(s.lightAt(0), LightPhase.red);
    expect(s.crossing, hasLength(1));
    final List<CrossingCar> arrived = s.advanceTo(red + ms(1100));
    expect(arrived.single.vehicle, Vehicle.bus);
    expect(s.parked.single.vehicle, Vehicle.bus);
    expect(s.done, isTrue);
    expect(s.tap(0), TrafficTap.empty);
    expect(s.moves, 1);
    expect(() => s.advanceTo(ms(0)), throwsArgumentError);
  });

  test('the wait ring empties during the red, only up to ruby (3.4)', () {
    final TrafficStreet s = street(GameDifficulty.bronze);
    expect(s.waitProgress(0), 0);
    s.advanceTo(ms(1500));
    expect(s.waitProgress(0), closeTo(0.5, 1e-9));
    s.advanceTo(firstTime(s, LightPhase.green));
    expect(s.waitProgress(0), isNull);
    final TrafficStreet emerald = street(GameDifficulty.emerald);
    expect(emerald.waitProgress(0), isNull);
  });

  test('ducks cross only in red, wait for the street to be empty and finish before green', () {
    final TrafficStreet s = street(GameDifficulty.bronze, cars: const [Vehicle.car, Vehicle.bus]);
    // Primer rojo, con la calle vacía: cruzan de 0 a 3 s menos el margen.
    expect(s.ducksWalkOf(0, Duration.zero), (Duration.zero, ms(2700)));
    expect(s.ducksAt(0), 0);
    // Un coche que sale al final del verde retrasa a los patitos.
    final Duration red = firstTime(s, LightPhase.red, from: firstTime(s, LightPhase.green));
    s.advanceTo(red - ms(100));
    s.tap(0);
    expect(s.ducksWalkOf(0, red), (red + ms(1100), red + ms(2700)));
    s.advanceTo(red + ms(500));
    expect(s.ducksAt(0), isNull);
    s.advanceTo(red + ms(1900));
    expect(s.ducksAt(0), closeTo(0.5, 1e-9));
    s.advanceTo(firstTime(s, LightPhase.green, from: red));
    expect(s.ducksAt(0), isNull);
    expect(s.ducksWalkOf(0, s.now), isNull);
  });

  test('even in bronze, after a car that leaves at the very end of green, the ducks still fit', () {
    // Rojo de 3 s: el coche llega a 1,2 s y quedan 1,5 s menos el margen.
    final TrafficStreet s = street(GameDifficulty.bronze, cars: const [Vehicle.car, Vehicle.bus]);
    final Duration red = firstTime(s, LightPhase.red, from: firstTime(s, LightPhase.green));
    s.advanceTo(red - ms(1));
    s.tap(0);
    final (Duration start, Duration end) = s.ducksWalkOf(0, red)!;
    expect(start, red + ms(1199));
    expect(end - start, greaterThanOrEqualTo(TrafficStreet.ducksShortestWalk));
  });

  test('random play: a duck and a car are never on the crossing of the same lane at once', () {
    for (final GameDifficulty round in GameDifficulty.values) {
      for (int seed = 0; seed < 10; seed++) {
        final TrafficStreet s = TrafficStreet.deal(count: 6, rules: TrafficRules(round: round), random: Random(seed));
        final Random child = Random(seed + 100);
        for (Duration time = Duration.zero; time < ms(90000) && !s.done; time += ms(100)) {
          s.advanceTo(time);
          if (child.nextInt(4) == 0) s.tap(child.nextInt(s.lanes));
          for (int lane = 0; lane < s.lanes; lane++) {
            if (s.ducksAt(lane) != null) {
              expect(s.lightAt(lane), LightPhase.red, reason: '${round.name} $seed $time');
              expect(s.crossing.where((car) => car.lane == lane), isEmpty, reason: '${round.name} $seed $time');
            }
          }
        }
        expect(s.done, isTrue, reason: '${round.name} seed $seed: every car parks');
        expect(s.parked, hasLength(6));
      }
    }
  });

  test('TrafficTap.isMove', () {
    expect(TrafficTap.values.where((tap) => tap.isMove), [TrafficTap.departed, TrafficTap.tooSoon, TrafficTap.rush]);
  });
}
