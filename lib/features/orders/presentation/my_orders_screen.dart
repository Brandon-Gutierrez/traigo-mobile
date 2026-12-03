import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_routes.dart';
import '../../../app/role_navigation.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/chamfer.dart';
import '../../../core/ui/cut_button.dart';
import '../../../core/ui/error_panel.dart';
import '../../../core/ui/form_pieces.dart';
import '../../../core/ui/refreshable_page.dart';
import '../../../core/ui/skeleton_block.dart';
import '../../auth/application/session_controller.dart';
import '../application/orders_providers.dart';
import '../domain/orders.dart';
import 'commission_line.dart';
import 'order_widgets.dart';

/// Los pedidos que registré, del más nuevo al más antiguo.
class MyOrdersScreen extends ConsumerStatefulWidget {
  const MyOrdersScreen({super.key});

  @override
  ConsumerState<MyOrdersScreen> createState() => _MyOrdersScreenState();
}

class _MyOrdersScreenState extends ConsumerState<MyOrdersScreen> {
  OrderFilter _filter = OrderFilter.all;
  int _pages = 1;

  OrdersPageQuery _query(int page) => (filter: _filter, page: page);

  @override
  Widget build(BuildContext context) {
    final pages = [
      for (var page = 1; page <= _pages; page++)
        ref.watch(ordersPageProvider(_query(page))),
    ];
    final orders = [for (final page in pages) ...?page.value?.items];
    final first = pages.first;
    final last = pages.last;
    final today = ref.watch(todayProvider)();
    final role = ref.watch(sessionControllerProvider).value?.member.role;
    final commissions = ref.watch(myCommissionsProvider);

    return RefreshablePage(
      onRefresh: () {
        ref.invalidate(ordersPageProvider);
        ref.invalidate(myCommissionsProvider);
        return ref.read(ordersPageProvider(_query(1)).future);
      },
      children: [
        BackLink(
          role?.isControlSide == true ? 'Resumen' : 'Inicio',
          onTap: () =>
              context.go(role == null ? AppRoutes.home : startRouteFor(role)),
        ),
        Text('Mis pedidos', style: AppText.display(30, height: 1.1)),
        const SizedBox(height: 10),
        if (commissions.value case final commission?)
          CommissionLine(
            label: 'Comisión del mes',
            amount: commission.amount,
            highlight: true,
          ),
        if (commissions.hasError)
          TextButton(
            onPressed: () => ref.invalidate(myCommissionsProvider),
            child: const Text('Volver a cargar mi comisión'),
          ),
        const SizedBox(height: 4),
        FilterPills<OrderFilter>(
          options: [for (final f in OrderFilter.values) (f, f.label)],
          selected: _filter,
          onSelected: (f) => setState(() {
            _filter = f;
            _pages = 1;
          }),
        ),
        const SizedBox(height: 4),
        if (orders.isEmpty && first.isLoading)
          for (var i = 0; i < 3; i++) ...const [
            SizedBox(height: 8),
            SkeletonBlock(height: 76),
          ]
        else if (orders.isEmpty && first.hasError)
          ErrorPanel(
            message: errorMessage(first.error!),
            onRetry: () => ref.invalidate(ordersPageProvider(_query(1))),
          )
        else if (orders.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              _filter == OrderFilter.all
                  ? 'Todavía no registraste pedidos.'
                  : 'No tienes pedidos en «${_filter.label}».',
              style: AppText.body(15, FontWeight.w400, color: AppColors.muted),
            ),
          )
        else ...[
          for (final order in orders)
            _OrderRow(
              order: order,
              date: shortDate(order.createdAt, today),
              onTap: () => context.go(AppRoutes.order(order.id)),
            ),
          if (last.value?.hasMore ?? false) ...[
            const SizedBox(height: 12),
            CutButton(
              label: 'Ver pedidos anteriores',
              icon: Icons.history,
              height: 48,
              fontSize: 17,
              color: AppColors.ink,
              onPressed: () => setState(() => _pages++),
            ),
          ],
        ],
      ],
    );
  }
}

class _OrderRow extends StatelessWidget {
  const _OrderRow({
    required this.order,
    required this.date,
    required this.onTap,
  });

  final OrderSummary order;
  final String date;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: ClipPath(
        clipper: const ChamferClipper(cut: 8),
        child: Material(
          color: AppColors.alt,
          child: MergeSemantics(
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${order.number}  $date',
                            style: AppText.mono(11.5, color: AppColors.muted),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            order.customerName,
                            style: AppText.body(
                              15.5,
                              FontWeight.w600,
                              height: 1.2,
                            ),
                          ),
                          Text(
                            order.itemsLabel,
                            style: AppText.body(
                              13,
                              FontWeight.w400,
                              color: AppColors.muted,
                            ),
                          ),
                          const SizedBox(height: 3),
                          OrderStatusMark(order.status),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Flexible(flex: 2, child: _OrderAmount(order)),
                    const SizedBox(width: 4),
                    const Icon(Icons.chevron_right, color: AppColors.muted),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OrderAmount extends StatelessWidget {
  const _OrderAmount(this.order);

  final OrderSummary order;

  @override
  Widget build(BuildContext context) {
    final method = order.paymentMethod;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          order.total.format(),
          textAlign: TextAlign.end,
          style: AppText.display(17),
        ),
        const SizedBox(height: 3),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(paymentIcon(method), size: 14, color: AppColors.muted),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                method.label,
                textAlign: TextAlign.end,
                style: AppText.body(
                  12,
                  FontWeight.w400,
                  color: AppColors.muted,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
