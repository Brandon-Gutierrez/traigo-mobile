/// Las 8 entregas de Sistemas y la revisión de cada una.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/async_page.dart';
import '../../../core/ui/dialogs.dart';
import '../../../core/ui/ficha.dart';
import '../../../core/ui/form_pieces.dart';
import '../../team/domain/my_week.dart';
import '../../team/presentation/week_widgets.dart';
import '../application/control_providers.dart';
import 'panel_widgets.dart';

class DeliverablesScreen extends StatelessWidget {
  const DeliverablesScreen({
    super.key,
    required this.backLabel,
    required this.backRoute,
    required this.routeFor,
  });

  final String backLabel;
  final String backRoute;
  final String Function(String id) routeFor;

  @override
  Widget build(BuildContext context) {
    return AsyncPage(
      provider: controlDeliverablesProvider,
      header: [
        BackLink(backLabel, onTap: () => context.go(backRoute)),
        const PageTitle('Entregas de Sistemas', size: 28),
        const SizedBox(height: 4),
        const HintText(
          'Para el primer bono, cada persona necesita sus 4 entregas validadas a tiempo.',
        ),
      ],
      builder: (context, ref, deliverables) {
        final reviewing = <Deliverable>[];
        final awaiting = <Deliverable>[];
        final validated = <Deliverable>[];
        for (final delivery in deliverables) {
          switch (delivery.status) {
            case DeliverableStatus.inReview:
              reviewing.add(delivery);
            case DeliverableStatus.pending || DeliverableStatus.notValidated:
              awaiting.add(delivery);
            case DeliverableStatus.onTime || DeliverableStatus.late:
              validated.add(delivery);
          }
        }
        return [
          if (deliverables.isEmpty) const HintText('Todavía no hay entregas.'),
          for (final (title, icon, color, items) in [
            (
              'Por revisar',
              Icons.rate_review_outlined,
              AppColors.weekSurface,
              reviewing,
            ),
            (
              'Por enviar o corregir',
              Icons.schedule_outlined,
              AppColors.alt,
              awaiting,
            ),
            ('Validadas', Icons.task_alt, AppColors.receiptSurface, validated),
          ])
            if (items.isNotEmpty) ...[
              const SizedBox(height: 12),
              WeekSection(
                title: title,
                icon: icon,
                color: color,
                children: [
                  for (final d in items)
                    OpenRow(
                      showRule: false,
                      onTap: () => context.go(routeFor(d.id)),
                      children: [
                        Text(
                          d.title,
                          style: AppText.body(
                            14.5,
                            FontWeight.w600,
                            height: 1.2,
                          ),
                        ),
                        HintText(
                          [
                            d.memberName,
                            'Vence ${dayMonth(d.dueOn)}',
                            if (d.deliveredOn case final date?)
                              'Entregada ${dayMonth(date)}',
                          ].nonNulls.join(' · '),
                        ),
                        const SizedBox(height: 4),
                        IconStatus(deliverableMark(d.status), d.status.label),
                      ],
                    ),
                ],
              ),
            ],
        ];
      },
    );
  }
}

class DeliverableReviewScreen extends StatelessWidget {
  const DeliverableReviewScreen({
    super.key,
    required this.deliverableId,
    required this.listRoute,
  });

  final String deliverableId;
  final String listRoute;

  @override
  Widget build(BuildContext context) {
    return AsyncPage(
      provider: controlDeliverablesProvider,
      header: [BackLink('Entregas', onTap: () => context.go(listRoute))],
      builder: (context, ref, deliverables) {
        final deliverable = deliverables
            .where((d) => d.id == deliverableId)
            .firstOrNull;
        if (deliverable == null) {
          return [
            Text(
              'No encontramos esa entrega.',
              style: AppText.body(15, FontWeight.w400, color: AppColors.muted),
            ),
          ];
        }
        return [
          _ReviewBody(
            deliverable,
            listRoute: listRoute,
            key: ValueKey(deliverable.id),
          ),
        ];
      },
    );
  }
}

class _ReviewBody extends ConsumerStatefulWidget {
  const _ReviewBody(this.deliverable, {required this.listRoute, super.key});

  final Deliverable deliverable;
  final String listRoute;

  @override
  ConsumerState<_ReviewBody> createState() => _ReviewBodyState();
}

class _ReviewBodyState extends ConsumerState<_ReviewBody> {
  /// La fecha real: viene la que puso quien entregó y Jime la comprueba.
  late DateTime? _deliveredOn = widget.deliverable.deliveredOn;

  Deliverable get _d => widget.deliverable;

  Future<void> _pickDate() async {
    final today = ref.read(todayProvider)();
    FocusManager.instance.primaryFocus?.unfocus();
    final picked = await showDatePicker(
      context: context,
      initialDate: _deliveredOn ?? today,
      firstDate: _d.dueOn.subtract(const Duration(days: 90)),
      lastDate: today,
      helpText: 'Fecha real de entrega',
    );
    if (picked != null && mounted) setState(() => _deliveredOn = picked);
  }

  Future<void> _validate() async {
    final date = _deliveredOn!;
    final ok = await runPanelAction(
      context,
      () => ref
          .read(reviewRepositoryProvider)
          .validateDeliverable(_d.id, deliveredOn: date),
      success: 'Entrega validada.',
    );
    if (ok && mounted) context.go(widget.listRoute);
  }

  Future<void> _reject() async {
    final reason = await askReason(
      context,
      title: '¿No validar la entrega?',
      body: 'Quien entrega ve tu nota y puede volver a enviarla.',
      label: 'Qué falta',
      action: 'No validar',
      destructive: true,
    );
    if (reason == null || !mounted) return;
    final ok = await runPanelAction(
      context,
      () => ref
          .read(reviewRepositoryProvider)
          .rejectDeliverable(_d.id, note: reason),
      success: 'Entrega no validada.',
    );
    if (ok && mounted) context.go(widget.listRoute);
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    final url = d.evidenceUrl;
    final date = _deliveredOn;
    final dateText = date == null
        ? 'Sin fecha'
        : '${dayMonth(date)}/${date.year}';
    final late = date != null && date.isAfter(d.dueOn);
    final waiting = d.status == DeliverableStatus.inReview;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Revisar entrega', style: AppText.display(26, height: 1.15)),
        const SizedBox(height: 10),
        WeekSection(
          title: d.title,
          icon: Icons.fact_check_outlined,
          color: AppColors.weekSurface,
          children: [
            HintText(
              [d.memberName, 'Vence ${dayMonth(d.dueOn)}'].nonNulls.join(' · '),
            ),
            const SizedBox(height: 8),
            Text(
              'Prueba de aceptación',
              style: AppText.body(14, FontWeight.w600),
            ),
            Text(
              d.acceptanceTest,
              style: AppText.body(14, FontWeight.w400, height: 1.3),
            ),
            const SizedBox(height: 8),
            IconStatus(deliverableMark(d.status), d.status.label),
            if (d.reviewNote != null) ...[
              const SizedBox(height: 6),
              Text(
                'Tu nota: ${d.reviewNote}',
                style: AppText.body(
                  13,
                  FontWeight.w600,
                  color: AppColors.alert,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        WeekSection(
          title: 'Evidencia',
          icon: Icons.attach_file,
          color: AppColors.receiptSurface,
          children: [
            if (url == null)
              const HintText('Todavía no la envió.')
            else
              AttachmentRow.technical(url: url),
          ],
        ),
        if (waiting) ...[
          const SizedBox(height: 12),
          Labeled(
            'Fecha real de entrega',
            child: PickerField(
              value: dateText,
              icon: Icons.calendar_today_outlined,
              semanticLabel: 'Fecha real de entrega: $dateText. Cambiar',
              onTap: _pickDate,
            ),
          ),
          const SizedBox(height: 4),
          if (date != null)
            IconStatus(
              late ? MarkKind.bad : MarkKind.ok,
              late ? 'Fuera de plazo' : 'A tiempo',
            ),
          const SizedBox(height: 12),
          ActionButton(
            label: 'Validar',
            onPressed: date == null ? null : _validate,
          ),
          Center(
            child: TextLink(
              'No validar…',
              color: AppColors.ink,
              onTap: _reject,
            ),
          ),
        ],
      ],
    );
  }
}
