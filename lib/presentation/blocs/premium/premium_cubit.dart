import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:meta/meta.dart';

import '../../../domain/entities/user_profile.dart';
import '../../../domain/premium/premium_store.dart';
import '../../../domain/repositories/i_persistence_repository.dart';

/// En qué punto está Premium (HU-006).
enum PremiumStatus { loading, notOwned, pending, owned }

/// Por qué se tiene Premium.
enum PremiumSource {
  none,

  /// Comprado en la tienda (R1).
  purchase,

  /// Fundador: ya usaba la app antes del pago (decidido el 2026-12-01).
  founder,
}

/// Un aviso corto y amable para el adulto (R12). Cancelar no es un aviso.
enum PremiumNotice { none, unavailable, failed, restored, nothingToRestore }

@immutable
class PremiumState {
  const PremiumState({
    this.status = PremiumStatus.loading,
    this.source = PremiumSource.none,
    this.price,
    this.notice = PremiumNotice.none,
    this.busy = false,
  });

  final PremiumStatus status;
  final PremiumSource source;

  /// El precio de la tienda en la moneda del teléfono, o `null` sin tienda.
  final String? price;
  final PremiumNotice notice;

  /// Esperando a la tienda (la hoja de pago abierta o restaurando).
  final bool busy;

  bool get isPremium => status == PremiumStatus.owned;

  PremiumState copyWith({
    PremiumStatus? status,
    PremiumSource? source,
    String? price,
    PremiumNotice? notice,
    bool? busy,
  }) =>
      PremiumState(
        status: status ?? this.status,
        source: source ?? this.source,
        price: price ?? this.price,
        notice: notice ?? this.notice,
        busy: busy ?? this.busy,
      );

  @override
  bool operator ==(Object other) =>
      other is PremiumState &&
      other.status == status &&
      other.source == source &&
      other.price == price &&
      other.notice == notice &&
      other.busy == busy;

  @override
  int get hashCode => Object.hash(status, source, price, notice, busy);
}

/// Premium en toda la app (HU-006 R5 a R9, R12): lee lo guardado, pregunta a
/// la tienda al arrancar, compra, restaura y guarda `isPremium`. Al perderlo
/// (reembolso), «Jugar sin tiempo» vuelve a su valor por defecto (HU-030 R11).
class PremiumCubit extends Cubit<PremiumState> {
  PremiumCubit({required IPersistenceRepository repository, required IPremiumStore store})
      : _repository = repository,
        _store = store,
        super(const PremiumState());

  final IPersistenceRepository _repository;
  final IPremiumStore _store;
  StreamSubscription<PurchaseResult>? _results;

  /// Lo guardado primero (sin conexión vale, R6) y después la tienda (R5, R7).
  Future<void> start() async {
    _results ??= _store.results.listen(_onResult);
    final UserProfile profile = await _profile();
    if (isClosed) return;
    if (profile.founder) {
      emit(state.copyWith(status: PremiumStatus.owned, source: PremiumSource.founder));
    } else {
      emit(state.copyWith(
        status: profile.isPremium ? PremiumStatus.owned : PremiumStatus.notOwned,
        source: profile.isPremium ? PremiumSource.purchase : PremiumSource.none,
      ));
    }
    final String? price = await _store.price();
    if (isClosed) return;
    if (price != null) emit(state.copyWith(price: price));
    await _sync(await _store.ownership(), announce: false);
  }

  /// Abre la hoja de pago (R3). El resultado llega por la tienda.
  Future<void> buy() async {
    if (state.isPremium || state.busy) return;
    emit(state.copyWith(busy: true, notice: PremiumNotice.none));
    try {
      await _store.buy();
    } catch (_) {
      if (!isClosed) emit(state.copyWith(busy: false, notice: PremiumNotice.failed));
    }
  }

  /// «Restaurar compra» (R5): pregunta a la tienda y lo dice.
  Future<void> restore() async {
    if (state.busy) return;
    emit(state.copyWith(busy: true, notice: PremiumNotice.none));
    await _sync(await _store.ownership(), announce: true);
  }

  Future<void> _sync(PremiumOwnership ownership, {required bool announce}) async {
    if (isClosed) return;
    switch (ownership) {
      case PremiumOwnership.owned:
        await _grant();
        if (announce) emit(state.copyWith(notice: PremiumNotice.restored));
      case PremiumOwnership.pending:
        if (state.source != PremiumSource.founder) emit(state.copyWith(status: PremiumStatus.pending));
      case PremiumOwnership.notOwned:
        await _revoke();
        if (announce && !state.isPremium) emit(state.copyWith(notice: PremiumNotice.nothingToRestore));
      case PremiumOwnership.unknown:
        if (announce) emit(state.copyWith(notice: PremiumNotice.unavailable));
    }
    if (!isClosed) emit(state.copyWith(busy: false));
  }

  Future<void> _onResult(PurchaseResult result) async {
    if (isClosed) return;
    switch (result) {
      case PurchaseResult.purchased:
        await _grant();
      case PurchaseResult.pending:
        emit(state.copyWith(status: PremiumStatus.pending));
      case PurchaseResult.canceled:
        // Cancelar no es un error (R12): todo sigue igual.
        break;
      case PurchaseResult.failed:
        emit(state.copyWith(notice: PremiumNotice.failed));
    }
    if (!isClosed) emit(state.copyWith(busy: false));
  }

  /// Comprado: se guarda y vale al instante (criterio 3).
  Future<void> _grant() async {
    final UserProfile profile = await _profile();
    if (!profile.isPremium) await _save(profile.copyWith(isPremium: true));
    if (isClosed) return;
    emit(state.copyWith(
      status: PremiumStatus.owned,
      source: profile.founder ? PremiumSource.founder : PremiumSource.purchase,
    ));
  }

  /// La tienda ya no tiene la compra (reembolso, R7). Un fundador conserva
  /// Premium: no depende de la tienda.
  Future<void> _revoke() async {
    final UserProfile profile = await _profile();
    if (profile.isPremium) {
      await _save(profile.copyWith(isPremium: false));
      if (!profile.founder) await _resetPremiumSettings();
    }
    if (isClosed || profile.founder) return;
    emit(state.copyWith(status: PremiumStatus.notOwned, source: PremiumSource.none));
  }

  /// HU-030 R11: sin Premium, «Jugar sin tiempo» vuelve a su valor por defecto.
  Future<void> _resetPremiumSettings() async {
    try {
      await _repository.updateParentalSettings((current) => current.withTimerDisabled(false));
    } catch (error, stackTrace) {
      if (!isClosed) addError(error, stackTrace);
    }
  }

  Future<UserProfile> _profile() async {
    try {
      return await _repository.readUserProfile() ?? const UserProfile(isPremium: false, isSoundEnabled: true);
    } catch (error, stackTrace) {
      if (!isClosed) addError(error, stackTrace);
      return const UserProfile(isPremium: false, isSoundEnabled: true);
    }
  }

  Future<void> _save(UserProfile profile) async {
    try {
      await _repository.saveUserProfile(profile);
    } catch (error, stackTrace) {
      if (!isClosed) addError(error, stackTrace);
    }
  }

  @override
  Future<void> close() async {
    await _results?.cancel();
    return super.close();
  }
}
