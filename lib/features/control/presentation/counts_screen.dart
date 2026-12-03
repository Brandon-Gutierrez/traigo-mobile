import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/async_page.dart';
import '../../../core/ui/form_pieces.dart';
import '../../team/presentation/week_widgets.dart';
import '../../warehouse/application/warehouse_providers.dart';
import '../../warehouse/presentation/stock_screen.dart';
import 'panel_widgets.dart';

/// «Más» → Inventario y conteos: Jime ve lo contado contra el sistema. Los
/// ajustes son de almacén.
class ControlCountsScreen extends StatelessWidget {
  const ControlCountsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AsyncPage(
      provider: inventoryCountsProvider,
      header: [
        BackLink('Más', onTap: () => context.go(AppRoutes.more)),
        const PageTitle('Inventario y conteos', size: 28),
        const SizedBox(height: 4),
        const HintText('Almacén hace los ajustes de stock.'),
        const SizedBox(height: 12),
      ],
      builder: (context, ref, counts) => [
        WeekSection(
          title: 'Conteos',
          icon: Icons.inventory_2_outlined,
          color: AppColors.receiptSurface,
          children: [
            if (counts.isEmpty) const HintText('Todavía no hay conteos.'),
            for (final count in counts)
              CountRow(
                count,
                onTap: () => context.go(AppRoutes.moreCount(count.id)),
              ),
          ],
        ),
      ],
    );
  }
}
