import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/chamfer.dart';
import '../../../core/ui/cut_button.dart';
import '../../../core/ui/error_panel.dart';
import '../../../core/ui/ficha.dart';
import '../../../core/ui/form_pieces.dart';
import '../../../core/ui/refreshable_page.dart';
import '../../../core/ui/skeleton_block.dart';
import '../../auth/application/session_controller.dart';
import '../../orders/application/sale_draft.dart';
import '../../orders/presentation/commission_line.dart';
import '../application/catalog_providers.dart';
import '../domain/catalog.dart';
import 'product_art.dart';

/// La ficha de un producto: precios, inventario y (quien vende) su comisión.
class ProductScreen extends ConsumerWidget {
  const ProductScreen({super.key, required this.productId});

  final String productId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final product = ref.watch(productProvider(productId));
    final canSell =
        ref.watch(sessionControllerProvider).value?.member.role.canSell ??
        false;

    return RefreshablePage(
      onRefresh: () {
        ref.invalidate(productProvider(productId));
        return ref.read(productProvider(productId).future);
      },
      children: [
        BackLink('Catálogo', onTap: () => context.go(AppRoutes.catalog)),
        const SizedBox(height: 4),
        ...product.when(
          data: (item) => [
            _Heading(item),
            const SizedBox(height: 14),
            _Prices(item),
            const SizedBox(height: 14),
            _Stock(item),
            if (canSell) ...[
              const SizedBox(height: 14),
              ChamferBox(
                color: AppColors.commissionSurface,
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SectionHeader(
                      'Tu comisión',
                      icon: Icons.account_balance_wallet_outlined,
                      iconColor: AppColors.commissionInk,
                      showRule: false,
                    ),
                    CommissionLine(
                      label: 'Por venta cobrada',
                      percent: item.commissionPct,
                    ),
                    Text(
                      'Se suma al cobrar',
                      style: AppText.body(
                        12.5,
                        FontWeight.w400,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _AddToSale(item),
            ],
          ],
          loading: () => const [
            SkeletonBlock(height: 96),
            SizedBox(height: 14),
            SkeletonBlock(height: 120),
          ],
          error: (error, _) => [
            ErrorPanel(
              message: errorMessage(error),
              onRetry: () => ref.invalidate(productProvider(productId)),
            ),
          ],
        ),
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.item);

  final CatalogItem item;

  @override
  Widget build(BuildContext context) {
    final description = item.description;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(item.name, style: AppText.display(26, height: 1.15)),
        const SizedBox(height: 5),
        Text(
          '${item.itemCode} · ${item.category.toUpperCase()}',
          style: AppText.mono(12, color: AppColors.muted),
        ),
        const SizedBox(height: 12),
        ChamferBox(
          color: AppColors.receiptSurface,
          child: Center(
            child: ProductTile(
              category: item.category,
              imageUrl: item.imageUrl,
              size: item.imageUrl == null ? 92 : 160,
              fit: BoxFit.contain,
            ),
          ),
        ),
        if (description != null) ...[
          const SizedBox(height: 10),
          Text(
            description,
            style: AppText.body(14, FontWeight.w400, height: 1.4),
          ),
        ],
      ],
    );
  }
}

class _Prices extends StatelessWidget {
  const _Prices(this.item);

  final CatalogItem item;

  @override
  Widget build(BuildContext context) {
    final wholesale = item.priceWholesale;
    final minimum = item.wholesaleMinQty;
    final unitCard = _PriceCard(
      label: 'Por unidad',
      price: item.priceUnit.format(),
    );
    if (wholesale == null || minimum == null) return unitCard;
    final wholesaleCard = _PriceCard(
      label: 'Por mayor',
      price: '${wholesale.format()} c/u',
      minimum: minimum,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
        if (constraints.maxWidth < 260 * textScale) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [unitCard, wholesaleCard],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Expanded(child: unitCard),
            Expanded(child: wholesaleCard),
          ],
        );
      },
    );
  }
}

class _PriceCard extends StatelessWidget {
  const _PriceCard({required this.label, required this.price, this.minimum});

  final String label;
  final String price;
  final int? minimum;

  @override
  Widget build(BuildContext context) {
    final threshold = minimum;
    final color = threshold == null ? AppColors.ink : AppColors.commissionInk;
    return ChamferBox(
      color: threshold == null ? AppColors.alt : AppColors.commissionSurface,
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            label,
            icon: threshold == null
                ? Icons.sell_outlined
                : Icons.inventory_2_outlined,
            iconColor: color,
            showRule: false,
          ),
          Text(price, style: AppText.display(22, color: color)),
          if (threshold != null) ...[
            const SizedBox(height: 5),
            Text(
              'Desde $threshold ${threshold == 1 ? 'unidad' : 'unidades'}',
              style: AppText.body(14, FontWeight.w700, color: color),
            ),
          ],
        ],
      ),
    );
  }
}

class _Stock extends StatelessWidget {
  const _Stock(this.item);

  final CatalogItem item;

  @override
  Widget build(BuildContext context) {
    return ChamferBox(
      color: AppColors.receiptSurface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader(
            'Stock',
            icon: Icons.inventory_2_outlined,
            showRule: false,
          ),
          DetailRow(
            'Disponibles',
            '${item.available} u.',
            valueStyle: AppText.display(19),
          ),
          DetailRow('Reservadas', '${item.reserved} u.'),
          DetailRow('En bodega', '${item.stock} u.'),
        ],
      ),
    );
  }
}

class _AddToSale extends ConsumerWidget {
  const _AddToSale(this.item);

  final CatalogItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inSale = ref.watch(
      saleDraftProvider.select((d) => d.quantityOf(item.id)),
    );

    if (inSale > 0) {
      return CutButton(
        label: 'En tu venta ($inSale u.) · ver',
        icon: Icons.shopping_bag_outlined,
        fontSize: 17,
        color: AppColors.ink,
        onPressed: () => context.go(AppRoutes.sell),
      );
    }
    return CutButton(
      label: item.soldOut ? 'Agotado' : 'Agregar a la venta',
      icon: item.soldOut ? Icons.inventory_2_outlined : Icons.add_shopping_cart,
      fontSize: 17,
      onPressed: item.soldOut
          ? null
          : () {
              ref.read(saleDraftProvider.notifier).add(item);
              context.go(AppRoutes.sell);
            },
    );
  }
}
