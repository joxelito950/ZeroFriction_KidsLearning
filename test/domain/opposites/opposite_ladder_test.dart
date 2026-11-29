import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:toddler_logic/domain/opposites/opposite_catalog.dart';
import 'package:toddler_logic/domain/opposites/opposite_ladder.dart';
import 'package:toddler_logic/domain/pairs/pair_board.dart';
import 'package:toddler_logic/domain/settings/game_difficulty.dart';

/// «Opuestos» (HU-036 entrega 2): catálogo, reglas por ronda y sorteo.
void main() {
  group('OppositeCatalog (5.1)', () {
    test('every card is in exactly one pair; no ZWJ; at most one variation selector', () {
      final List<OppositeCard> cards = [
        for (final OppositePair pair in OppositeCatalog.pairs) ...[pair.first, pair.second],
      ];
      expect(cards.toSet(), hasLength(cards.length));
      expect(cards.toSet(), OppositeCard.values.toSet());
      for (final OppositeCard card in OppositeCard.values) {
        expect(card.symbol.contains('‍'), isFalse, reason: card.name);
        expect(card.symbol.runes.length, lessThanOrEqualTo(2), reason: card.name);
        expect(OppositeCatalog.pairOf(card).first == card || OppositeCatalog.pairOf(card).second == card, isTrue);
      }
    });

    test('each round adds its pairs: 4 in bronze, 6 in silver and gold, 9 in ruby, 11 from emerald', () {
      expect(
        [for (final GameDifficulty round in GameDifficulty.values) OppositeCatalog.pairsFor(round).length],
        [4, 6, 6, 9, 11, 11, 11, 11],
      );
    });

    test('day and night may share a board with hot and cold, but not with an unpaired card (2026-11-29)', () {
      expect(OppositeCatalog.clash(OppositeConcept.dayNight, OppositeConcept.hotCold, OppositeCatalog.pairConflicts),
          isFalse);
      expect(OppositeCatalog.clash(OppositeConcept.dayNight, OppositeConcept.hotCold, OppositeCatalog.strictConflicts),
          isTrue);
      expect(
          OppositeCatalog.clash(OppositeConcept.happySad, OppositeConcept.asleepAwake, OppositeCatalog.pairConflicts),
          isTrue);
      expect(OppositeCatalog.clash(OppositeConcept.bigSmall, OppositeConcept.bigSmall, const []), isTrue);
    });
  });

  group('OppositeRules (4.2)', () {
    test('two columns and no time in bronze and silver; mixed and timed from gold', () {
      for (final GameDifficulty round in GameDifficulty.values) {
        final OppositeRules rules = OppositeRules(round: round, level: 3);
        final bool early = round.index <= GameDifficulty.silver.index;
        expect(rules.layout, early ? PairLayout.columns : PairLayout.mixed, reason: round.name);
        expect(rules.timed, !early, reason: round.name);
      }
      expect(const OppositeRules(round: GameDifficulty.gold, level: 3, timerDisabled: true).timed, isFalse);
    });

    test('unpaired cards: none before emerald or in the tutorial; one from emerald; two in diamond from level 5', () {
      expect(const OppositeRules(round: GameDifficulty.ruby, level: 8).unpaired, 0);
      expect(const OppositeRules(round: GameDifficulty.emerald, level: 1).unpaired, 0);
      expect(const OppositeRules(round: GameDifficulty.emerald, level: 2).unpaired, 1);
      expect(const OppositeRules(round: GameDifficulty.obsidian, level: 8).unpaired, 1);
      expect(const OppositeRules(round: GameDifficulty.diamond, level: 4).unpaired, 1);
      expect(const OppositeRules(round: GameDifficulty.diamond, level: 5).unpaired, 2);
    });

    test('time: seconds per pair, 12 in gold down to 6 in diamond', () {
      expect(OppositeLadder.timeLimitsFor(GameDifficulty.gold).last, const Duration(seconds: 6 * 12));
      expect(OppositeLadder.timeLimitsFor(GameDifficulty.diamond).first, const Duration(seconds: 2 * 6));
      expect(OppositeLadder.timeLimitsFor(GameDifficulty.diamond), hasLength(7));
    });

    test('without Premium, bronze and silver (8)', () {
      expect(OppositeLadder.playableRound(GameDifficulty.gold, premium: false), GameDifficulty.silver);
      expect(OppositeLadder.playableRound(GameDifficulty.silver, premium: false), GameDifficulty.silver);
      expect(OppositeLadder.playableRound(GameDifficulty.diamond, premium: true), GameDifficulty.diamond);
    });
  });

  group('OppositeBoard.pick (5.2)', () {
    /// Las parejas que caben: las de la tabla 4.1, salvo bronce (solo tiene 4)
    /// y el nivel 8 de diamante (5 y sus dos cartas sin pareja).
    int expectedPairs(GameDifficulty round, int level) {
      final int table = OppositeLadder.levelAt(level).pairs;
      if (round == GameDifficulty.bronze) return min(table, 4);
      if (round == GameDifficulty.diamond && level == 8) return 5;
      return table;
    }

    for (final GameDifficulty round in GameDifficulty.values) {
      test('${round.name}: never two possible answers, across thousands of boards', () {
        final Set<OppositeCard> allowed = {
          for (final OppositePair pair in OppositeCatalog.pairsFor(round)) ...[pair.first, pair.second],
        };
        var seed = 0;
        for (var level = 1; level <= OppositeLadder.maxLevel; level++) {
          final OppositeRules rules = OppositeRules(round: round, level: level);
          for (var i = 0; i < 300; i++, seed++) {
            final PairBoard<OppositeCard> board = OppositeBoard.pick(Random(seed), rules);
            final String why = '${round.name} level $level seed $seed';
            expect(board.pairs, expectedPairs(round, level), reason: why);
            expect(board.layout, rules.layout);
            final List<PairCard<OppositeCard>> loose = board.cards.where((card) => card.unpaired).toList();
            expect(loose, hasLength(rules.unpaired), reason: why);
            expect(board.cards.every((card) => allowed.contains(card.content)), isTrue, reason: '$why: round content');

            // Las parejas: dos cartas de una misma pareja del catálogo, nunca dos
            // del mismo concepto ni de conceptos que se cruzan.
            final List<OppositeConcept> concepts = [];
            // Una carta de cada pareja: la «-a» de [PairBoard.deal].
            for (final PairCard<OppositeCard> card in board.cards.where((card) => card.id.endsWith('-a'))) {
              final OppositeCard partner = board.card(board.partnerOf(card.id)!).content;
              expect(OppositeCatalog.pairOf(card.content), same(OppositeCatalog.pairOf(partner)), reason: why);
              concepts.add(OppositeCatalog.pairOf(card.content).concept);
            }
            expect(concepts, hasLength(board.pairs), reason: why);
            for (var a = 0; a < concepts.length; a++) {
              for (var b = a + 1; b < concepts.length; b++) {
                expect(OppositeCatalog.clash(concepts[a], concepts[b], OppositeCatalog.pairConflicts), isFalse,
                    reason: '$why: ${concepts[a]} with ${concepts[b]}');
              }
            }
            // Las cartas sin pareja: ni de un concepto del tablero ni cruzado con
            // él, con la regla estricta, ni entre sí.
            for (var a = 0; a < loose.length; a++) {
              final OppositeConcept own = OppositeCatalog.pairOf(loose[a].content).concept;
              for (final OppositeConcept other in concepts) {
                expect(OppositeCatalog.clash(own, other, OppositeCatalog.strictConflicts), isFalse,
                    reason: '$why: unpaired ${loose[a].content} with $other');
              }
              for (var b = a + 1; b < loose.length; b++) {
                expect(
                  OppositeCatalog.clash(
                      own, OppositeCatalog.pairOf(loose[b].content).concept, OppositeCatalog.strictConflicts),
                  isFalse,
                  reason: '$why: two unpaired cards that go together',
                );
              }
            }
          }
        }
      });
    }

    test('day and night only meets hot and cold when the pairs would not fit otherwise (2026-11-29)', () {
      bool both(PairBoard<OppositeCard> board) {
        final Set<OppositeConcept> concepts = {
          for (final PairCard<OppositeCard> card in board.cards) OppositeCatalog.pairOf(card.content).concept,
        };
        return concepts.contains(OppositeConcept.dayNight) && concepts.contains(OppositeConcept.hotCold);
      }

      var seen = false;
      for (var seed = 0; seed < 500; seed++) {
        for (final GameDifficulty round in GameDifficulty.values) {
          // Hasta 3 parejas (el tutorial y los niveles bajos), siempre caben sin juntarlos.
          for (var level = 1; level <= 4; level++) {
            expect(both(OppositeBoard.pick(Random(seed), OppositeRules(round: round, level: level))), isFalse,
                reason: '${round.name} level $level seed $seed');
          }
        }
        // Bronce con 4 parejas solo tiene sus 4 conceptos: ahí sí.
        seen |= both(OppositeBoard.pick(Random(seed), const OppositeRules(round: GameDifficulty.bronze, level: 8)));
      }
      expect(seen, isTrue);
    });

    test('in two columns, each side has one card of every pair', () {
      final PairBoard<OppositeCard> board =
          OppositeBoard.pick(Random(3), const OppositeRules(round: GameDifficulty.silver, level: 8));
      expect(board.cards.where((card) => card.side == 0), hasLength(6));
      for (final PairCard<OppositeCard> card in board.cards.where((card) => card.side == 0)) {
        expect(board.card(board.partnerOf(card.id)!).side, 1);
      }
    });
  });
}
