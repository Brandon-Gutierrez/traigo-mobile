import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_routes.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/async_page.dart';
import '../../../core/ui/refreshable_page.dart';
import '../../auth/application/session_controller.dart';
import '../../auth/presentation/account_header.dart';
import '../../orders/presentation/order_widgets.dart';
import '../../team/domain/my_week.dart';
import '../../team/presentation/week_widgets.dart' show WeekSection;
import '../application/control_providers.dart';
import '../domain/admin.dart';
import 'panel_widgets.dart';

/// «Más»: lo que no tiene pestaña. Cada rol ve lo que puede hacer.
class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final member = ref.watch(sessionControllerProvider).value?.member;
    if (member == null) return const SizedBox.shrink();

    return RefreshablePage(
      onRefresh: () async {
        ref.invalidate(systemStatusProvider);
        ref.invalidate(controlDeliverablesProvider);
        await ref.read(systemStatusProvider.future);
      },
      children: [
        const PageTitle('Más', subtitle: 'Administración'),
        const SizedBox(height: 10),
        WeekSection(
          title: 'Mi actividad',
          icon: Icons.person_outline,
          color: AppColors.weekSurface,
          children: [
            MenuRow(
              icon: Icons.person_outline,
              title: 'Mi cuenta',
              subtitle: 'Cambia tu PIN',
              onTap: () => context.push(AppRoutes.account),
            ),
            MenuRow(
              icon: Icons.location_on_outlined,
              title: 'Asistencia',
              subtitle: 'Entradas y salidas',
              onTap: () => context.push(AppRoutes.attendance),
            ),
            MenuRow(
              icon: Icons.receipt_long_outlined,
              title: 'Mis pedidos y comisiones',
              subtitle: 'Tu historial',
              onTap: () => context.go(AppRoutes.orders),
            ),
          ],
        ),
        const SizedBox(height: 14),
        WeekSection(
          title: 'Operación',
          icon: Icons.inventory_2_outlined,
          color: AppColors.receiptSurface,
          children: [
            MenuRow(
              icon: Icons.checklist,
              title: 'Cumplimiento',
              onTap: () => context.go(AppRoutes.compliance),
            ),
            MenuRow(
              icon: Icons.edit_calendar_outlined,
              title: 'Programar KPI',
              subtitle: 'Metas, pesos y fechas futuras',
              onTap: () => context.go(AppRoutes.kpiPlans),
            ),
            MenuRow(
              icon: Icons.sell_outlined,
              title: 'Precios autorizados',
              onTap: () => context.go(AppRoutes.morePrices),
            ),
            MenuRow(
              icon: Icons.redeem_outlined,
              title: 'Bonos',
              onTap: () => context.go(AppRoutes.bonuses),
            ),
            MenuRow(
              icon: Icons.monetization_on_outlined,
              title: 'Comisiones',
              onTap: () => context.go(AppRoutes.moreCommissions),
            ),
            MenuRow(
              icon: Icons.receipt_long_outlined,
              title: 'Pedidos',
              onTap: () => context.go(AppRoutes.moreOrders),
            ),
            _DeliverablesRow(
              onTap: () => context.go(AppRoutes.moreDeliverables),
            ),
            MenuRow(
              icon: Icons.inventory_2_outlined,
              title: 'Inventario y conteos',
              onTap: () => context.go(AppRoutes.moreCounts),
            ),
          ],
        ),
        const SizedBox(height: 14),
        WeekSection(
          title: 'Tienda en línea',
          icon: Icons.storefront_outlined,
          color: AppColors.commissionSurface,
          children: [
            MenuRow(
              icon: Icons.qr_code,
              title: 'QR de cobros',
              onTap: () => context.go(AppRoutes.storePaymentQr),
            ),
          ],
        ),
        const SizedBox(height: 14),
        WeekSection(
          title: 'Control interno',
          icon: Icons.shield_outlined,
          children: [
            MenuRow(
              icon: Icons.shield_outlined,
              title: 'Auditoría y reportes',
              subtitle: 'Historial y reportes Excel',
              onTap: () => context.go(AppRoutes.moreAudit),
            ),
            MenuRow(
              icon: Icons.key_outlined,
              title: 'Accesos del equipo',
              onTap: () => context.go(AppRoutes.moreAccess),
            ),
            const _BackupRow(),
            MenuRow(
              icon: Icons.logout,
              title: 'Cerrar sesión',
              onTap: () => confirmLogout(context, ref),
            ),
          ],
        ),
      ],
    );
  }
}

class _DeliverablesRow extends ConsumerWidget {
  const _DeliverablesRow({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final deliverables = ref.watch(controlDeliverablesProvider).value;
    final waiting =
        deliverables
            ?.where((d) => d.status == DeliverableStatus.inReview)
            .length ??
        0;
    return MenuRow(
      icon: Icons.widgets_outlined,
      title: 'Entregas de Sistemas',
      subtitle: waiting == 0 ? null : '$waiting por validar',
      onTap: onTap,
    );
  }
}

class _BackupRow extends ConsumerWidget {
  const _BackupRow();

  static String _describe(SystemStatus status, DateTime today) {
    final backup = status.lastBackupAt;
    final tested = status.restoreTestedAt;
    final parts = [
      backup == null
          ? 'Sin copia todavía'
          : 'Última copia ${longDate(backup, today).toLowerCase()}',
      tested == null
          ? 'restauración sin probar'
          : 'restauración probada ${dayLabel(tested, today).toLowerCase()}',
    ];
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(systemStatusProvider);
    final today = ref.watch(todayProvider)();
    return MenuRow(
      icon: Icons.cloud_outlined,
      title: 'Respaldo',
      subtitle: status.when(
        data: (data) => _describe(data, today),
        loading: () => 'Consultando…',
        error: (_, _) => 'No se pudo consultar',
      ),
    );
  }
}
