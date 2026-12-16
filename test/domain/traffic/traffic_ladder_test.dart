import 'package:flutter_test/flutter_test.dart';
import 'package:toddler_logic/domain/progress/round_ladder.dart';
import 'package:toddler_logic/domain/settings/game_difficulty.dart';
import 'package:toddler_logic/domain/traffic/traffic_cycle.dart';
import 'package:toddler_logic/domain/traffic/traffic_ladder.dart';

void main() {
  test('cars per level (table 4.1)', () {
    expect([for (int level = 1; level <= 8; level++) TrafficLadder.carsAt(level)], [2, 3, 3, 4, 4, 5, 5, 6]);
    expect(TrafficLadder.maxLevel, 8);
    expect(() => TrafficLadder.carsAt(0), throwsRangeError);
    expect(() => TrafficLadder.carsAt(9), throwsRangeError);
  });

  test('without Premium or an edition, up to silver (section 8)', () {
    for (final GameDifficulty round in GameDifficulty.values) {
      final GameDifficulty free = TrafficLadder.playableRound(round, premium: false, edition: false);
      expect(free, round.index <= GameDifficulty.silver.index ? round : GameDifficulty.silver);
      expect(TrafficLadder.playableRound(round, premium: true, edition: false), round);
      expect(TrafficLadder.playableRound(round, premium: false, edition: true), round);
    }
  });

  test('slack goes from 1.5 in gold to 1.2 in diamond', () {
    expect(TrafficLadder.slack(GameDifficulty.gold), 1.5);
    expect(TrafficLadder.slack(GameDifficulty.diamond), closeTo(1.2, 1e-9));
    expect(TrafficLadder.slack(GameDifficulty.bronze), 1.5);
  });

  test('the limit always leaves at least one whole cycle to spare (4.2)', () {
    for (final GameDifficulty round in GameDifficulty.values) {
      for (final bool slow in [false, true]) {
        final TrafficRules rules = TrafficRules(round: round, slow: slow);
        for (int level = 2; level <= 8; level++) {
          final int cars = TrafficLadder.carsAt(level);
          final int cycles = ((cars / rules.lanes).ceil() / rules.carsPerGreen).ceil();
          final Duration limit = TrafficLadder.limitFor(rules, cars);
          expect(limit, greaterThanOrEqualTo(rules.longestCycle * (cycles + 1)), reason: '${round.name} $level');
          expect(limit, greaterThanOrEqualTo(rules.longestCycle * cycles * TrafficLadder.slack(round)));
          expect(limit.inMilliseconds % 1000, 0);
          expect(TrafficLadder.rounds(slow: slow).limitFor(round, level), limit);
        }
      }
    }
    // Oro, nivel 2: 3 coches caben en un verde; ciclo de 10 s → 20 s.
    expect(TrafficLadder.limitFor(const TrafficRules(round: GameDifficulty.gold), 3), const Duration(seconds: 20));
    // Diamante, nivel 8: 3 coches por carril, uno por verde; ciclo de 11 s → 44 s.
    expect(TrafficLadder.limitFor(const TrafficRules(round: GameDifficulty.diamond), 6), const Duration(seconds: 44));
  });

  test('the round ladder: 8 levels, tutorial without time, slow doubles', () {
    final RoundLadder ladder = TrafficLadder.rounds();
    expect(ladder.levels, 8);
    expect(ladder.limitFor(GameDifficulty.gold, 1), isNull);
    expect(TrafficLadder.rounds(slow: true).limitFor(GameDifficulty.gold, 2)!,
        greaterThan(ladder.limitFor(GameDifficulty.gold, 2)!));
  });

  test('stars by rushes (P5)', () {
    // 4 coches: 3★ hasta 2 prisas, 2★ hasta 4, 1★ con más.
    expect(
        [for (int rushes = 0; rushes <= 5; rushes++) TrafficStars.forWin(cars: 4, rushes: rushes)], [3, 3, 3, 2, 2, 1]);
    // 3 coches: N ÷ 2 hacia arriba es 2.
    expect(TrafficStars.forWin(cars: 3, rushes: 2), 3);
    expect(TrafficStars.forWin(cars: 3, rushes: 3), 2);
    expect(() => TrafficStars.forWin(cars: 0, rushes: 0), throwsRangeError);
    expect(() => TrafficStars.forWin(cars: 2, rushes: -1), throwsRangeError);
  });
}
