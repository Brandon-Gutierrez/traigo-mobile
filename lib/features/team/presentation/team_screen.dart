import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/async_page.dart';
import '../../../core/ui/error_panel.dart';
import '../../../core/ui/ficha.dart';
import '../../../core/ui/refreshable_page.dart';
import '../../../core/ui/skeleton_block.dart';
import '../application/team_providers.dart';
import '../domain/bonus.dart';
import '../domain/team_week.dart';
import 'week_block.dart';
import 'week_widgets.dart';

/// «Equipo»: lo cobrado en la semana, los escalones del premio con mi parte y
/// todas las semanas de la campaña.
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
          data: _content,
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

  List<Widget> _content(TeamWeek team) {
    final reached = BonusRules.levelFor(team.collected, team.week.target);
    // Se resalta el escalón alcanzado; si no hay ninguno, la meta (100 %).
    final highlighted = reached == BonusLevel.none
        ? BonusLevel.complete
        : reached;
    final share = (team.myShareRate * 100).round();
    final (mark, status) = complianceMark(team.myCompliance);

    return [
      WeekBlock(
        title: 'Cobrado',
        period: team.week.label,
        percent: team.percent,
        collected: team.collected,
        target: team.week.target,
      ),
      const SizedBox(height: 14),
      const SectionHeader(
        'Escalones de premio',
        icon: Icons.emoji_events_outlined,
      ),
      _TierTable(
        header: ['NIVEL', 'VENTAS', 'EQUIPO', 'TU $share %'],
        rows: [
          for (final tier in team.tiers)
            (
              cells: [
                '${tier.thresholdPercent} % · ${tier.tier.label.toLowerCase()}',
                tier.salesNeeded.format(symbol: false),
                tier.fund.format(symbol: false),
                tier.myShare.format(symbol: false),
              ],
              highlighted: tier.tier == highlighted,
            ),
        ],
      ),
      const SizedBox(height: 6),
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 3,
        children: [
          Text(
            'Tu KPI ${team.myPartialScorePercent} % · Mínimo ${team.myMinimumPercent} %',
            style: AppText.body(13, FontWeight.w600),
          ),
          StatusMark(mark, status),
        ],
      ),
      const SizedBox(height: 3),
      Text(
        'Montos en Bs. Para cobrar tu parte debes cumplir tu KPI. La parte no ganada no se reparte.',
        style: AppText.body(12.5, FontWeight.w400, color: AppColors.muted),
      ),
      const SizedBox(height: 14),
      const SectionHeader(
        'Todas las semanas',
        icon: Icons.calendar_month_outlined,
        iconColor: AppColors.ink,
      ),
      for (final week in team.weeks) _WeekRow(week),
    ];
  }
}

typedef _TierCells = ({List<String> cells, bool highlighted});

/// Cuatro columnas que se achican juntas si la letra no entra.
class _TierTable extends StatelessWidget {
  const _TierTable({required this.header, required this.rows});

  final List<String> header;
  final List<_TierCells> rows;

  static const _flex = [16, 9, 9, 8];

  Widget _row(List<Widget> cells) => Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      for (final (index, cell) in cells.indexed) ...[
        if (index > 0) const SizedBox(width: 6),
        Expanded(
          flex: _flex[index],
          child: index == 0
              ? cell
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: cell,
                ),
        ),
      ],
    ],
  );

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2, bottom: 4),
          child: _row([
            for (final title in header) Text(title, style: AppText.label()),
          ]),
        ),
        for (final row in rows)
          Semantics(
            label:
                '${row.cells[0]}: ventas ${row.cells[1]}, equipo ${row.cells[2]}, '
                'tu parte ${row.cells[3]}${row.highlighted ? ' (resaltado)' : ''}',
            excludeSemantics: true,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              decoration: BoxDecoration(
                color: row.highlighted ? AppColors.weekSurface : null,
                border: const Border(
                  top: BorderSide(color: AppColors.rule, width: 2),
                ),
              ),
              child: _row([
                Text(
                  row.cells[0],
                  style: AppText.body(13, FontWeight.w600, height: 1.2),
                ),
                Text(row.cells[1], style: AppText.mono(12.5)),
                Text(row.cells[2], style: AppText.mono(12.5)),
                Text(
                  row.cells[3],
                  style: AppText.mono(
                    12.5,
                    weight: FontWeight.w700,
                    color: AppColors.violet,
                  ),
                ),
              ]),
            ),
          ),
      ],
    );
  }
}

class _WeekRow extends StatelessWidget {
  const _WeekRow(this.item);

  final CampaignWeek item;

  @override
  Widget build(BuildContext context) {
    final week = item.week;
    final weight = item.isCurrent ? FontWeight.w700 : FontWeight.w400;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
      decoration: BoxDecoration(
        color: item.isCurrent ? AppColors.receiptSurface : null,
        border: const Border(top: BorderSide(color: AppColors.rule, width: 2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(week.label, style: AppText.body(14, weight)),
              ),
              if (item.isCurrent)
                Text('Actual', style: AppText.body(12, FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 2),
          Wrap(
            spacing: 16,
            children: [
              Text(
                'meta ${week.target.formatInline()}',
                style: AppText.mono(12.5),
              ),
              Text(
                'premio ${week.basePrize.formatInline()}',
                style: AppText.mono(12.5),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
