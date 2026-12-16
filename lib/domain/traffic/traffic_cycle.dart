/// El ciclo de luces del juego «Semáforo» (HU-056 4.2): cuánto dura cada luz
/// en cada ronda y la secuencia de luces de uno o dos carriles, sorteada con
/// la semilla del tablero. Es puro: se pregunta por un instante y responde la
/// luz, sin reloj.
library;

import 'dart:math';

import '../settings/game_difficulty.dart';

/// Las tres luces. El ámbar cuenta como rojo (P3).
enum LightPhase {
  red,
  amber,
  green;

  /// Con esta luz los coches esperan.
  bool get stops => this != green;
}

/// Lo que pasa por la calle sin cambiar el semáforo ni poder tocarse (4.2).
enum TrafficDistraction { ducks, birdOrButterfly, ball }

/// Cómo se juega una ronda (tabla 4.2).
final class TrafficRules {
  const TrafficRules({required this.round, this.timerDisabled = false, this.slow = false});

  final GameDifficulty round;

  /// «Jugar sin tiempo» (HU-030 R3).
  final bool timerDisabled;

  /// Con el lector de pantalla, las luces duran el doble (sección 6).
  final bool slow;

  /// Los sorteos de las luces van en pasos de un cuarto de segundo.
  static const Duration step = Duration(milliseconds: 250);

  /// Lo que tarda un coche en cruzar y aparcar (3.2).
  static const Duration crossing = Duration(milliseconds: 1200);

  /// Entre dos salidas del mismo carril (3.2).
  static const Duration departureGap = Duration(milliseconds: 600);

  bool _from(GameDifficulty first) => round.index >= first.index;

  Duration _scaled(int milliseconds) => Duration(milliseconds: slow ? milliseconds * 2 : milliseconds);

  Duration get green => _scaled(switch (round) {
        GameDifficulty.bronze => 5000,
        GameDifficulty.silver || GameDifficulty.gold => 4000,
        GameDifficulty.ruby => 3500,
        GameDifficulty.emerald || GameDifficulty.sapphire => 3000,
        GameDifficulty.obsidian => 2500,
        GameDifficulty.diamond => 2000,
      });

  /// El rojo más corto. En bronce y plata, fijo (redMin == redMax).
  Duration get redMin => _scaled(switch (round) {
        GameDifficulty.bronze => 3000,
        GameDifficulty.silver || GameDifficulty.gold || GameDifficulty.ruby => 4000,
        _ => 3000,
      });

  Duration get redMax => _scaled(switch (round) {
        GameDifficulty.bronze => 3000,
        GameDifficulty.silver => 4000,
        GameDifficulty.gold => 5000,
        GameDifficulty.ruby || GameDifficulty.emerald => 6000,
        GameDifficulty.sapphire || GameDifficulty.obsidian => 7000,
        GameDifficulty.diamond => 8000,
      });

  /// El ámbar avisa desde oro (P3); antes, del verde se pasa al rojo.
  Duration get amber => _from(GameDifficulty.gold) ? _scaled(1000) : Duration.zero;

  /// El anillo que se vacía alrededor del rojo, de bronce a rubí (3.4).
  bool get waitRing => !_from(GameDifficulty.emerald);

  Set<TrafficDistraction> get distractions => switch (round) {
        GameDifficulty.bronze || GameDifficulty.silver || GameDifficulty.gold => const {TrafficDistraction.ducks},
        GameDifficulty.ruby => const {TrafficDistraction.ducks, TrafficDistraction.birdOrButterfly},
        GameDifficulty.emerald => const {TrafficDistraction.ducks, TrafficDistraction.ball},
        _ => TrafficDistraction.values.toSet(),
      };

  /// Dos carriles, cada uno con su semáforo, desde obsidiana.
  int get lanes => _from(GameDifficulty.obsidian) ? 2 : 1;

  /// Sin tiempo en bronce y plata (D-043); desde oro, salvo «Jugar sin tiempo».
  bool get timed => _from(GameDifficulty.gold) && !timerDisabled;

  /// Coches que da tiempo a mandar en un verde, contando que el niño mira y
  /// toca: uno por cada cruce.
  int get carsPerGreen => max(1, green.inMilliseconds ~/ crossing.inMilliseconds);

  /// El ciclo más largo de un carril: rojo, verde y ámbar.
  Duration get longestCycle => redMax + green + amber;

  @override
  bool operator ==(Object other) =>
      other is TrafficRules && other.round == round && other.timerDisabled == timerDisabled && other.slow == slow;

  @override
  int get hashCode => Object.hash(round, timerDisabled, slow);
}

/// Una luz encendida de [start] (incluido) a [end] (excluido).
final class LightSpan {
  const LightSpan(this.light, this.start, this.end);

  final LightPhase light;
  final Duration start;
  final Duration end;

  Duration get length => end - start;

  bool contains(Duration time) => time >= start && time < end;

  @override
  bool operator ==(Object other) =>
      other is LightSpan && other.light == light && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(light, start, end);

  @override
  String toString() => 'LightSpan(${light.name}, $start–$end)';
}

/// La secuencia de luces de cada carril, sorteada a medida que se pregunta.
///
/// Con un carril: rojo, verde, ámbar (desde oro), rojo… Con dos, los carriles
/// se turnan: mientras uno está en verde o en ámbar, el otro está en rojo, y
/// entre turnos los dos esperan un rato al azar. Así nunca están los dos en
/// verde a la vez (4.2 pide que no pase de 1 s) y el rojo de cada carril queda
/// entre [TrafficRules.redMin] y [TrafficRules.redMax].
final class TrafficSchedule {
  TrafficSchedule(this.rules, Random random)
      : _random = random,
        _spans = List.generate(rules.lanes, (_) => <LightSpan>[]),
        _openRed = List.filled(rules.lanes, Duration.zero) {
    _cursor = rules.lanes == 1 ? _pick(rules.redMin, rules.redMax) : rules.redMin;
  }

  final TrafficRules rules;
  final Random _random;
  final List<List<LightSpan>> _spans;

  /// Dónde empezó el rojo que aún no tiene fin, por carril.
  final List<Duration> _openRed;

  /// Cuándo empieza el próximo verde.
  late Duration _cursor;
  int _turn = 0;

  int get lanes => rules.lanes;

  /// La luz de [lane] en [time].
  LightSpan spanAt(int lane, Duration time) {
    RangeError.checkValidIndex(lane, _spans, 'lane');
    if (time.isNegative) throw RangeError.value(time.inMilliseconds, 'time');
    final List<LightSpan> spans = _spans[lane];
    // Un rojo se cierra cuando se sortea el verde siguiente de su carril.
    while (spans.isEmpty || spans.last.end <= time) {
      _addTurn();
    }
    return spans.lastWhere((span) => span.start <= time);
  }

  LightPhase lightAt(int lane, Duration time) => spanAt(lane, time).light;

  /// La espera (ámbar y rojo seguidos) en la que cae [time], o `null` en
  /// verde. Va del final del verde anterior al principio del siguiente: es
  /// «un mismo rojo» para contar los toques seguidos (3.2).
  LightSpan? stopAt(int lane, Duration time) {
    final LightSpan span = spanAt(lane, time);
    if (!span.light.stops) return null;
    LightSpan next = spanAt(lane, span.end);
    while (next.light.stops) {
      next = spanAt(lane, next.end);
    }
    final List<LightSpan> spans = _spans[lane];
    int index = spans.indexOf(span);
    while (index > 0 && spans[index - 1].light.stops) {
      index--;
    }
    return LightSpan(LightPhase.red, spans[index].start, next.start);
  }

  /// El rojo (sin el ámbar) de la espera en la que cae [time].
  LightSpan? redOf(int lane, Duration time) {
    final LightSpan? stop = stopAt(lane, time);
    if (stop == null) return null;
    final LightSpan last = spanAt(lane, stop.end - const Duration(milliseconds: 1));
    return last.light == LightPhase.red ? last : null;
  }

  int get _nextTurnLane => _turn % lanes;

  void _addTurn() {
    final int lane = _nextTurnLane;
    final Duration greenStart = _cursor;
    if (greenStart > _openRed[lane]) _spans[lane].add(LightSpan(LightPhase.red, _openRed[lane], greenStart));
    final Duration greenEnd = greenStart + rules.green;
    _spans[lane].add(LightSpan(LightPhase.green, greenStart, greenEnd));
    Duration stopStart = greenEnd;
    if (rules.amber > Duration.zero) {
      _spans[lane].add(LightSpan(LightPhase.amber, greenEnd, greenEnd + rules.amber));
      stopStart = greenEnd + rules.amber;
    }
    _openRed[lane] = stopStart;
    _cursor = stopStart + (lanes == 1 ? _pick(rules.redMin, rules.redMax) : _pick(Duration.zero, _twoLaneGap));
    _turn++;
  }

  /// Con dos carriles, el rojo de uno es: espera, el verde y el ámbar del otro,
  /// y otra espera. Cada espera llega como mucho a la mitad de lo que sobra.
  Duration get _twoLaneGap {
    final int spare = (rules.redMax - rules.green - rules.amber).inMilliseconds ~/ 2;
    return Duration(milliseconds: spare - spare % TrafficRules.step.inMilliseconds);
  }

  Duration _pick(Duration min, Duration max) {
    final int steps = (max - min).inMilliseconds ~/ TrafficRules.step.inMilliseconds;
    return min + TrafficRules.step * _random.nextInt(steps + 1);
  }
}
