import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_routes.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/async_page.dart';
import '../../../core/ui/dialogs.dart';
import '../../../core/ui/ficha.dart';
import '../../../core/ui/form_pieces.dart';
import '../../orders/presentation/order_widgets.dart';
import '../../team/presentation/week_widgets.dart' show SideNote;
import '../../warehouse/domain/warehouse.dart';
import '../../warehouse/presentation/cash_table.dart';
import '../application/control_providers.dart';
import 'panel_widgets.dart';

/// Validar el cierre de caja que envió almacén, o pedir que lo corrija.
class CashReviewScreen extends StatelessWidget {
  const CashReviewScreen({super.key, required this.closingId});

  final String closingId;

  @override
  Widget build(BuildContext context) {
    return AsyncPage(
      provider: cashReviewProvider(closingId),
      header: [
        BackLink('Pendientes', onTap: () => context.go(AppRoutes.pending)),
      ],
      builder: (context, ref, day) {
        final today = ref.watch(todayProvider)();
        final sentAt = day.sentAt;
        final pending = day.pending.length;

        Future<bool> askValidate() => confirmAction(
          context,
          title: '¿Validar el cierre?',
          body:
              'El efectivo de ese día queda confirmado: cuenta para el bono y las '
              'comisiones. No se puede deshacer.',
          action: 'Validar',
        );

        Future<void> validate() async {
          if (!context.mounted) return;
          final done = await runPanelAction(
            context,
            () => ref
                .read(reviewRepositoryProvider)
                .validateCashClosing(closingId),
            success: 'Cierre validado.',
          );
          if (done && context.mounted) context.go(AppRoutes.pending);
        }

        Future<void> observe() async {
          final reason = await askReason(
            context,
            title: '¿Pedir una corrección?',
            body: 'Almacén ve tu nota y vuelve a enviar el cierre de ese día.',
            label: 'Qué corregir',
            action: 'Pedir corrección',
          );
          if (reason == null || !context.mounted) return;
          final done = await runPanelAction(
            context,
            () => ref
                .read(reviewRepositoryProvider)
                .observeCashClosing(closingId, note: reason),
            success: 'Pediste la corrección.',
          );
          if (done && context.mounted) context.go(AppRoutes.pending);
        }

        return [
          const PageTitle('Conciliar cierre', size: 28),
          const SizedBox(height: 12),
          CashSummary(
            day,
            title: 'Cierre del ${weekdayDate(day.businessDate)}',
          ),
          if (sentAt != null) ...[
            const SizedBox(height: 8),
            MergeSemantics(
              child: Row(
                children: [
                  const Icon(
                    Icons.person_outline,
                    size: 17,
                    color: AppColors.muted,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: HintText(
                      'Lo envió ${day.closedByName ?? 'Almacén'} · ${longDate(sentAt, today)}',
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          const SectionHeader(
            'Por método de pago',
            icon: Icons.payments_outlined,
          ),
          SentCashLines(day),
          if (pending > 0) ...[
            const SizedBox(height: 8),
            CashDetails(
              title: pending == 1
                  ? '1 pendiente de cobro'
                  : '$pending pendientes de cobro',
              icon: Icons.schedule,
              children: [
                for (final order in day.pending) PendingCollectionRow(order),
              ],
            ),
          ],
          const SizedBox(height: 10),
          const HintText(
            'Validar confirma el efectivo recibido. Registra el KPI en Cumplimiento.',
          ),
          const SizedBox(height: 10),
          if (day.status == CashStatus.sent) ...[
            ActionButton(
              label: 'Validar cierre',
              icon: Icons.check,
              fontSize: 17,
              confirm: askValidate,
              onPressed: validate,
            ),
            Center(
              child: TextLink(
                'Pedir corrección',
                color: AppColors.ink,
                icon: Icons.edit_outlined,
                onTap: observe,
              ),
            ),
          ] else
            SideNote(
              day.status == CashStatus.observed
                  ? (day.reviewNote ?? 'Pediste corregir el cierre.')
                  : 'Este cierre está ${day.status.label.toLowerCase()}.',
            ),
        ];
      },
    );
  }
}
