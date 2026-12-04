import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../app/app_routes.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/async_page.dart';
import '../../../core/ui/chamfer.dart';
import '../../../core/ui/cut_button.dart';
import '../../../core/ui/error_panel.dart';
import '../../../core/ui/ficha.dart';
import '../../../core/ui/form_pieces.dart';
import '../../../core/ui/photo_field.dart';
import '../../../core/ui/refreshable_page.dart';
import '../../../core/ui/skeleton_block.dart';
import '../../auth/presentation/auth_frame.dart' show FormError;
import '../application/team_providers.dart';
import '../domain/my_week.dart';
import 'submit_errors.dart';
import 'week_widgets.dart';

/// Una entrega técnica de Sistemas: su prueba de aceptación, lo enviado y,
/// mientras Jime no la valide, el formulario para enviarla.
class DeliverableScreen extends ConsumerWidget {
  const DeliverableScreen({
    super.key,
    required this.tab,
    required this.deliverableId,
    this.weekNumber,
  });

  final String tab;
  final String deliverableId;
  final int? weekNumber;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final week = ref.watch(myWeekProvider(weekNumber));
    final back = tab == AppRoutes.evidence ? 'Evidencia' : 'Mi semana';

    return RefreshablePage(
      onRefresh: () {
        ref.invalidate(myWeekProvider(weekNumber));
        return ref.read(myWeekProvider(weekNumber).future);
      },
      children: [
        BackLink(back, onTap: () => context.go(tab)),
        ...week.when(
          skipLoadingOnRefresh: true,
          data: (data) {
            final deliverable = data.deliverables
                .where((d) => d.id == deliverableId)
                .firstOrNull;
            if (deliverable == null) {
              return [
                Text(
                  'No encontramos esa entrega en esta semana.',
                  style: AppText.body(
                    15,
                    FontWeight.w400,
                    color: AppColors.muted,
                  ),
                ),
              ];
            }
            return [_DeliverableBody(data, deliverable, tab: tab)];
          },
          loading: () => const [
            SkeletonBlock(height: 120),
            SizedBox(height: 14),
            SkeletonBlock(height: 160),
          ],
          error: (error, _) => [
            ErrorPanel(
              message: errorMessage(error),
              onRetry: () => ref.invalidate(myWeekProvider(weekNumber)),
            ),
          ],
        ),
      ],
    );
  }
}

class _DeliverableBody extends StatelessWidget {
  const _DeliverableBody(this.week, this.deliverable, {required this.tab});

  final MyWeek week;
  final Deliverable deliverable;
  final String tab;

  @override
  Widget build(BuildContext context) {
    final deliveredOn = deliverable.deliveredOn;
    final evidenceUrl = deliverable.evidenceUrl;
    final canSubmit = week.acceptsEvidence && !deliverable.isValidated;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PageTitle('Entrega técnica', size: 28),
        const SizedBox(height: 12),
        ChamferBox(
          color: AppColors.receiptSurface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                deliverable.title,
                style: AppText.body(16, FontWeight.w600, height: 1.2),
              ),
              const SizedBox(height: 6),
              const SectionHeader(
                'Qué se revisa',
                icon: Icons.fact_check_outlined,
                showRule: false,
              ),
              Text(
                deliverable.acceptanceTest,
                style: AppText.body(14, FontWeight.w400, height: 1.3),
              ),
              const SizedBox(height: 6),
              DetailRow('Vence', dayMonth(deliverable.dueOn)),
              const SizedBox(height: 4),
              IconStatus(
                deliverableMark(deliverable.status),
                switch (deliverable.status) {
                  DeliverableStatus.pending => 'Por enviar',
                  DeliverableStatus.notValidated => 'Por corregir',
                  _ => deliverable.status.label,
                },
              ),
            ],
          ),
        ),
        if (deliverable.reviewNote != null) ...[
          const SizedBox(height: 8),
          SideNote('Nota de revisión: ${deliverable.reviewNote}', alert: true),
        ],
        if (evidenceUrl != null) ...[
          const SizedBox(height: 14),
          WeekSection(
            title: 'Lo que enviaste',
            icon: Icons.attach_file,
            children: [
              AttachmentRow.technical(
                url: evidenceUrl,
                children: [
                  if (deliveredOn != null)
                    Text(
                      'Entregada el ${dayMonth(deliveredOn)}',
                      style: AppText.body(
                        12.5,
                        FontWeight.w400,
                        color: AppColors.muted,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ],
        const SizedBox(height: 14),
        if (canSubmit)
          _DeliverableForm(
            key: ValueKey(deliverable.id),
            deliverable: deliverable,
            onSent: () => context.go(tab),
          )
        else if (!deliverable.isValidated)
          const SideNote('Semana cerrada'),
      ],
    );
  }
}

enum _Attach { photo, link }

class _DeliverableForm extends ConsumerStatefulWidget {
  const _DeliverableForm({
    super.key,
    required this.deliverable,
    required this.onSent,
  });

  final Deliverable deliverable;
  final VoidCallback onSent;

  @override
  ConsumerState<_DeliverableForm> createState() => _DeliverableFormState();
}

class _DeliverableFormState extends ConsumerState<_DeliverableForm> {
  String _requestKey = const Uuid().v4();
  late DateTime _deliveredOn = widget.deliverable.deliveredOn ?? _today;
  _Attach _attach = _Attach.photo;
  UploadFile? _photo;
  final _link = TextEditingController();
  bool _busy = false;
  String? _error;

  DateTime get _today {
    final now = ref.read(todayProvider)();
    return DateTime(now.year, now.month, now.day);
  }

  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  void _edit([VoidCallback? change]) => setState(() {
    change?.call();
    _requestKey = const Uuid().v4();
    _error = null;
  });

  String? get _blockedReason => switch (_attach) {
    _Attach.photo => _photo == null ? 'Elige una foto' : null,
    _Attach.link =>
      _link.text.trim().isEmpty
          ? 'Escribe el enlace'
          : (normalizeLink(_link.text) == null ? 'Revisa el enlace' : null),
  };

  Future<void> _pickDate() async {
    final today = _today;
    // Sin esto, al cerrar el selector vuelve a abrirse el teclado.
    FocusManager.instance.primaryFocus?.unfocus();
    final picked = await showDatePicker(
      context: context,
      initialDate: _deliveredOn.isAfter(today) ? today : _deliveredOn,
      firstDate: widget.deliverable.dueOn.subtract(const Duration(days: 90)),
      lastDate: today,
      helpText: 'Fecha real de entrega',
    );
    if (picked != null && mounted) _edit(() => _deliveredOn = picked);
  }

  Future<void> _send() async {
    if (_busy || _blockedReason != null) return;
    FocusScope.of(context).unfocus();
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(teamRepositoryProvider)
          .submitDeliverable(
            widget.deliverable.id,
            deliveredOn: _deliveredOn,
            clientUuid: _requestKey,
            file: _attach == _Attach.photo ? _photo : null,
            url: _attach == _Attach.link ? normalizeLink(_link.text) : null,
          );
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text('Entrega enviada para revisión.')),
      );
      refreshTeamData(ref);
      widget.onSent();
    } on ApiException catch (e) {
      HapticFeedback.heavyImpact();
      if (!mounted) return;
      setState(() => _error = submitErrorMessage(e));
      if (e is ConflictException) refreshTeamData(ref);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final blocked = _blockedReason;
    final error = _error;
    final due = widget.deliverable.dueOn;
    final isLate = _deliveredOn.isAfter(due);
    final date = '${dayMonth(_deliveredOn)}/${_deliveredOn.year}';

    return WeekSection(
      title: 'Tu entrega',
      icon: Icons.attach_file,
      children: [
        if (widget.deliverable.status == DeliverableStatus.inReview) ...[
          Text(
            'Si la envías de nuevo, reemplaza la anterior.',
            style: AppText.body(13, FontWeight.w400, color: AppColors.muted),
          ),
          const SizedBox(height: 10),
        ],
        Labeled(
          'Fecha real de entrega',
          child: PickerField(
            value: date,
            icon: Icons.calendar_today_outlined,
            semanticLabel: 'Fecha real de entrega: $date. Cambiar',
            onTap: _busy ? null : _pickDate,
          ),
        ),
        if (isLate) ...[
          const SizedBox(height: 6),
          IconStatus(
            MarkKind.bad,
            'Fuera de plazo · Vencía el ${dayMonth(due)}',
          ),
        ],
        const SizedBox(height: 12),
        ChoiceBlocks<_Attach>(
          options: const [(_Attach.photo, 'Foto'), (_Attach.link, 'Enlace')],
          selected: _attach,
          iconFor: (value) => evidenceIcon(
            value == _Attach.photo ? EvidenceKind.photo : EvidenceKind.link,
          ),
          wrapLabels: true,
          onSelected: _busy
              ? null
              : (value) {
                  if (value != _attach) _edit(() => _attach = value);
                },
        ),
        const SizedBox(height: 12),
        switch (_attach) {
          _Attach.photo => PhotoField(
            file: _photo,
            enabled: !_busy,
            onChanged: (photo) => _edit(() => _photo = photo),
          ),
          _Attach.link => LabeledField(
            label: 'Enlace',
            controller: _link,
            hint: 'https://…',
            enabled: !_busy,
            keyboardType: TextInputType.url,
            inputFormatters: [LengthLimitingTextInputFormatter(500)],
            onChanged: (_) => _edit(),
          ),
        },
        if (error != null) ...[const SizedBox(height: 12), FormError(error)],
        const SizedBox(height: 14),
        CutButton(
          label: _busy ? 'Enviando…' : (blocked ?? 'Enviar'),
          icon: Icons.send_outlined,
          fontSize: 17,
          onPressed: blocked == null ? _send : null,
          busy: _busy,
        ),
      ],
    );
  }
}
