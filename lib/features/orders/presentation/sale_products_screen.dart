import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/chamfer.dart';
import '../../../core/ui/cut_button.dart';
import '../../../core/ui/ficha.dart';
import '../../catalog/domain/pricing.dart';
import '../../catalog/presentation/product_art.dart';
import '../application/sale_draft.dart';
import 'commission_line.dart';
import 'order_widgets.dart';

/// Registrar venta, paso 1: productos y cantidades. El precio por mayor se
/// aplica solo al llegar al mínimo de cada producto.
class SaleProductsScreen extends ConsumerWidget {
  const SaleProductsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(saleDraftProvider);
    final cart = draft.cart;

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
        children: [
          Text('Nueva venta', style: AppText.display(30, height: 1.1)),
          const SizedBox(height: 4),
          Text(
            'Paso 1 de 2',
            style: AppText.body(13, FontWeight.w500, color: AppColors.muted),
          ),
          const SizedBox(height: 12),
          if (cart.lines.isEmpty) ...[
            const ChamferBox(
              color: AppColors.alt,
              child: SectionHeader(
                'Agrega productos',
                icon: Icons.shopping_bag_outlined,
                showRule: false,
              ),
            ),
            const SizedBox(height: 14),
            CutButton(
              label: 'Elegir productos',
              icon: Icons.add_shopping_cart,
              fontSize: 17,
              onPressed: () => context.go(AppRoutes.sellAdd),
            ),
          ] else ...[
            const SectionHeader(
              'Productos',
              icon: Icons.shopping_bag_outlined,
              showRule: false,
            ),
            for (final line in cart.lines) ...[
              const SizedBox(height: 8),
              _SaleLine(line),
            ],
            const SizedBox(height: 8),
            _AddAnother(onTap: () => context.go(AppRoutes.sellAdd)),
            const SizedBox(height: 10),
            _Totals(cart),
            const SizedBox(height: 8),
            CommissionLine(
              label: 'Comisión estimada',
              amount: cart.estimatedCommission,
              highlight: true,
            ),
            const SizedBox(height: 10),
            CutButton(
              label: 'Continuar',
              icon: Icons.arrow_forward,
              fontSize: 17,
              onPressed: () => context.go(AppRoutes.sellCustomer),
            ),
          ],
        ],
      ),
    );
  }
}

class _SaleLine extends ConsumerWidget {
  const _SaleLine(this.line);

  final CartLine line;

  String? get _hint {
    final item = line.item;
    if (line.quantity >= item.available) {
      return 'Máximo disponible';
    }
    final missing = line.missingForMinimum;
    if (missing == null) return null;
    return '${missing == 1 ? 'Falta 1 u.' : 'Faltan $missing u.'} para precio por mayor';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = line.item;
    final controller = ref.read(saleDraftProvider.notifier);
    final wholesale = line.reachesMinimum;
    final hint = _hint;

    return ChamferBox(
      key: ValueKey('sale-line-${item.itemCode}'),
      color: AppColors.alt,
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
      child: Column(
        children: [
          Row(
            children: [
              ProductTile(
                category: item.category,
                imageUrl: item.imageUrl,
                size: 44,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.itemCode,
                      style: AppText.mono(11, color: AppColors.muted),
                    ),
                    Text(
                      item.name,
                      style: AppText.body(15.5, FontWeight.w600, height: 1.15),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  line.total.format(),
                  textAlign: TextAlign.end,
                  style: AppText.display(18),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              IconButton(
                icon: Icon(
                  line.quantity == 1 ? Icons.delete_outline : Icons.remove,
                ),
                tooltip: line.quantity == 1
                    ? 'Quitar ${item.name}'
                    : 'Una unidad menos de ${item.name}',
                onPressed: () =>
                    controller.setQuantity(item.id, line.quantity - 1),
              ),
              Semantics(
                button: true,
                label: 'Cantidad ${line.quantity}. Toca para escribirla',
                excludeSemantics: true,
                child: InkWell(
                  onTap: () async {
                    final quantity = await showDialog<int>(
                      context: context,
                      builder: (_) => _QuantityDialog(line),
                    );
                    if (quantity != null && context.mounted) {
                      controller.setQuantity(item.id, quantity);
                    }
                  },
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: 46,
                      minHeight: 48,
                    ),
                    child: Center(
                      widthFactor: 1,
                      child: Text(
                        '${line.quantity}',
                        style: AppText.display(26, height: 1),
                      ),
                    ),
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.add),
                tooltip: 'Una unidad más de ${item.name}',
                onPressed: line.quantity < item.available
                    ? () => controller.setQuantity(item.id, line.quantity + 1)
                    : null,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${line.unitPrice.formatInline()} c/u${wholesale ? ' · Por mayor' : ''}',
                      textAlign: TextAlign.end,
                      style: AppText.body(
                        13.5,
                        FontWeight.w700,
                        color: wholesale ? AppColors.violet : AppColors.ink,
                      ),
                    ),
                    if (hint != null)
                      Text(
                        hint,
                        textAlign: TextAlign.end,
                        style: AppText.body(
                          12,
                          FontWeight.w400,
                          color: AppColors.muted,
                          height: 1.25,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Escribir la cantidad: para pedidos grandes, mejor que tocar «+» 24 veces.
class _QuantityDialog extends StatefulWidget {
  const _QuantityDialog(this.line);

  final CartLine line;

  @override
  State<_QuantityDialog> createState() => _QuantityDialogState();
}

class _QuantityDialogState extends State<_QuantityDialog> {
  late final _controller =
      TextEditingController(text: '${widget.line.quantity}')
        ..selection = TextSelection(
          baseOffset: 0,
          extentOffset: '${widget.line.quantity}'.length,
        );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _accept() {
    final value = int.tryParse(_controller.text);
    Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.line.item;
    return AlertDialog(
      title: const Text('Cantidad'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        onSubmitted: (_) => _accept(),
        style: AppText.mono(22, weight: FontWeight.w700),
        decoration: InputDecoration(
          helperText:
              'Disponibles: ${item.available}'
              '${item.wholesaleMinQty == null ? '' : ' · por mayor desde ${item.wholesaleMinQty}'}',
          helperMaxLines: 2,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        TextButton(onPressed: _accept, child: const Text('Guardar')),
      ],
    );
  }
}

class _AddAnother extends StatelessWidget {
  const _AddAnother({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return CutButton(
      label: 'Agregar producto',
      icon: Icons.add,
      height: 46,
      fontSize: 15,
      color: AppColors.weekSurface,
      foreground: AppColors.ink,
      onPressed: onTap,
    );
  }
}

class _Totals extends StatelessWidget {
  const _Totals(this.cart);

  final PricedCart cart;

  @override
  Widget build(BuildContext context) {
    final mixed = !cart.wholesaleTotal.isZero && !cart.unitTotal.isZero;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (mixed) ...[
          DetailRow('Por mayor', cart.wholesaleTotal.format()),
          DetailRow('Por unidad', cart.unitTotal.format()),
          const SizedBox(height: 5),
        ],
        SaleTotal(cart.total, label: 'Total de productos'),
      ],
    );
  }
}
