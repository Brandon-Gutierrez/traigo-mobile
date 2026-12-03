/// Cumplimiento de la semana y, para Jime, los indicadores de cada persona
/// para cargar sus valores reales.
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/async_page.dart';
import '../../../core/ui/chamfer.dart';
import '../../../core/ui/ficha.dart';
import '../../../core/ui/form_pieces.dart';
import '../../auth/application/session_controller.dart';
import '../../auth/domain/auth.dart';
import '../../team/domain/bonus.dart';
import '../../team/presentation/week_widgets.dart';
import '../application/control_providers.dart';
import '../domain/payouts.dart';
import 'panel_widgets.dart';

class ComplianceScreen extends StatelessWidget {
  const ComplianceScreen({super.key, this.weekNumber});

  /// `null`: la semana que falta cerrar.
  final int? weekNumber;

  static String _explanation(ComplianceRow row) {
    final registered =
        '${row.indicatorsLoaded} de ${row.indicatorsTotal} metas registradas';
    if (row.closedReason != null) {
      return 'Cerrado por Jimena: ${row.closedReason}';
    }
    final deliverables = row.deliverablesTotal;
    final onTime = row.deliverablesOnTime;
    if (row.compliance != Compliance.passes &&
        deliverables != null &&
        onTime != null &&
        onTime < deliverables) {
      return '$onTime de $deliverables entregas a tiempo';
    }
    final missing = row.missingPoints;
    if (missing != null && missing > 0) {
      return missing == 1 ? 'Falta 1 punto' : 'Faltan $missing puntos';
    }
    return registered;
  }

  @override
  Widget build(BuildContext context) {
    return AsyncPage(
      provider: complianceProvider(weekNumber),
      header: [BackLink('Resumen', onTap: () => context.go(AppRoutes.summary))],
      builder: (context, ref, data) {
        final canLoad =
            ref.watch(sessionControllerProvider).value?.member.role ==
            MemberRole.control;
        return [
          PageTitle('Avance del equipo', subtitle: data.week.label),
          WeekNav(
            shown: data.weekNumber,
            current: data.currentWeek,
            chosen: weekNumber,
            onShow: (week) => context.go(AppRoutes.complianceWeek(week)),
          ),
          const SizedBox(height: 8),
          WeekSection(
            title: 'Cumplimiento',
            icon: Icons.groups_outlined,
            color: AppColors.weekSurface,
            children: [
              DetailRow(
                'Cumplen',
                '${data.rows.where((row) => row.compliance == Compliance.passes).length} de ${data.rows.length}',
              ),
            ],
          ),
          for (final row in data.rows) ...[
            const SizedBox(height: 8),
            _MemberRow(
              row,
              onTap: canLoad
                  ? () => context.go(
                      AppRoutes.complianceMember(
                        row.id,
                        weekNumber: data.weekNumber,
                      ),
                    )
                  : null,
            ),
          ],
        ];
      },
    );
  }
}

class _MemberRow extends StatelessWidget {
  const _MemberRow(this.row, {this.onTap});

  final ComplianceRow row;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (kind, text) = complianceMark(row.compliance);
    return ClipPath(
      clipper: const ChamferClipper(cut: 10),
      child: Material(
        color: AppColors.alt,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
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
                          Text(row.name, style: AppText.display(18)),
                          Text(
                            row.title,
                            style: AppText.mono(11, color: AppColors.muted),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${row.scorePercent ?? row.partialScorePercent} %',
                            style: AppText.display(
                              22,
                              weight: FontWeight.w800,
                              height: 1,
                            ),
                          ),
                          Text(
                            'mín. ${row.minimumPercent} %',
                            style: AppText.mono(11, color: AppColors.muted),
                          ),
                        ],
                      ),
                    ),
                    if (onTap != null)
                      const Icon(Icons.chevron_right, color: AppColors.muted),
                  ],
                ),
                const SizedBox(height: 3),
                IconStatus(kind, text),
                const SizedBox(height: 2),
                Text(
                  ComplianceScreen._explanation(row),
                  style: AppText.body(
                    12.5,
                    FontWeight.w400,
                    color: AppColors.muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Los indicadores de una persona: al tocar uno se carga su valor real.
class MemberWeekScreen extends StatelessWidget {
  const MemberWeekScreen({super.key, required this.memberId, this.weekNumber});

  final String memberId;
  final int? weekNumber;

  @override
  Widget build(BuildContext context) {
    return AsyncPage(
      provider: memberWeekProvider((id: memberId, week: weekNumber)),
      header: [
        BackLink(
          'Cumplimiento',
          onTap: () => context.go(AppRoutes.complianceWeek(weekNumber)),
        ),
      ],
      builder: (context, ref, week) {
        final (kind, status) = complianceMark(week.compliance);
        final name =
            ref
                .watch(complianceProvider(weekNumber))
                .value
                ?.rows
                .where((r) => r.id == memberId)
                .firstOrNull
                ?.name ??
            'Indicadores';
        return [
          PageTitle(name, size: 28, subtitle: week.week.label),
          const SizedBox(height: 10),
          WeekSection(
            title: 'Su avance',
            icon: Icons.calendar_today_outlined,
            color: AppColors.weekSurface,
            children: [
              DetailRow(
                '${week.scorePercent ?? week.partialScorePercent} %',
                'Mínimo ${week.minimumPercent} %',
              ),
              IconStatus(kind, status),
            ],
          ),
          const SizedBox(height: 10),
          const SectionHeader(
            'Sus metas',
            icon: Icons.checklist_rounded,
            showRule: false,
          ),
          for (final item in week.indicators) ...[
            const SizedBox(height: 7),
            OpenRow(
              surface: AppColors.alt,
              icon: Icons.insights_outlined,
              onTap: () => context.go(
                AppRoutes.complianceIndicator(
                  memberId,
                  item.indicator.id,
                  weekNumber: weekNumber,
                ),
              ),
              children: [
                Text(
                  item.indicator.name,
                  style: AppText.body(15, FontWeight.w600, height: 1.2),
                ),
                Text(
                  kpiProgress(item),
                  style: AppText.mono(13, weight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Builder(
                  builder: (context) {
                    final (kind, text) = evidenceMark(item);
                    return IconStatus(kind, text);
                  },
                ),
              ],
            ),
          ],
          if (week.deliverables.isNotEmpty) ...[
            const SizedBox(height: 14),
            WeekSection(
              title: 'Entregas técnicas',
              icon: Icons.fact_check_outlined,
              color: AppColors.receiptSurface,
              children: [
                for (final deliverable in week.deliverables)
                  DeliverableRow(
                    deliverable,
                    onTap: () =>
                        context.go(AppRoutes.moreDeliverable(deliverable.id)),
                  ),
              ],
            ),
          ],
        ];
      },
    );
  }
}
