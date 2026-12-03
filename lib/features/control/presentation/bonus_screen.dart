import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_routes.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/async_page.dart';
import '../../../core/ui/chamfer.dart';
import '../../../core/ui/cut_button.dart';
import '../../../core/ui/dialogs.dart';
import '../../../core/ui/ficha.dart';
import '../../auth/application/session_controller.dart';
import '../../auth/domain/auth.dart';
import '../../orders/presentation/order_widgets.dart';
import '../../team/domain/bonus.dart';
import '../../team/presentation/week_widgets.dart'
    show WeekSection, complianceMark;
import '../application/control_providers.dart';
import '../domain/payouts.dart';
import 'panel_widgets.dart';

/// El bono de la semana: el nivel alcanzado y la parte de cada uno. Cuando
/// Dirección lo autoriza, Jime marca cada pago.
class BonusScreen extends StatelessWidget {
  const BonusScreen({super.key, this.weekNumber});

  /// `null`: la semana que falta pagar.
  final int? weekNumber;

  static String _statusLine(WeekClosingStatus status) => switch (status) {
    WeekClosingStatus.open => 'Por enviar',
    WeekClosingStatus.sent => 'Por autorizar',
    WeekClosingStatus.returned => 'Por corregir',
    WeekClosingStatus.authorized => 'Autorizado',
    WeekClosingStatus.paid => 'Pagado',
  };

  @override
  Widget build(BuildContext context) {
    return AsyncPage(
      provider: weekBonusProvider(weekNumber),
      builder: (context, ref, bonus) {
        final role = ref.watch(sessionControllerProvider).value?.member.role;
        final percent = bonus.achievementPercent;
        final level = bonus.level == BonusLevel.none
            ? 'Sin premio · $percent %'
            : '${bonus.level.label} · $percent %';
        return [
          PageTitle(
            'Bonos de la semana',
            subtitle: '${bonus.week.label} · ${_statusLine(bonus.status)}',
          ),
          WeekNav(
            shown: bonus.weekNumber,
            current: bonus.currentWeek,
            chosen: weekNumber,
            pendingLabel: 'Ir a la que falta pagar',
            onShow: (week) => context.go(AppRoutes.bonusesWeek(week)),
          ),
          const SizedBox(height: 10),
          WeekSection(
            title: 'Pago del equipo',
            icon: Icons.emoji_events_outlined,
            color: AppColors.commissionSurface,
            children: [
              DetailRow(
                'Total a pagar',
                bonus.payable.format(),
                valueStyle: AppText.display(24, color: AppColors.commissionInk),
              ),
              DetailRow('No distribuido', bonus.unpaid.format()),
              const SizedBox(height: 4),
              Text(level, style: AppText.body(14, FontWeight.w600)),
              HintText(
                'Premio base ${bonus.week.basePrize.formatInline()} · '
                '${(bonus.releaseFactor * 100).round()} % del premio',
              ),
            ],
          ),
          const SizedBox(height: 12),
          const SectionHeader(
            'Reparto',
            icon: Icons.groups_outlined,
            showRule: false,
          ),
          for (final row in bonus.members) ...[
            const SizedBox(height: 8),
            _BonusRowView(
              bonus,
              row,
              canPay:
                  role == MemberRole.control &&
                  (bonus.status == WeekClosingStatus.authorized ||
                      bonus.status == WeekClosingStatus.paid),
              key: ValueKey('bonus-${row.id}'),
            ),
          ],
          if (role == MemberRole.management &&
              bonus.status == WeekClosingStatus.sent) ...[
            const SizedBox(height: 12),
            CutButton(
              label: 'Revisar y autorizar',
              onPressed: () => context.go(
                AppRoutes.authorization('weekly_bonus', '${bonus.weekNumber}'),
              ),
            ),
          ],
        ];
      },
    );
  }
}

class _BonusRowView extends ConsumerWidget {
  const _BonusRowView(this.bonus, this.row, {required this.canPay, super.key});

  final WeekBonus bonus;
  final BonusRow row;
  final bool canPay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (kind, text) = complianceMark(row.compliance);
    final today = ref.watch(todayProvider)();
    final paidAt = row.paidAt;
    final String? aside = switch (row.compliance) {
      Compliance.fails => '${row.shareAmount.formatInline()} sin repartir',
      Compliance.pending => '${row.shareAmount.formatInline()} en espera',
      Compliance.passes => null,
    };
    final muted = AppText.body(12.5, FontWeight.w400, color: AppColors.muted);

    Future<void> pay() async {
      final ok = await confirmAction(
        context,
        title: '¿Marcar pagado a ${row.name}?',
        body: 'Queda registrado el pago de ${row.shareAmount.formatInline()}.',
        action: 'Marcar pagado',
      );
      if (!ok || !context.mounted) return;
      await runPanelAction(
        context,
        () => ref
            .read(payoutsRepositoryProvider)
            .markBonusPaid(bonus.weekNumber, row.id),
        success: 'Pago de ${row.name} registrado.',
      );
    }

    return ChamferBox(
      color: AppColors.alt,
      cut: 9,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${row.name} · ${(row.shareRate * 100).round()} %',
                      style: AppText.body(14.5, FontWeight.w600),
                    ),
                    IconStatus(kind, text),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  row.amount?.format() ?? 'Sin pago',
                  style: AppText.mono(15, weight: FontWeight.w700),
                ),
              ),
            ],
          ),
          if (aside != null)
            Text(aside, textAlign: TextAlign.right, style: muted),
          if (row.closedReason != null)
            Text('Jimena: ${row.closedReason}', style: muted),
          if (paidAt != null)
            Text('Pagado ${longDate(paidAt, today)}', style: muted)
          else if (canPay && row.compliance == Compliance.passes)
            Align(
              alignment: Alignment.centerRight,
              child: TextLink('Marcar pagado', onTap: pay),
            ),
        ],
      ),
    );
  }
}
