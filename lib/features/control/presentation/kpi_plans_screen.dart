import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../app/app_routes.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/async_page.dart';
import '../../../core/ui/chamfer.dart';
import '../../../core/ui/error_panel.dart';
import '../../../core/ui/form_pieces.dart';
import '../../auth/application/session_controller.dart';
import '../../team/application/team_providers.dart';
import '../../team/data/team_api_repository.dart' show apiDate;
import '../../team/presentation/indicator_screen.dart' show KpiEvidenceForm;
import '../../team/presentation/week_widgets.dart';
import '../application/control_providers.dart';
import '../application/kpi_plans_providers.dart';
import '../domain/kpi_plan.dart';

String _dates(KpiPlan plan) =>
    '${apiDate(plan.startsOn)} al ${apiDate(plan.endsOn)}';
void _refresh(WidgetRef ref) {
  ref.invalidate(kpiPlanningProvider);
  ref.invalidate(myKpiPlanningProvider);
  ref.invalidate(myWeekProvider);
}

class KpiPlansScreen extends ConsumerStatefulWidget {
  const KpiPlansScreen({super.key, this.mine = false});
  final bool mine;
  @override
  ConsumerState<KpiPlansScreen> createState() => _KpiPlansScreenState();
}

class _KpiPlansScreenState extends ConsumerState<KpiPlansScreen> {
  String? _member;
  bool _futureOnly = true;
  @override
  Widget build(BuildContext context) => AsyncPage(
    provider: widget.mine ? myKpiPlanningProvider : kpiPlanningProvider,
    header: [
      BackLink(
        widget.mine ? 'Mi cuenta' : 'Más',
        onTap: () =>
            context.go(widget.mine ? AppRoutes.account : AppRoutes.more),
      ),
      PageTitle(
        widget.mine ? 'Mis KPI programados' : 'Programar KPI',
        subtitle: 'Semanas y rangos de fechas',
      ),
      const SizedBox(height: 12),
      if (!widget.mine)
        FilledButton.icon(
          onPressed: () => context.go('${AppRoutes.kpiPlans}/new'),
          icon: const Icon(Icons.add),
          label: const Text('Crear programación'),
        ),
    ],
    builder: (context, ref, data) {
      final plans =
          data.plans
              .where(
                (p) =>
                    (_member == null || p.memberId == _member) &&
                    (widget.mine || !_futureOnly || p.editable),
              )
              .toList()
            ..sort(
              (a, b) => widget.mine
                  ? b.startsOn.compareTo(a.startsOn)
                  : a.startsOn.compareTo(b.startsOn),
            );
      return [
        if (!widget.mine) ...[
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _member,
            decoration: const InputDecoration(labelText: 'Integrante'),
            items: [
              const DropdownMenuItem(value: null, child: Text('Todos')),
              for (final m in data.members)
                DropdownMenuItem(value: m.id, child: Text(m.name)),
            ],
            onChanged: (value) => setState(() => _member = value),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Solo períodos futuros'),
            value: _futureOnly,
            onChanged: (v) => setState(() => _futureOnly = v),
          ),
        ],
        if (plans.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Text('No hay KPI programados para esta selección.'),
          ),
        for (final plan in plans) ...[
          const SizedBox(height: 10),
          ChamferBox(
            color: AppColors.weekSurface,
            padding: EdgeInsets.zero,
            child: Material(
              type: MaterialType.transparency,
              child: ListTile(
                title: Text(
                  widget.mine
                      ? plan.label
                      : '${plan.memberName} · ${plan.label}',
                ),
                subtitle: Text(
                  '${_dates(plan)}\n${plan.indicators.length} indicadores · ${plan.editable ? 'Editable hasta el inicio' : 'Definición bloqueada'}',
                ),
                isThreeLine: true,
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.go(
                  '${widget.mine ? AppRoutes.myKpiPlans : AppRoutes.kpiPlans}/${plan.id}',
                ),
              ),
            ),
          ),
        ],
      ];
    },
  );
}

class KpiPlanEditorScreen extends ConsumerWidget {
  const KpiPlanEditorScreen({super.key, this.planId});
  final String? planId;
  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncPage(
    provider: kpiPlanningProvider,
    header: [
      BackLink('Programar KPI', onTap: () => context.go(AppRoutes.kpiPlans)),
      PageTitle(planId == null ? 'Nueva programación' : 'Editar programación'),
      const SizedBox(height: 12),
    ],
    builder: (context, ref, data) {
      final plan = data.plans.where((p) => p.id == planId).firstOrNull;
      if (planId != null && plan == null) {
        return [const Text('No encontramos esta programación.')];
      }
      if (plan != null && !plan.editable) {
        return [
          const SideNote(
            'El período ya empezó. Sus KPI no se pueden modificar.',
            alert: true,
          ),
        ];
      }
      return [
        _PlanForm(key: ValueKey(planId ?? 'new'), data: data, plan: plan),
      ];
    },
  );
}

class _IndicatorFields {
  _IndicatorFields({
    String name = '',
    String verified = '',
    String target = '',
    String weight = '100',
    this.unit = 'count',
  }) : name = TextEditingController(text: name),
       verified = TextEditingController(text: verified),
       target = TextEditingController(text: target),
       weight = TextEditingController(text: weight);
  final TextEditingController name, verified, target, weight;
  String unit;
  void dispose() {
    name.dispose();
    verified.dispose();
    target.dispose();
    weight.dispose();
  }
}

double? _number(String text) =>
    double.tryParse(text.trim().replaceAll(',', '.'));
String? _positive(String? text, {double max = 99999999.99}) {
  final value = _number(text ?? '');
  if (value == null ||
      !value.isFinite ||
      value <= 0 ||
      value > max ||
      !RegExp(r'^\d+([.,]\d{1,2})?$').hasMatch((text ?? '').trim())) {
    return 'Ingresa un valor mayor que 0, hasta $max, con máximo 2 decimales.';
  }
  return null;
}

class _PlanForm extends ConsumerStatefulWidget {
  const _PlanForm({super.key, required this.data, this.plan});
  final KpiPlanning data;
  final KpiPlan? plan;
  @override
  ConsumerState<_PlanForm> createState() => _PlanFormState();
}

class _PlanFormState extends ConsumerState<_PlanForm> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _label, _minimum;
  late final List<_IndicatorFields> _indicators;
  String? _member, _error;
  DateTimeRange? _range;
  bool _busy = false;
  String _requestKey = const Uuid().v4();

  @override
  void initState() {
    super.initState();
    final plan = widget.plan;
    _member = plan?.memberId;
    _label = TextEditingController(text: plan?.label ?? '');
    _minimum = TextEditingController(text: '${plan?.minimumPercent ?? 80}');
    if (plan != null) {
      _range = DateTimeRange(start: plan.startsOn, end: plan.endsOn);
    }
    _indicators = plan == null
        ? [_IndicatorFields()]
        : [
            for (final i in plan.indicators)
              _IndicatorFields(
                name: i.indicator.name,
                verified: i.howVerified,
                target: '${i.indicator.target}',
                weight: (i.indicator.weight * 100).toStringAsFixed(2),
                unit: i.unit.apiValue,
              ),
          ];
  }

  @override
  void dispose() {
    _label.dispose();
    _minimum.dispose();
    for (final i in _indicators) {
      i.dispose();
    }
    super.dispose();
  }

  void _changed() {
    _requestKey = const Uuid().v4();
    if (_error != null) setState(() => _error = null);
  }

  Future<void> _chooseDates() async {
    final now = ref.read(todayProvider)();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final range = await showDateRangePicker(
      context: context,
      firstDate: tomorrow,
      lastDate: DateTime(now.year + 10, 12, 31),
      initialDateRange: _range != null && !_range!.start.isBefore(tomorrow)
          ? _range
          : null,
      helpText: 'Período de evaluación',
      saveText: 'Usar fechas',
    );
    if (range != null && mounted) {
      setState(() => _range = range);
      _changed();
    }
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    final range = _range;
    final cents = _indicators.fold<int>(
      0,
      (sum, i) => sum + ((_number(i.weight.text) ?? 0) * 100).round(),
    );
    if (range == null || cents != 10000) {
      setState(
        () => _error = range == null
            ? 'Elige la fecha de inicio y fin.'
            : 'Los pesos deben sumar exactamente 100 %.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final data = <String, dynamic>{
      'member_id': _member,
      'label': _label.text.trim(),
      'starts_on': apiDate(range.start),
      'ends_on': apiDate(range.end),
      'minimum_percent': _number(_minimum.text),
      'indicators': [
        for (final i in _indicators)
          {
            'name': i.name.text.trim(),
            'how_verified': i.verified.text.trim(),
            'unit': i.unit,
            'target': _number(i.target.text),
            'weight_percent': _number(i.weight.text),
          },
      ],
    };
    try {
      await ref
          .read(kpiPlansRepositoryProvider)
          .save(data, id: widget.plan?.id, requestKey: _requestKey);
      if (!mounted) return;
      _refresh(ref);
      refreshPanelData(ProviderScope.containerOf(context, listen: false));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'KPI programados. La edición se bloqueará al comenzar el período.',
          ),
        ),
      );
      context.go(AppRoutes.kpiPlans);
    } catch (e) {
      if (mounted) setState(() => _error = errorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = _indicators.fold<double>(
      0,
      (sum, i) => sum + (_number(i.weight.text) ?? 0),
    );
    return Form(
      key: _form,
      onChanged: _changed,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SideNote(
            'Crea y ajusta los KPI antes del día de inicio. Desde ese día quedan bloqueadas sus metas, pesos y fechas.',
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            initialValue: _member,
            decoration: const InputDecoration(labelText: 'Responsable'),
            items: [
              for (final m in widget.data.members)
                DropdownMenuItem(value: m.id, child: Text(m.name)),
            ],
            onChanged: _busy || widget.plan != null
                ? null
                : (v) => setState(() => _member = v),
            validator: (v) => v == null ? 'Elige al integrante.' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _label,
            enabled: !_busy,
            maxLength: 100,
            decoration: const InputDecoration(labelText: 'Nombre del período'),
            validator: (v) =>
                v == null || v.trim().isEmpty ? 'Escribe el nombre.' : null,
          ),
          if (widget.data.weeks.isNotEmpty)
            DropdownButtonFormField<String>(
              decoration: const InputDecoration(
                labelText: 'Usar fechas de una semana (opcional)',
              ),
              items: [
                for (final w in widget.data.weeks)
                  DropdownMenuItem(
                    value: apiDate(w.startsOn),
                    child: Text(w.label),
                  ),
              ],
              onChanged: _busy
                  ? null
                  : (date) {
                      if (date != null) {
                        final w = widget.data.weeks.firstWhere(
                          (w) => apiDate(w.startsOn) == date,
                        );
                        setState(() {
                          _range = DateTimeRange(
                            start: w.startsOn,
                            end: w.endsOn,
                          );
                          _label.text = w.label;
                        });
                        _changed();
                      }
                    },
            ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _busy ? null : _chooseDates,
            icon: const Icon(Icons.date_range),
            label: Text(
              _range == null
                  ? 'Elegir inicio y fin'
                  : '${apiDate(_range!.start)} al ${apiDate(_range!.end)}',
            ),
          ),
          const Text(
            'Si las fechas coinciden con una semana de campaña, estos KPI se usarán en su bono. Los otros rangos tienen seguimiento independiente.',
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _minimum,
            enabled: !_busy,
            decoration: const InputDecoration(
              labelText: 'Cumplimiento mínimo (%)',
            ),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            validator: (v) => _positive(v, max: 100),
          ),
          const SizedBox(height: 18),
          for (var index = 0; index < _indicators.length; index++)
            _indicator(index),
          OutlinedButton.icon(
            onPressed: _busy || _indicators.length >= 30
                ? null
                : () => setState(
                    () => _indicators.add(_IndicatorFields(weight: '')),
                  ),
            icon: const Icon(Icons.add),
            label: const Text('Agregar indicador'),
          ),
          const SizedBox(height: 10),
          Text(
            'Peso total: ${total.toStringAsFixed(2)} % / 100 %',
            style: TextStyle(
              color: (total - 100).abs() < .001
                  ? AppColors.ink
                  : AppColors.alert,
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                _error!,
                style: const TextStyle(color: AppColors.alert),
              ),
            ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: Text(_busy ? 'Guardando…' : 'Guardar programación'),
          ),
        ],
      ),
    );
  }

  Widget _indicator(int index) {
    final i = _indicators[index];
    return Padding(
      key: ObjectKey(i),
      padding: const EdgeInsets.only(bottom: 16),
      child: ChamferBox(
        color: AppColors.alt,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Indicador ${index + 1}',
                    style: AppText.display(18),
                  ),
                ),
                if (_indicators.length > 1)
                  IconButton(
                    tooltip: 'Quitar indicador',
                    onPressed: _busy
                        ? null
                        : () {
                            setState(() => _indicators.removeAt(index));
                            i.dispose();
                            _changed();
                          },
                    icon: const Icon(Icons.delete_outline),
                  ),
              ],
            ),
            TextFormField(
              controller: i.name,
              enabled: !_busy,
              maxLength: 200,
              decoration: const InputDecoration(labelText: 'Nombre del KPI'),
              validator: (v) => v == null || v.trim().isEmpty
                  ? 'Escribe el indicador.'
                  : null,
            ),
            TextFormField(
              controller: i.verified,
              enabled: !_busy,
              maxLength: 1000,
              minLines: 1,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Cómo se verificará',
              ),
              validator: (v) => v == null || v.trim().isEmpty
                  ? 'Indica cómo verificarlo.'
                  : null,
            ),
            DropdownButtonFormField<String>(
              initialValue: i.unit,
              decoration: const InputDecoration(labelText: 'Unidad de la meta'),
              items: const [
                DropdownMenuItem(value: 'count', child: Text('Cantidad')),
                DropdownMenuItem(
                  value: 'percent',
                  child: Text('Porcentaje (%)'),
                ),
              ],
              onChanged: _busy ? null : (v) => setState(() => i.unit = v!),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: i.target,
              enabled: !_busy,
              decoration: const InputDecoration(labelText: 'Valor de la meta'),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              validator: (v) =>
                  _positive(v, max: i.unit == 'percent' ? 100 : 99999999.99),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: i.weight,
              enabled: !_busy,
              decoration: const InputDecoration(
                labelText: 'Peso en el cumplimiento (%)',
              ),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              validator: (v) => _positive(v, max: 100),
              onChanged: (_) => setState(() {}),
            ),
          ],
        ),
      ),
    );
  }
}

class KpiPlanDetailScreen extends ConsumerWidget {
  const KpiPlanDetailScreen({
    super.key,
    required this.planId,
    this.mine = false,
  });
  final String planId;
  final bool mine;

  Future<void> _review(
    BuildContext context,
    WidgetRef ref,
    String result,
    double? actual,
  ) async {
    var input = actual == null ? '' : '$actual';
    final key = GlobalKey<FormState>();
    final value = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Valor real del KPI'),
        content: Form(
          key: key,
          child: TextFormField(
            initialValue: input,
            onChanged: (value) => input = value,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Valor real'),
            validator: (v) {
              final n = _number(v ?? '');
              return n == null || !n.isFinite || n < 0 || n > 99999999
                  ? 'Ingresa un valor entre 0 y 99999999.'
                  : null;
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (key.currentState!.validate()) {
                Navigator.pop(context, _number(input));
              }
            },
            child: const Text('Validar'),
          ),
        ],
      ),
    );
    if (value == null || !context.mounted) return;
    final saved = await runPanelAction(
      context,
      () => ref.read(kpiPlansRepositoryProvider).review(result, value),
      success: 'Resultado registrado.',
    );
    if (saved && context.mounted) _refresh(ref);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => AsyncPage(
    provider: mine ? myKpiPlanningProvider : kpiPlanningProvider,
    header: [
      BackLink(
        mine ? 'Mis KPI' : 'Programar KPI',
        onTap: () =>
            context.go(mine ? AppRoutes.myKpiPlans : AppRoutes.kpiPlans),
      ),
    ],
    builder: (context, ref, data) {
      final plan = data.plans.where((p) => p.id == planId).firstOrNull;
      if (plan == null) {
        return [const Text('No encontramos esta programación.')];
      }
      final member = ref.watch(sessionControllerProvider).value!.member;
      return [
        PageTitle(plan.label, subtitle: '${plan.memberName} · ${_dates(plan)}'),
        const SizedBox(height: 12),
        if (!mine && plan.editable)
          FilledButton.icon(
            onPressed: () =>
                context.go('${AppRoutes.kpiPlans}/${plan.id}/edit'),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Editar KPI'),
          ),
        if (!plan.started)
          const SideNote(
            'La definición se puede editar hasta antes del día de inicio. Las evidencias se habilitarán al comenzar.',
          ),
        if (plan.started)
          Text(
            '${plan.complete ? 'Cumplimiento' : 'Avance parcial'}: ${plan.scorePercent.toStringAsFixed(2)} % · mínimo ${plan.minimumPercent} %',
          ),
        if (plan.complete)
          Text(
            plan.scorePercent >= plan.minimumPercent
                ? 'Cumple el KPI del período'
                : 'No cumple el mínimo del período',
          ),
        for (final item in plan.indicators) ...[
          const SizedBox(height: 16),
          WeekSection(
            title: item.indicator.name,
            icon: Icons.insights_outlined,
            children: [
              Text(item.howVerified),
              const SizedBox(height: 8),
              Text(
                'Meta: ${item.indicator.target}${item.unit.apiValue == 'percent' ? ' %' : ''} · peso ${(item.indicator.weight * 100).toStringAsFixed(2)} %',
              ),
              Text('Valor real: ${item.indicator.actual ?? 'Pendiente'}'),
              for (final evidence in item.evidence)
                AttachmentRow(
                  kind: evidence.kind,
                  url: evidence.url,
                  title: evidenceTitle(evidence),
                  children: [
                    Text(evidence.status.label),
                    if (evidence.note != null) Text(evidence.note!),
                    if (evidence.reviewNote != null) Text(evidence.reviewNote!),
                  ],
                ),
              if (!mine && plan.acceptsEvidence) ...[
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () => _review(
                    context,
                    ref,
                    item.indicator.id,
                    item.indicator.actual,
                  ),
                  child: const Text('Registrar resultado'),
                ),
                if (item.evidence.isNotEmpty &&
                    !ref.watch(appConfigProvider).isDemo)
                  TextButton(
                    onPressed: () => context.go(
                      AppRoutes.pendingEvidence(item.indicator.id),
                    ),
                    child: const Text('Revisar adjuntos'),
                  ),
              ],
            ],
          ),
          if (mine && plan.acceptsEvidence && !item.isValidated)
            KpiEvidenceForm(
              key: ValueKey(item.indicator.id),
              resultId: item.indicator.id,
              canSell: member.role.canSell,
              submitEvidence: (e) => ref
                  .read(kpiPlansRepositoryProvider)
                  .submitEvidence(item.indicator.id, e),
              onSent: () => _refresh(ref),
            ),
        ],
      ];
    },
  );
}
