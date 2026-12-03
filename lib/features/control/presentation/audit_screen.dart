import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_routes.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/providers.dart';
import '../../../core/share/report_sharer.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/async_page.dart';
import '../../../core/ui/chamfer.dart';
import '../../../core/ui/cut_button.dart';
import '../../../core/ui/error_panel.dart';
import '../../../core/ui/ficha.dart';
import '../../../core/ui/form_pieces.dart';
import '../../../core/ui/refreshable_page.dart';
import '../../../core/ui/skeleton_block.dart';
import '../../orders/presentation/order_widgets.dart';
import '../application/control_providers.dart';
import '../domain/admin.dart';
import '../domain/payouts.dart';
import 'panel_widgets.dart';
import 'report_options_sheet.dart';

/// Reportes en Excel y el historial de cambios.
class AuditScreen extends ConsumerStatefulWidget {
  const AuditScreen({super.key});

  @override
  ConsumerState<AuditScreen> createState() => _AuditScreenState();
}

enum _AuditTab { history, reports }

class _AuditScreenState extends ConsumerState<AuditScreen> {
  _AuditTab _tab = _AuditTab.history;
  int _pages = 1;

  /// El reporte que se está bajando.
  ReportType? _busy;

  Future<void> _download(
    ReportType type,
    String period,
    String filename,
    ReportOptions options,
  ) async {
    if (_busy != null) return;
    setState(() => _busy = type);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final bytes = await ref
          .read(adminRepositoryProvider)
          .downloadReport(type, period: period, options: options);
      if (!mounted) return;
      await ref.read(reportSharerProvider).share(filename, bytes);
    } on ApiException catch (e) {
      if (mounted) messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } on PlatformException {
      if (mounted) {
        messenger.showSnackBar(
          const SnackBar(content: Text('El celular no pudo abrir el archivo.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _chooseReport(
    ReportType type,
    DateTime today, {
    int? week,
    String? month,
  }) async {
    final selected = await showModalBottomSheet<ReportSelection>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ReportOptionsSheet(
        type: type,
        today: today,
        week: week,
        month: month,
      ),
    );
    if (selected == null || !mounted) return;
    final name = switch (type) {
      ReportType.week => 'semana',
      ReportType.cash => 'caja',
      ReportType.commissions => 'comisiones',
    };
    await _download(
      type,
      selected.period,
      'traigo-$name-${selected.period}.xlsx',
      selected.options,
    );
  }

  @override
  Widget build(BuildContext context) {
    return RefreshablePage(
      scrollKey: _tab,
      onRefresh: _refresh,
      children: [
        BackLink('Más', onTap: () => context.go(AppRoutes.more)),
        const PageTitle('Auditoría y reportes', size: 28),
        const SizedBox(height: 6),
        FilterPills(
          options: const [
            (_AuditTab.history, 'Historial'),
            (_AuditTab.reports, 'Reportes Excel'),
          ],
          selected: _tab,
          onSelected: (tab) => setState(() => _tab = tab),
        ),
        const SizedBox(height: 12),
        ...switch (_tab) {
          _AuditTab.history => _history(),
          _AuditTab.reports => _reports(),
        },
      ],
    );
  }

  Future<void> _refresh() async {
    if (_tab == _AuditTab.history) {
      if (_pages != 1) setState(() => _pages = 1);
      ref.invalidate(auditProvider);
      await ref.read(auditProvider(1).future);
      return;
    }
    ref.invalidate(weekBonusProvider(null));
    ref.invalidate(commissionsViewProvider(null));
    await Future.wait([
      ref.read(weekBonusProvider(null).future),
      ref.read(commissionsViewProvider(null).future),
    ]);
  }

  List<Widget> _reports() {
    final today = ref.watch(todayProvider)();
    // El bono lo ven Jime y Dirección: de ahí salen el número y las fechas.
    final week = ref.watch(weekBonusProvider(null)).value;
    // El mismo mes que muestra Comisiones: el que toca liquidar.
    final month =
        ref.watch(commissionsViewProvider(null)).value?.data.month ??
        monthKey(today);
    return [
      _ReportRow(
        title: 'Semana',
        detail: 'Metas, bonos y pagos',
        icon: Icons.date_range_outlined,
        busy: _busy == ReportType.week,
        onTap: _busy != null || week == null
            ? null
            : () =>
                  _chooseReport(ReportType.week, today, week: week.weekNumber),
      ),
      _ReportRow(
        title: 'Caja diaria',
        detail: 'Cobros y diferencias',
        icon: Icons.account_balance_wallet_outlined,
        busy: _busy == ReportType.cash,
        onTap: _busy == null
            ? () => _chooseReport(ReportType.cash, today)
            : null,
      ),
      _ReportRow(
        title: 'Comisiones',
        detail: 'Ventas y devoluciones',
        icon: Icons.payments_outlined,
        busy: _busy == ReportType.commissions,
        onTap: _busy == null
            ? () => _chooseReport(ReportType.commissions, today, month: month)
            : null,
      ),
    ];
  }

  List<Widget> _history() {
    final pages = [
      for (var page = 1; page <= _pages; page++) ref.watch(auditProvider(page)),
    ];
    final entries = [
      for (final page in pages.takeWhile((page) => page.hasValue))
        ...page.requireValue.items,
    ];
    final unavailable = pages.indexWhere((page) => !page.hasValue);
    final pending = unavailable < 0 ? null : pages[unavailable];
    return [
      ..._timeline(entries),
      if (pending != null) ...[
        const SizedBox(height: 8),
        if (pending.hasError)
          ErrorPanel(
            message: errorMessage(pending.error!),
            onRetry: () => ref.invalidate(auditProvider(unavailable + 1)),
          )
        else
          const SkeletonBlock(height: 54),
      ] else if (entries.isEmpty)
        const HintText('Todavía no hay cambios registrados.')
      else if (pages.last.requireValue.hasMore) ...[
        const SizedBox(height: 8),
        CutButton(
          label: 'Ver más cambios',
          icon: Icons.expand_more,
          height: 48,
          fontSize: 17,
          color: AppColors.ink,
          onPressed: () => setState(() => _pages++),
        ),
      ],
    ];
  }

  Iterable<Widget> _timeline(List<AuditEntry> entries) sync* {
    final groups = <DateTime, List<AuditEntry>>{};
    for (final entry in entries) {
      final date = DateUtils.dateOnly(entry.at.toLocal());
      (groups[date] ??= []).add(entry);
    }
    for (final (index, group) in groups.entries.indexed) {
      final at = group.key;
      final day = weekdayDate(at);
      yield ChamferBox(
        color: index.isEven ? AppColors.weekSurface : AppColors.receiptSurface,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(
              '${day[0].toUpperCase()}${day.substring(1)} ${at.year}',
              icon: Icons.calendar_today_outlined,
              showRule: false,
            ),
            for (final entry in group.value)
              _Entry(entry, localTime: entry.at.toLocal()),
          ],
        ),
      );
      yield const SizedBox(height: 10);
    }
  }
}

class _ReportRow extends StatelessWidget {
  const _ReportRow({
    required this.title,
    required this.detail,
    required this.icon,
    required this.busy,
    required this.onTap,
  });

  final String title;
  final String detail;
  final IconData icon;
  final bool busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: 'Excel: $title. $detail',
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
          color: AppColors.alt,
          child: Row(
            children: [
              ChamferBox(
                color: AppColors.receiptSurface,
                cut: 8,
                padding: const EdgeInsets.all(9),
                child: Icon(icon, size: 22, color: AppColors.ink),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppText.body(15, FontWeight.w600)),
                    Text(
                      detail,
                      style: AppText.body(
                        12.5,
                        FontWeight.w400,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (busy)
                const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 3),
                )
              else
                Icon(
                  Icons.chevron_right,
                  color: onTap == null ? AppColors.muted : AppColors.violet,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Entry extends StatelessWidget {
  const _Entry(this.entry, {required this.localTime});

  final AuditEntry entry;
  final DateTime localTime;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 2, right: 8),
              child: Icon(Icons.history, size: 17, color: AppColors.violet),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    children: [
                      Text(
                        entry.actorName,
                        style: AppText.body(14, FontWeight.w700),
                      ),
                      Text(
                        clockTime(localTime),
                        style: AppText.mono(12, color: AppColors.muted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    entry.description,
                    style: AppText.body(14, FontWeight.w400, height: 1.3),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
