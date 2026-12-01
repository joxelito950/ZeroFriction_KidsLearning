import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:toddler_logic/domain/counting/counting_catalog.dart';
import 'package:toddler_logic/domain/counting/counting_ladder.dart';
import 'package:toddler_logic/domain/pairs/pair_board.dart';
import 'package:toddler_logic/domain/settings/game_difficulty.dart';

/// «¿Cuántos hay?» (HU-026): contenido, plantillas, reglas por ronda y sorteo.
void main() {
  group('content (5)', () {
    test('20 objects, every theme with at least 3, no ZWJ, none that looks like several', () {
      expect(CountObject.values, hasLength(20));
      for (final CountTheme theme in CountTheme.values) {
        expect(CountObject.ofTheme(theme).length, greaterThanOrEqualTo(3), reason: theme.name);
      }
      for (final CountObject object in CountObject.values) {
        expect(object.symbol.contains('‍'), isFalse);
        expect(object.symbol.runes.length, lessThanOrEqualTo(2));
      }
      for (final String several in ['🍒', '🍇', '👀', '👣', '🍡', '🐾']) {
        expect(CountObject.values.map((object) => object.symbol), isNot(contains(several)));
      }
    });
  });

  group('templates (3.4)', () {
    test('from 1 to 6: inside the card, no overlaps and at least 30 % of the object apart', () {
      const double half = CountTemplates.objectFraction / 2;
      const double minDistance = CountTemplates.objectFraction * (1 + CountTemplates.minGap);
      for (final CountPattern pattern in CountPattern.values) {
        for (var variant = 0; variant < CountTemplates.scatteredVariants; variant++) {
          for (var quantity = 1; quantity <= 6; quantity++) {
            final List<(double, double)> points = CountTemplates.positions(pattern, quantity, variant: variant);
            expect(points, hasLength(quantity));
            for (final (double x, double y) in points) {
              expect(x - half >= 0 && x + half <= 1 && y - half >= 0 && y + half <= 1, isTrue,
                  reason: '${pattern.name}/$variant $quantity');
            }
            for (var a = 0; a < points.length; a++) {
              for (var b = a + 1; b < points.length; b++) {
                // Cuadrados que no se tocan: basta con que se separen en un eje.
                final double dx = (points[a].$1 - points[b].$1).abs();
                final double dy = (points[a].$2 - points[b].$2).abs();
                expect(max(dx, dy), greaterThanOrEqualTo(minDistance - 1e-9),
                    reason: '${pattern.name}/$variant $quantity: $a and $b');
              }
            }
          }
        }
      }
    });
  });

  test('rows have at most 3 per line (2026-11-30); dice, row and scattered look different up to 5', () {
    for (var quantity = 1; quantity <= 6; quantity++) {
      final List<(double, double)> row = CountTemplates.positions(CountPattern.row, quantity);
      final Map<double, int> perLine = {};
      for (final (_, double y) in row) {
        perLine[y] = (perLine[y] ?? 0) + 1;
      }
      expect(perLine.values.every((count) => count <= 3), isTrue, reason: '$quantity');
    }
    for (var quantity = 2; quantity <= 5; quantity++) {
      expect(CountTemplates.positions(CountPattern.row, quantity),
          isNot(CountTemplates.positions(CountPattern.dice, quantity)));
      expect(CountTemplates.positions(CountPattern.scattered, quantity),
          isNot(CountTemplates.positions(CountPattern.dice, quantity)));
    }
  });

  group('CountingRules (4.2)', () {
    test('quantities up to 3 in bronze, 4 in silver, 5 from gold and 6 only in diamond', () {
      expect(
        [for (final GameDifficulty round in GameDifficulty.values) CountingRules(round: round, level: 8).maxQuantity],
        [3, 4, 5, 5, 5, 5, 5, 6],
      );
    });

    test('the pairs never go over the quantities of the round', () {
      expect(const CountingRules(round: GameDifficulty.bronze, level: 8).pairs, 3);
      expect(const CountingRules(round: GameDifficulty.silver, level: 8).pairs, 4);
      expect(const CountingRules(round: GameDifficulty.gold, level: 8).pairs, 5);
      expect(const CountingRules(round: GameDifficulty.gold, level: 1).pairs, 2);
    });

    test('objects: the same, then same theme, then unrelated, mixed only in diamond', () {
      expect(
        [for (final GameDifficulty round in GameDifficulty.values) CountingRules(round: round, level: 4).objects],
        [
          CountObjects.same,
          CountObjects.same,
          CountObjects.sameTheme,
          CountObjects.sameTheme,
          CountObjects.unrelated,
          CountObjects.unrelated,
          CountObjects.unrelated,
          CountObjects.mixed,
        ],
      );
    });

    test('time from gold, per pair; without Premium, bronze and silver', () {
      expect(const CountingRules(round: GameDifficulty.silver, level: 4).timed, isFalse);
      expect(const CountingRules(round: GameDifficulty.gold, level: 4).timed, isTrue);
      expect(CountingLadder.timeLimitsFor(GameDifficulty.gold).last, const Duration(seconds: 5 * 12));
      expect(CountingLadder.playableRound(GameDifficulty.ruby, premium: false), GameDifficulty.silver);
    });
  });

  group('CountingBoard.pick', () {
    for (final GameDifficulty round in GameDifficulty.values) {
      test('${round.name}: every quantity exactly twice, within the round, with its objects', () {
        var seed = 0;
        for (var level = 1; level <= CountingLadder.maxLevel; level++) {
          final CountingRules rules = CountingRules(round: round, level: level);
          for (var i = 0; i < 200; i++, seed++) {
            final PairBoard<CountGroup> board = CountingBoard.pick(Random(seed), rules);
            final String why = '${round.name} level $level seed $seed';
            expect(board.pairs, rules.pairs, reason: why);
            final Map<int, List<PairCard<CountGroup>>> byQuantity = {};
            for (final PairCard<CountGroup> card in board.cards) {
              byQuantity.putIfAbsent(card.content.quantity, () => []).add(card);
              expect(card.content.quantity, inInclusiveRange(1, rules.maxQuantity), reason: why);
              expect(card.content.uniform || rules.objects == CountObjects.mixed, isTrue, reason: '$why: mixing');
            }
            for (final List<PairCard<CountGroup>> cards in byQuantity.values) {
              expect(cards, hasLength(2), reason: '$why: each quantity twice');
              expect(board.matches(cards[0].id, cards[1].id), isTrue, reason: why);
            }
            final List<(CountGroup, CountGroup)> pairs = [
              for (final PairCard<CountGroup> card in board.cards.where((card) => card.id.endsWith('-a')))
                (card.content, board.card(board.partnerOf(card.id)!).content),
            ];
            switch (rules.objects) {
              case CountObjects.same:
                expect(board.cards.map((card) => card.content.objects.first).toSet(), hasLength(1), reason: why);
              case CountObjects.sameTheme:
                expect(board.cards.map((card) => card.content.objects.first.theme).toSet(), hasLength(1), reason: why);
                for (final (CountGroup a, CountGroup b) in pairs) {
                  expect(a.objects.first, isNot(b.objects.first), reason: '$why: two different objects');
                }
              case CountObjects.unrelated || CountObjects.mixed:
                for (final (CountGroup a, CountGroup b) in pairs) {
                  final CountGroup plain = a.uniform ? a : b;
                  final CountGroup other = a.uniform ? b : a;
                  expect(other.objects.every((object) => object.theme != plain.objects.first.theme), isTrue,
                      reason: '$why: unrelated themes');
                }
            }
          }
        }
      });
    }

    test('layouts: dice up to ruby, dice and row in emerald, either in sapphire, scattered after', () {
      Set<CountPattern> patterns(GameDifficulty round) => {
            for (var seed = 0; seed < 100; seed++)
              for (final PairCard<CountGroup> card
                  in CountingBoard.pick(Random(seed), CountingRules(round: round, level: 5)).cards)
                card.content.pattern,
          };
      expect(patterns(GameDifficulty.ruby), {CountPattern.dice});
      expect(patterns(GameDifficulty.sapphire), {CountPattern.dice, CountPattern.row});
      expect(patterns(GameDifficulty.obsidian), {CountPattern.scattered});
      for (var seed = 0; seed < 100; seed++) {
        final PairBoard<CountGroup> board =
            CountingBoard.pick(Random(seed), const CountingRules(round: GameDifficulty.emerald, level: 5));
        for (final PairCard<CountGroup> card in board.cards.where((card) => card.id.endsWith('-a'))) {
          final CountPattern partner = board.card(board.partnerOf(card.id)!).content.pattern;
          expect({card.content.pattern, partner}, {CountPattern.dice, CountPattern.row}, reason: 'seed $seed');
        }
      }
    });

    test('bronze avoids neighbouring quantities: two pairs are always 1 and 3', () {
      for (var seed = 0; seed < 100; seed++) {
        final PairBoard<CountGroup> board =
            CountingBoard.pick(Random(seed), const CountingRules(round: GameDifficulty.bronze, level: 2));
        expect(board.cards.map((card) => card.content.quantity).toSet(), {1, 3});
      }
    });

    test('sapphire puts 3, 4 and 5 together; diamond has 6 and mixed cards', () {
      var six = false;
      var mixed = false;
      for (var seed = 0; seed < 300; seed++) {
        final Set<int> sapphire =
            CountingBoard.pick(Random(seed), const CountingRules(round: GameDifficulty.sapphire, level: 4))
                .cards
                .map((card) => card.content.quantity)
                .toSet();
        expect(sapphire, {3, 4, 5});
        final PairBoard<CountGroup> diamond =
            CountingBoard.pick(Random(seed), const CountingRules(round: GameDifficulty.diamond, level: 8));
        six |= diamond.cards.any((card) => card.content.quantity == 6);
        mixed |= diamond.cards.any((card) => !card.content.uniform);
      }
      expect(six, isTrue);
      expect(mixed, isTrue);
    });
  });
}
