import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/async_page.dart';
import '../../../core/ui/cut_button.dart';
import '../../../core/ui/error_panel.dart';
import '../../../core/ui/ficha.dart';
import '../../../core/ui/form_pieces.dart';
import '../../../core/ui/skeleton_block.dart';
import '../../orders/presentation/order_widgets.dart' show weekdayDate;
import '../../team/presentation/week_widgets.dart' show WeekSection;
import '../domain/admin.dart';
import '../domain/payouts.dart';
import 'commissions_screen.dart' show monthName;

typedef ReportSelection = ({String period, ReportOptions options});

final _reportPreview = FutureProvider.autoDispose
    .family<List<ReportFact>, (ReportType, String)>(
      (ref, query) => ref
          .watch(adminRepositoryProvider)
          .previewReport(query.$1, period: query.$2),
    );

class ReportOptionsSheet extends ConsumerStatefulWidget {
  const ReportOptionsSheet({
    super.key,
    required this.type,
    required this.today,
    this.week,
    this.month,
  });

  final ReportType type;
  final DateTime today;
  final int? week;
  final String? month;

  @override
  ConsumerState<ReportOptionsSheet> createState() => _ReportOptionsSheetState();
}

class _ReportOptionsSheetState extends ConsumerState<ReportOptionsSheet> {
  late var _day = widget.today;
  late var _week = widget.week ?? 1;
  late var _month = DateTime.parse(
    '${widget.month ?? monthKey(widget.today)}-01',
  );
  late var _includeDetail = widget.type == ReportType.week;
  var _summaryOnly = false;

  ReportType get _type => widget.type;

  Future<void> _chooseDay() async {
    final day = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(2026),
      lastDate: widget.today,
      helpText: 'Día de caja',
    );
    if (day != null && mounted) setState(() => _day = day);
  }

  String get _period => switch (_type) {
    ReportType.week => '$_week',
    ReportType.cash =>
      '${monthKey(_day)}-${_day.day.toString().padLeft(2, '0')}',
    ReportType.commissions => monthKey(_month),
  };

  void _submit() {
    Navigator.pop<ReportSelection>(context, (
      period: _period,
      options: ReportOptions(
        summaryOnly: _summaryOnly,
        includeDetail: _includeDetail,
      ),
    ));
  }

  List<String> get _sheets => [
    'Resumen',
    if (!_summaryOnly)
      ...switch (_type) {
        ReportType.week => [
          'Cierre',
          'KPI',
          'Bono',
          'Pagos',
          if (_includeDetail) 'Entregas (si aplica)',
        ],
        ReportType.cash => ['Caja', 'Cierre', 'Cobros', 'Por cobrar'],
        ReportType.commissions => [
          'Por persona',
          'Por producto',
          'Detalle',
          if (_includeDetail) 'Ajustes y devoluciones',
          'Liquidación',
        ],
      },
  ];

  @override
  Widget build(BuildContext context) {
    final query = (_type, _period);
    final preview = ref.watch(_reportPreview(query));
    final (title, label) = switch (_type) {
      ReportType.week => (
        'Excel semanal',
        'Incluir entregas cuando correspondan',
      ),
      ReportType.cash => ('Excel de caja', 'Solo métodos con diferencias'),
      ReportType.commissions => (
        'Excel de comisiones',
        'Separar ajustes y devoluciones',
      ),
    };
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
      children: [
        PageTitle(title, size: 26),
        const SizedBox(height: 12),
        WeekSection(
          title: 'Qué incluir',
          icon: Icons.tune,
          color: AppColors.receiptSurface,
          children: [
            _periodPicker(),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Solo resumen'),
              value: _summaryOnly,
              onChanged: (value) =>
                  setState(() => _summaryOnly = value ?? false),
            ),
            if (!_summaryOnly)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(label),
                value: _includeDetail,
                onChanged: (value) =>
                    setState(() => _includeDetail = value ?? false),
              ),
          ],
        ),
        const SizedBox(height: 12),
        WeekSection(
          title: 'Vista del Excel',
          icon: Icons.table_chart_outlined,
          color: AppColors.commissionSurface,
          children: [
            ...preview.when(
              data: (facts) => [
                for (final fact in facts)
                  DetailRow(
                    fact.unit == null || !fact.label.endsWith(' ${fact.unit}')
                        ? fact.label
                        : fact.label.substring(
                            0,
                            fact.label.length - fact.unit!.length - 1,
                          ),
                    fact.displayValue,
                  ),
              ],
              loading: () => const [SkeletonBlock(height: 66)],
              error: (error, _) => [
                ErrorNotice(
                  errorMessage(error),
                  action: TextButton(
                    onPressed: () => ref.invalidate(_reportPreview(query)),
                    child: const Text('Reintentar vista previa'),
                  ),
                ),
              ],
            ),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final name in _sheets)
                  Chip(
                    label: Text(name),
                    side: BorderSide.none,
                    backgroundColor: AppColors.bg,
                  ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        CutButton(
          label: 'Exportar Excel',
          icon: Icons.download_outlined,
          onPressed: _submit,
        ),
      ],
    );
  }

  Widget _periodPicker() {
    switch (_type) {
      case ReportType.cash:
        return PickerField(
          value: '${weekdayDate(_day)} ${_day.year}',
          icon: Icons.calendar_today_outlined,
          semanticLabel: 'Cambiar fecha de caja',
          onTap: _chooseDay,
        );
      case ReportType.week:
        return DropdownButtonFormField<int>(
          initialValue: _week,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Semana'),
          items: [
            for (var number = widget.week ?? 1; number >= 1; number--)
              DropdownMenuItem(value: number, child: Text('Semana $number')),
          ],
          onChanged: (value) {
            if (value != null) setState(() => _week = value);
          },
        );
      case ReportType.commissions:
        final name = monthName(monthKey(_month));
        return Row(
          children: [
            IconButton(
              onPressed: _month.year == 2026 && _month.month == 1
                  ? null
                  : () => _moveMonth(-1),
              tooltip: 'Mes anterior',
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Text(
                '${name[0].toUpperCase()}${name.substring(1)} ${_month.year}',
                textAlign: TextAlign.center,
              ),
            ),
            IconButton(
              onPressed:
                  _month.isBefore(
                    DateTime(widget.today.year, widget.today.month),
                  )
                  ? () => _moveMonth(1)
                  : null,
              tooltip: 'Mes siguiente',
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        );
    }
  }

  void _moveMonth(int delta) =>
      setState(() => _month = DateTime(_month.year, _month.month + delta));
}
