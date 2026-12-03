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
import '../domain/bonus.dart';
import '../domain/team_week.dart';
import 'week_block.dart';
import 'week_widgets.dart';

class TeamScreen extends ConsumerWidget {
  const TeamScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final team = ref.watch(teamWeekProvider);

    return RefreshablePage(
      onRefresh: () {
        ref.invalidate(teamWeekProvider);
        return ref.read(teamWeekProvider.future);
      },
      children: [
        const PageTitle('Bono del equipo'),
        const SizedBox(height: 12),
        ...team.when(
          data: (data) => _content(context, data),
          loading: () => const [
            SkeletonBlock(height: 120),
            SizedBox(height: 14),
            SkeletonBlock(height: 140),
          ],
          error: (error, _) => [
            ErrorPanel(
              message: errorMessage(error),
              onRetry: () => ref.invalidate(teamWeekProvider),
            ),
          ],
        ),
      ],
    );
  }

  List<Widget> _content(BuildContext context, TeamWeek team) {
    final reached = BonusRules.levelFor(team.collected, team.week.target);
    final estimateAt = team.percent >= 100 ? reached : BonusLevel.complete;
    final share = (team.myShareRate * 100).round();
    final (kind, status) = complianceMark(team.myCompliance);
    final estimate = team.tiers
        .where((tier) => tier.tier == estimateAt)
        .firstOrNull;

    return [
      WeekBlock(
        title: 'Cobrado esta semana',
        period: team.week.label,
        percent: team.percent,
        collected: team.collected,
        target: team.week.target,
        showRing: true,
        note: reached == BonusLevel.none
            ? null
            : 'Bono ${reached.label.toLowerCase()} alcanzado',
      ),
      const SizedBox(height: 12),
      WeekSection(
        title: 'Tu avance',
        icon: Icons.calendar_today_outlined,
        color: AppColors.weekSurface,
        trailing: TextLink(
          'Mi semana',
          icon: Icons.chevron_right,
          onTap: () => context.go(AppRoutes.week),
        ),
        children: [
          DetailRow(
            'Avance ${team.myPartialScorePercent} %',
            'Mínimo ${team.myMinimumPercent} %',
          ),
          if (estimate != null)
            DetailRow('Tu parte estimada', estimate.myShare.format()),
          const SizedBox(height: 4),
          IconStatus(kind, status),
        ],
      ),
      const SizedBox(height: 12),
      WeekSection(
        title: 'Niveles del bono',
        icon: Icons.emoji_events_outlined,
        children: [
          Text(
            'Tu parte es el $share % si cumples tu mínimo.',
            style: AppText.body(13, FontWeight.w500, color: AppColors.muted),
          ),
          for (final tier in team.tiers) ...[
            const SizedBox(height: 8),
            _BonusTier(tier, reached: tier.tier == reached),
          ],
          const SizedBox(height: 8),
          Text(
            'La parte de quien no cumple queda sin repartir.',
            style: AppText.body(12.5, FontWeight.w400, color: AppColors.muted),
          ),
        ],
      ),
      const SizedBox(height: 12),
      WeekSection(
        title: 'Semanas de la campaña',
        icon: Icons.calendar_month_outlined,
        color: AppColors.receiptSurface,
        children: [for (final week in team.weeks) _WeekRow(week)],
      ),
    ];
  }
}

class _BonusTier extends StatelessWidget {
  const _BonusTier(this.tier, {required this.reached});

  final TierRow tier;
  final bool reached;

  @override
  Widget build(BuildContext context) {
    final title = '${tier.thresholdPercent} % · ${tier.tier.label}';
    return ChamferBox(
      color: reached ? AppColors.commissionSurface : AppColors.bg,
      padding: const EdgeInsets.fromLTRB(11, 8, 11, 8),
      cut: 9,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (reached)
            IconStatus(MarkKind.ok, title)
          else
            Text(title, style: AppText.body(14, FontWeight.w700)),
          const SizedBox(height: 2),
          Wrap(
            spacing: 12,
            runSpacing: 2,
            children: [
              Text(
                'Meta ${tier.salesNeeded.formatInline()}',
                style: AppText.body(12, FontWeight.w500),
              ),
              Text(
                'Equipo ${tier.fund.formatInline()}',
                style: AppText.body(12, FontWeight.w500),
              ),
            ],
          ),
          DetailRow(
            'Tu parte',
            tier.myShare.format(),
            valueStyle: AppText.display(
              17,
              color: reached ? AppColors.commissionInk : AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _WeekRow extends StatelessWidget {
  const _WeekRow(this.item);

  final CampaignWeek item;

  @override
  Widget build(BuildContext context) {
    final week = item.week;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (item.isCurrent)
            DetailRow(week.label, 'Esta semana')
          else
            Text(week.label, style: AppText.body(14, FontWeight.w700)),
          const SizedBox(height: 2),
          Wrap(
            spacing: 12,
            runSpacing: 2,
            children: [
              Text(
                'Meta ${week.target.formatInline()}',
                style: AppText.body(12.5, FontWeight.w500),
              ),
              Text(
                'Premio ${week.basePrize.formatInline()}',
                style: AppText.body(12.5, FontWeight.w500),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
