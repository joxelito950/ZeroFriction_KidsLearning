import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:toddler_logic/domain/settings/game_difficulty.dart';
import 'package:toddler_logic/domain/traffic/traffic_cycle.dart';

Duration ms(int milliseconds) => Duration(milliseconds: milliseconds);

/// Todas las luces de [lane] hasta [until].
List<LightSpan> spansOf(TrafficSchedule schedule, int lane, Duration until) {
  final List<LightSpan> spans = [];
  Duration time = Duration.zero;
  while (time < until) {
    final LightSpan span = schedule.spanAt(lane, time);
    spans.add(span);
    time = span.end;
  }
  return spans;
}

void main() {
  group('TrafficRules (table 4.2)', () {
    test('green, red and amber of every round', () {
      final Map<GameDifficulty, (int, int, int, int)> table = {
        GameDifficulty.bronze: (5000, 3000, 3000, 0),
        GameDifficulty.silver: (4000, 4000, 4000, 0),
        GameDifficulty.gold: (4000, 4000, 5000, 1000),
        GameDifficulty.ruby: (3500, 4000, 6000, 1000),
        GameDifficulty.emerald: (3000, 3000, 6000, 1000),
        GameDifficulty.sapphire: (3000, 3000, 7000, 1000),
        GameDifficulty.obsidian: (2500, 3000, 7000, 1000),
        GameDifficulty.diamond: (2000, 3000, 8000, 1000),
      };
      for (final MapEntry<GameDifficulty, (int, int, int, int)> row in table.entries) {
        final TrafficRules rules = TrafficRules(round: row.key);
        final (int green, int redMin, int redMax, int amber) = row.value;
        expect([rules.green, rules.redMin, rules.redMax, rules.amber], [ms(green), ms(redMin), ms(redMax), ms(amber)],
            reason: row.key.name);
      }
    });

    test('ring up to ruby, distractions, two lanes from obsidian, time from gold', () {
      final List<TrafficRules> all = [for (final round in GameDifficulty.values) TrafficRules(round: round)];
      expect([for (final rules in all) rules.waitRing], [true, true, true, true, false, false, false, false]);
      expect([for (final rules in all) rules.lanes], [1, 1, 1, 1, 1, 1, 2, 2]);
      expect([for (final rules in all) rules.timed], [false, false, true, true, true, true, true, true]);
      expect(all[0].distractions, {TrafficDistraction.ducks});
      expect(all[3].distractions, {TrafficDistraction.ducks, TrafficDistraction.birdOrButterfly});
      expect(all[4].distractions, {TrafficDistraction.ducks, TrafficDistraction.ball});
      for (final rules in all.skip(5)) {
        expect(rules.distractions, TrafficDistraction.values.toSet());
      }
      expect(const TrafficRules(round: GameDifficulty.diamond, timerDisabled: true).timed, isFalse);
    });

    test('with the screen reader every light lasts twice as long (section 6)', () {
      for (final GameDifficulty round in GameDifficulty.values) {
        final TrafficRules normal = TrafficRules(round: round);
        final TrafficRules slow = TrafficRules(round: round, slow: true);
        expect(slow.green, normal.green * 2);
        expect(slow.redMin, normal.redMin * 2);
        expect(slow.redMax, normal.redMax * 2);
        expect(slow.amber, normal.amber * 2);
        expect(slow, isNot(normal));
        expect(slow, TrafficRules(round: round, slow: true));
        expect(slow.hashCode, TrafficRules(round: round, slow: true).hashCode);
      }
    });

    test('cars per green and the longest cycle', () {
      expect(const TrafficRules(round: GameDifficulty.bronze).carsPerGreen, 4);
      expect(const TrafficRules(round: GameDifficulty.diamond).carsPerGreen, 1);
      expect(const TrafficRules(round: GameDifficulty.gold).longestCycle, ms(10000));
    });
  });

  group('TrafficSchedule with one lane', () {
    test('starts in red, then green, amber from gold, red… with no gaps', () {
      for (final GameDifficulty round in GameDifficulty.values.where((round) => round.index < 6)) {
        final TrafficRules rules = TrafficRules(round: round);
        final List<LightSpan> spans = spansOf(TrafficSchedule(rules, Random(round.index)), 0, ms(120000));
        expect(spans.first.light, LightPhase.red);
        expect(spans.first.start, Duration.zero);
        final List<LightPhase> pattern = rules.amber > Duration.zero
            ? [LightPhase.red, LightPhase.green, LightPhase.amber]
            : [LightPhase.red, LightPhase.green];
        for (int i = 0; i < spans.length; i++) {
          expect(spans[i].light, pattern[i % pattern.length], reason: '${round.name} #$i');
          if (i > 0) expect(spans[i].start, spans[i - 1].end);
          switch (spans[i].light) {
            case LightPhase.green:
              expect(spans[i].length, rules.green);
            case LightPhase.amber:
              expect(spans[i].length, rules.amber);
            case LightPhase.red:
              expect(spans[i].length.inMilliseconds,
                  inInclusiveRange(rules.redMin.inMilliseconds, rules.redMax.inMilliseconds),
                  reason: '${round.name} #$i');
              expect(spans[i].length.inMilliseconds % TrafficRules.step.inMilliseconds, 0);
          }
        }
      }
    });

    test('bronze and silver have a fixed red; from gold it changes with the seed', () {
      final List<LightSpan> bronze =
          spansOf(TrafficSchedule(const TrafficRules(round: GameDifficulty.bronze), Random(1)), 0, ms(60000));
      expect(bronze.where((span) => span.light == LightPhase.red).map((span) => span.length).toSet(), {ms(3000)});
      final List<LightSpan> ruby =
          spansOf(TrafficSchedule(const TrafficRules(round: GameDifficulty.ruby), Random(1)), 0, ms(120000));
      expect(
          ruby.where((span) => span.light == LightPhase.red).map((span) => span.length).toSet().length, greaterThan(1));
    });

    test('the same seed gives the same lights (deterministic, 4.2)', () {
      const TrafficRules rules = TrafficRules(round: GameDifficulty.sapphire);
      expect(spansOf(TrafficSchedule(rules, Random(7)), 0, ms(90000)),
          spansOf(TrafficSchedule(rules, Random(7)), 0, ms(90000)));
    });

    test('a wait is the amber and the red together; redOf leaves out the amber', () {
      final TrafficSchedule schedule = TrafficSchedule(const TrafficRules(round: GameDifficulty.gold), Random(3));
      final List<LightSpan> spans = spansOf(schedule, 0, ms(60000));
      final LightSpan green = spans[1];
      final LightSpan amber = spans[2];
      final LightSpan red = spans[3];
      expect(schedule.stopAt(0, green.start), isNull);
      expect(schedule.redOf(0, green.start), isNull);
      final LightSpan stop = LightSpan(LightPhase.red, amber.start, spans[4].start);
      expect(schedule.stopAt(0, amber.start), stop);
      expect(schedule.stopAt(0, red.end - ms(1)), stop);
      expect(schedule.redOf(0, amber.start), red);
      // La primera espera es solo rojo.
      expect(schedule.stopAt(0, Duration.zero), LightSpan(LightPhase.red, Duration.zero, green.start));
      expect(schedule.lightAt(0, amber.start), LightPhase.amber);
    });

    test('asking far ahead or out of range', () {
      final TrafficSchedule schedule = TrafficSchedule(const TrafficRules(round: GameDifficulty.bronze), Random(1));
      expect(schedule.spanAt(0, ms(600000)).contains(ms(600000)), isTrue);
      expect(() => schedule.spanAt(1, Duration.zero), throwsRangeError);
      expect(() => schedule.spanAt(0, ms(-1)), throwsRangeError);
      expect(LightSpan(LightPhase.red, Duration.zero, ms(1)).toString(), contains('red'));
      expect(LightSpan(LightPhase.red, Duration.zero, ms(1)).hashCode,
          LightSpan(LightPhase.red, Duration.zero, ms(1)).hashCode);
    });
  });

  group('TrafficSchedule with two lanes (obsidian and diamond)', () {
    for (final GameDifficulty round in [GameDifficulty.obsidian, GameDifficulty.diamond]) {
      test('${round.name}: never both green, and each red within its range', () {
        final TrafficRules rules = TrafficRules(round: round);
        for (int seed = 0; seed < 20; seed++) {
          final TrafficSchedule schedule = TrafficSchedule(rules, Random(seed));
          for (Duration time = Duration.zero; time < ms(180000); time += ms(50)) {
            final bool both =
                schedule.lightAt(0, time) == LightPhase.green && schedule.lightAt(1, time) == LightPhase.green;
            expect(both, isFalse, reason: 'seed $seed at $time');
          }
          for (final int lane in [0, 1]) {
            final List<LightSpan> reds = [
              for (final LightSpan span in spansOf(schedule, lane, ms(180000)).skip(1))
                if (span.light == LightPhase.red) span,
            ];
            expect(reds, isNotEmpty);
            for (final LightSpan red in reds) {
              expect(
                  red.length.inMilliseconds, inInclusiveRange(rules.redMin.inMilliseconds, rules.redMax.inMilliseconds),
                  reason: 'seed $seed lane $lane $red');
            }
          }
        }
      });
    }

    test('the lanes take turns, lane 0 first', () {
      final TrafficSchedule schedule = TrafficSchedule(const TrafficRules(round: GameDifficulty.obsidian), Random(2));
      final LightSpan first0 = spansOf(schedule, 0, ms(30000)).firstWhere((span) => span.light == LightPhase.green);
      final LightSpan first1 = spansOf(schedule, 1, ms(30000)).firstWhere((span) => span.light == LightPhase.green);
      expect(first0.start, const TrafficRules(round: GameDifficulty.obsidian).redMin);
      expect(first1.start, greaterThanOrEqualTo(first0.end));
    });
  });
}
