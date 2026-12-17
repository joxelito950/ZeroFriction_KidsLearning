import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/counting/counting_ladder.dart';
import '../../domain/traffic/traffic_ladder.dart';
import '../../domain/odd_one_out/odd_one_out.dart';
import '../../domain/opposites/opposite_ladder.dart';
import '../../domain/settings/game_difficulty.dart';
import '../../domain/sorting/sort_ladder.dart';
import '../../domain/vehicles/vehicle_ladder.dart';
import '../../l10n/app_localizations.dart';
import '../blocs/premium/premium_cubit.dart';
import '../theme/app_palette.dart';
import 'parents_setting_page.dart';
import 'round_style.dart';

/// Textos de la fila «Premium» (HU-006 R3).
abstract final class ParentsPremiumTexts {
  static String summary(AppLocalizations l10n, PremiumState state) => switch (state.status) {
        PremiumStatus.owned =>
          state.source == PremiumSource.founder ? l10n.premiumSummaryFounder : l10n.premiumSummaryOwned,
        PremiumStatus.pending => l10n.premiumSummaryPending,
        _ => switch (state.price) {
            final String price => l10n.premiumSummaryFree(price),
            null => l10n.premiumSummaryFreeNoPrice,
          },
      };

  /// Lo que incluye Premium (sección 11 y P3), con los nombres de la app: las
  /// rondas de pago de los juegos nuevos, el nivel 8 de Sombras, «¿Cuál es
  /// diferente?» desde su primera ronda de pago y «Jugar sin tiempo». Sin
  /// nombrar juegos futuros.
  static List<String> includes(AppLocalizations l10n) {
    GameDifficulty after(GameDifficulty round) => GameDifficulty.values[round.index + 1];
    // Los cuatro juegos nuevos tienen gratis las mismas rondas.
    assert([
      VehicleLadder.lastFreeRound,
      OppositeLadder.lastFreeRound,
      CountingLadder.lastFreeRound,
      TrafficLadder.lastFreeRound,
    ]
        .every((round) => round == SortLadder.lastFreeRound));
    return [
      l10n.premiumIncludesRounds(
        RoundStyle.roundName(l10n, after(SortLadder.lastFreeRound)),
        RoundStyle.roundName(l10n, GameDifficulty.values.last),
        [
          l10n.vehiclesGameTitle,
          l10n.sortingGameTitle,
          l10n.oppositesGameTitle,
          l10n.countingGameTitle,
          l10n.trafficGameTitle,
        ].join(', '),
      ),
      l10n.premiumIncludesLevel(l10n.shadowsGameTitle),
      l10n.premiumIncludesFromRound(l10n.oddOneOutTitle, RoundStyle.roundName(l10n, after(OddOneOut.lastFreeRound))),
      l10n.premiumIncludesSetting(l10n.parentsZoneNoTimeTitle),
    ];
  }
}

/// La pantalla «Premium» de la Zona de Padres (HU-006 R3): la única que vende,
/// detrás del desafío para adultos (R2). Sin urgencia ni promesas de precio
/// (P12).
class ParentsPremiumPage extends StatelessWidget {
  const ParentsPremiumPage({super.key});

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    return ParentsSettingPage(
      title: l10n.premiumTitle,
      child: BlocBuilder<PremiumCubit, PremiumState>(
        builder: (context, state) => _PremiumBody(state: state),
      ),
    );
  }
}

class _PremiumBody extends StatelessWidget {
  const _PremiumBody({required this.state});

  final PremiumState state;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final ThemeData theme = Theme.of(context);
    final PremiumCubit cubit = context.read<PremiumCubit>();
    final String? notice = switch (state.notice) {
      PremiumNotice.none => null,
      PremiumNotice.unavailable => l10n.premiumNoticeUnavailable,
      PremiumNotice.failed => l10n.premiumNoticeFailed,
      PremiumNotice.restored => l10n.premiumNoticeRestored,
      PremiumNotice.nothingToRestore => l10n.premiumNoticeNothing,
    };
    final bool founder = state.source == PremiumSource.founder;
    final bool owned = state.status == PremiumStatus.owned;

    return Card(
      key: const ValueKey<String>('parents-premium'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Con Premium, qué es y por qué se tiene; sin él, la invitación.
            if (owned)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsetsDirectional.only(end: 8),
                    child: Icon(Icons.workspace_premium_rounded, color: AppPalette.petrolBlue),
                  ),
                  Expanded(
                    child: Text(
                      founder ? l10n.premiumFounder : l10n.premiumActive,
                      key: ValueKey<String>(founder ? 'premium-founder' : 'premium-active'),
                      style: theme.textTheme.bodyLarge,
                    ),
                  ),
                ],
              )
            else
              Text(l10n.premiumIntro, style: theme.textTheme.bodyLarge),
            // Lo que incluye, también para quien ya lo tiene (su leyenda).
            const SizedBox(height: 12),
            Text(l10n.premiumIncludesTitle, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            for (final String item in ParentsPremiumTexts.includes(l10n))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsetsDirectional.only(end: 8, top: 2),
                      child: Icon(Icons.check_rounded, size: 18, color: AppPalette.petrolBlue),
                    ),
                    Expanded(child: Text(item, style: theme.textTheme.bodyMedium)),
                  ],
                ),
              ),
            if (!owned) ...[
              const SizedBox(height: 8),
              Text(l10n.premiumKeepsProgress, style: theme.textTheme.bodyMedium),
              const SizedBox(height: 16),
              if (state.status == PremiumStatus.pending)
                Text(l10n.premiumPending, key: const ValueKey<String>('premium-pending'))
              else
                FilledButton.icon(
                  key: const ValueKey<String>('premium-buy'),
                  onPressed: state.busy || state.status == PremiumStatus.loading ? null : cubit.buy,
                  icon: const Icon(Icons.lock_open_rounded),
                  label: Text(switch (state.price) {
                    final String price => l10n.premiumBuy(price),
                    null => l10n.premiumBuyNoPrice,
                  }),
                ),
            ],
            if (!founder) ...[
              const SizedBox(height: 8),
              TextButton(
                key: const ValueKey<String>('premium-restore'),
                onPressed: state.busy ? null : cubit.restore,
                child: Text(l10n.premiumRestore),
              ),
            ],
            if (notice != null) ...[
              const SizedBox(height: 8),
              // Amable y sin rojo (R12).
              Text(notice, key: const ValueKey<String>('premium-notice'), style: theme.textTheme.bodyMedium),
            ],
            if (!founder) ...[
              const SizedBox(height: 12),
              Text(l10n.premiumPaymentNote, style: theme.textTheme.bodySmall),
            ],
          ],
        ),
      ),
    );
  }
}
