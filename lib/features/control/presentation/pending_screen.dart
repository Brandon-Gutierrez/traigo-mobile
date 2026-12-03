import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_routes.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/async_page.dart';
import '../../../core/ui/chamfer.dart';
import '../../../core/ui/form_pieces.dart';
import '../../auth/application/session_controller.dart';
import '../../auth/domain/auth.dart';
import '../../team/presentation/week_widgets.dart' show OpenRow;
import '../application/control_providers.dart';
import '../domain/review.dart';
import 'panel_widgets.dart';

/// La bandeja de Jime: pagos, evidencias, caja y entregas por validar,
/// primero lo más antiguo.
class PendingScreen extends ConsumerWidget {
  const PendingScreen({super.key, this.type});

  final PendingType? type;

  static String _tag(PendingType type) => switch (type) {
    PendingType.payment => 'Pago',
    PendingType.evidence => 'Evidencia',
    PendingType.cashClosing => 'Caja',
    PendingType.deliverable => 'Entrega',
  };

  static String _route(PendingItem item) => switch (item.type) {
    PendingType.payment => AppRoutes.pendingPayment(item.id),
    PendingType.evidence => AppRoutes.pendingEvidence(item.id),
    PendingType.cashClosing => AppRoutes.pendingCash(item.id),
    PendingType.deliverable => AppRoutes.pendingDeliverable(item.id),
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final managing =
        ref.watch(sessionControllerProvider).value?.member.role ==
        MemberRole.management;
    final selected = managing ? PendingType.payment : type;
    return AsyncPage(
      key: ValueKey(selected),
      provider: pendingListProvider(selected),
      header: [
        if (managing)
          BackLink('Resumen', onTap: () => context.go(AppRoutes.summary)),
        PageTitle(managing ? 'Cobros QR por revisar' : 'Pendientes'),
        const SizedBox(height: 4),
        if (!managing)
          FilterPills<PendingType?>(
            options: [
              (null, 'Todo'),
              for (final t in PendingType.values) (t, t.label),
            ],
            selected: type,
            onSelected: (value) => context.go(
              value == null
                  ? AppRoutes.pending
                  : AppRoutes.pendingOfType(value.apiValue),
            ),
          ),
      ],
      builder: (context, ref, items) {
        final now = ref.watch(nowProvider)();
        return [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              switch (items.length) {
                0 => 'No queda nada por revisar.',
                1 => '1 por revisar',
                _ => '${items.length} por revisar',
              },
              style: AppText.body(14, FontWeight.w400, color: AppColors.muted),
            ),
          ),
          for (final item in items) ...[
            const SizedBox(height: 8),
            OpenRow(
              surface: AppColors.alt,
              onTap: () => context.go(_route(item)),
              children: [
                Wrap(
                  spacing: 8,
                  children: [
                    ChamferBox(
                      color:
                          item.type == PendingType.payment ||
                              item.type == PendingType.cashClosing
                          ? AppColors.receiptSurface
                          : AppColors.weekSurface,
                      cut: 5,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 3,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            pendingTypeIcon(item.type),
                            size: 14,
                            color: AppColors.ink,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            _tag(item.type),
                            style: AppText.body(12, FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      timeAgo(item.createdAt, now),
                      style: AppText.mono(11.5, color: AppColors.muted),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  item.title,
                  style: AppText.body(15.5, FontWeight.w600, height: 1.2),
                ),
                Text(
                  item.amount == null
                      ? item.subtitle
                      : '${item.subtitle} · ${item.amount!.formatInline()}',
                  style: AppText.body(
                    13,
                    FontWeight.w400,
                    color: AppColors.muted,
                  ),
                ),
              ],
            ),
          ],
        ];
      },
    );
  }
}
