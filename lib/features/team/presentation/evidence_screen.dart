import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/async_page.dart';
import '../../../core/ui/chamfer.dart';
import '../../../core/ui/error_panel.dart';
import '../../../core/ui/ficha.dart';
import '../../../core/ui/refreshable_page.dart';
import '../../../core/ui/skeleton_block.dart';
import '../application/team_providers.dart';
import '../domain/kpi.dart';
import '../domain/my_week.dart';
import 'week_widgets.dart';

/// El botón central de Contenido y Sistemas: solo lo que Jime todavía no
/// valida (indicadores y, en Sistemas, entregas).
class EvidenceScreen extends ConsumerWidget {
  const EvidenceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final week = ref.watch(myWeekProvider(null));

    return RefreshablePage(
      onRefresh: () {
        ref.invalidate(myWeekProvider(null));
        return ref.read(myWeekProvider(null).future);
      },
      children: [
        const PageTitle('Evidencia'),
        ...week.when(
          data: (data) => _content(context, data),
          loading: () => const [
            SizedBox(height: 8),
            SkeletonBlock(height: 80),
            SizedBox(height: 12),
            SkeletonBlock(height: 80),
          ],
          error: (error, _) => [
            const SizedBox(height: 8),
            ErrorPanel(
              message: errorMessage(error),
              onRetry: () => ref.invalidate(myWeekProvider(null)),
            ),
          ],
        ),
      ],
    );
  }

  List<Widget> _content(BuildContext context, MyWeek week) {
    final muted = AppText.body(
      15,
      FontWeight.w400,
      color: AppColors.muted,
      height: 1.35,
    );
    final indicators = week.awaitingEvidence;
    final deliverables = week.openDeliverables;

    List<Widget> rows({required bool inReview}) => [
      for (final item in indicators)
        if ((item.indicator.evidence == EvidenceStatus.inReview) == inReview)
          _PendingIndicator(
            item,
            onTap: () => context.go(
              AppRoutes.indicator(AppRoutes.evidence, item.indicator.id),
            ),
          ),
      for (final deliverable in deliverables)
        if ((deliverable.status == DeliverableStatus.inReview) == inReview)
          DeliverableRow(
            deliverable,
            onTap: () => context.go(
              AppRoutes.deliverable(AppRoutes.evidence, deliverable.id),
            ),
          ),
    ];

    final toSend = rows(inReview: false);
    final reviewing = rows(inReview: true);

    return [
      Text(week.week.label, style: muted),
      const SizedBox(height: 14),
      if (!week.acceptsEvidence) ...[
        const SideNote('Semana cerrada'),
        const SizedBox(height: 12),
      ],
      if (toSend.isEmpty && reviewing.isEmpty)
        const ChamferBox(
          color: AppColors.commissionSurface,
          child: IconStatus(MarkKind.ok, 'Evidencia al día'),
        ),
      if (toSend.isNotEmpty)
        WeekSection(
          title: 'Por enviar o corregir',
          icon: Icons.attach_file,
          color: AppColors.weekSurface,
          children: toSend,
        ),
      if (reviewing.isNotEmpty) ...[
        const SizedBox(height: 12),
        WeekSection(
          title: 'En revisión',
          icon: Icons.schedule_outlined,
          color: AppColors.receiptSurface,
          children: reviewing,
        ),
      ],
      const SizedBox(height: 4),
      Align(
        alignment: Alignment.centerLeft,
        child: TextLink(
          week.weekNumber > 1 ? 'Ver historial en Mi semana' : 'Ver mi semana',
          icon: Icons.calendar_today_outlined,
          onTap: () => context.go(AppRoutes.week),
        ),
      ),
    ];
  }
}

class _PendingIndicator extends StatelessWidget {
  const _PendingIndicator(this.item, {required this.onTap});

  final WeekIndicator item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (kind, text) = evidenceMark(item);
    final observation = item.indicator.evidence == EvidenceStatus.observed
        ? item.evidence.firstOrNull?.reviewNote
        : null;
    return OpenRow(
      onTap: onTap,
      icon: Icons.checklist_rounded,
      showRule: false,
      children: [
        Text(
          item.indicator.name,
          style: AppText.body(15, FontWeight.w600, height: 1.2),
        ),
        const SizedBox(height: 3),
        IconStatus(kind, text),
        if (observation != null) ...[
          const SizedBox(height: 2),
          Text(
            observation,
            style: AppText.body(
              12.5,
              FontWeight.w600,
              color: AppColors.alert,
              height: 1.3,
            ),
          ),
        ],
      ],
    );
  }
}
