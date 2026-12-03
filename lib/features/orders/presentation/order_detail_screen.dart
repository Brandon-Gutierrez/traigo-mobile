import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_routes.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/chamfer.dart';
import '../../../core/ui/cut_button.dart';
import '../../../core/ui/error_panel.dart';
import '../../../core/ui/ficha.dart';
import '../../../core/ui/form_pieces.dart';
import '../../../core/ui/photo_field.dart';
import '../../../core/ui/refreshable_page.dart';
import '../../../core/ui/skeleton_block.dart';
import '../../catalog/presentation/product_art.dart';
import '../../team/presentation/week_widgets.dart'
    show attachmentImage, attachmentName;
import '../application/orders_providers.dart';
import '../domain/orders.dart';
import 'commission_line.dart';
import 'order_widgets.dart';
import 'proof_sheet.dart';
import 'qr_payment_card.dart';

/// El detalle de un pedido: avance, productos, pago y comprobante, entrega y
/// comisión.
class OrderDetailScreen extends ConsumerWidget {
  const OrderDetailScreen({super.key, required this.orderId});

  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final order = ref.watch(orderDetailProvider(orderId));

    return RefreshablePage(
      onRefresh: () {
        ref.invalidate(orderDetailProvider(orderId));
        return ref.read(orderDetailProvider(orderId).future);
      },
      children: [
        BackLink('Mis pedidos', onTap: () => context.go(AppRoutes.orders)),
        ...order.when(
          data: (data) => [_OrderBody(data)],
          loading: () => const [
            SkeletonBlock(height: 90),
            SizedBox(height: 14),
            SkeletonBlock(height: 140),
          ],
          error: (error, _) => [
            ErrorPanel(
              message: errorMessage(error),
              onRetry: () => ref.invalidate(orderDetailProvider(orderId)),
            ),
          ],
        ),
      ],
    );
  }
}

class _OrderBody extends ConsumerWidget {
  const _OrderBody(this.order);

  final OrderDetail order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = order.summary;
    final today = ref.watch(todayProvider)();
    final commission = order.commission;
    final address = order.shippingAddress;
    final closed = const {
      OrderStatus.cancelled,
      OrderStatus.expired,
      OrderStatus.returned,
    }.contains(summary.status);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ChamferBox(
          color: AppColors.receiptSurface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${summary.number} · ${longDate(summary.createdAt, today)}',
                style: AppText.mono(12, color: AppColors.muted),
              ),
              const SizedBox(height: 4),
              Text(
                summary.customerName,
                style: AppText.display(26, height: 1.15),
              ),
              const SizedBox(height: 8),
              OrderStatusMark(summary.status),
              const SizedBox(height: 4),
              Text(summary.total.format(), style: AppText.display(24)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ChamferBox(
          color: AppColors.alt,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SectionHeader(
                'Productos',
                icon: Icons.shopping_bag_outlined,
                showRule: false,
              ),
              for (final line in order.lines) _ProductLine(line),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _Payment(order, today),
        const SizedBox(height: 14),
        ChamferBox(
          color: AppColors.weekSurface,
          padding: const EdgeInsets.fromLTRB(13, 8, 12, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SectionHeader(
                'Entrega',
                icon: Icons.local_shipping_outlined,
                showRule: false,
              ),
              DetailRow('Modalidad', order.deliveryType.label),
              if (order.promisedAt != null)
                DetailRow('Cuándo', longDate(order.promisedAt!, today)),
              if (address != null) DetailRow('Destino', address),
              if (!order.shippingCost.isZero)
                DetailRow('Costo', order.shippingCost.format()),
              DetailRow('Llegó por', order.origin.label),
              if (order.customerPhone != null)
                DetailRow('WhatsApp', order.customerPhone!),
            ],
          ),
        ),
        if (commission != null) ...[
          const SizedBox(height: 14),
          ChamferBox(
            color: AppColors.commissionSurface,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            child: Column(
              children: [
                const SectionHeader(
                  'Tu comisión',
                  icon: Icons.account_balance_wallet_outlined,
                  iconColor: AppColors.commissionInk,
                  showRule: false,
                ),
                CommissionLine(
                  label: switch (commission.status) {
                    CommissionStatus.pending when _cashToConfirm(order) =>
                      'Al confirmar el efectivo',
                    CommissionStatus.pending => 'Al cobrar',
                    CommissionStatus.earned => 'Ganada',
                    CommissionStatus.cancelled => 'Anulada',
                  },
                  amount: commission.amount,
                ),
              ],
            ),
          ),
        ],
        if (!closed && order.timeline.isNotEmpty) ...[
          const SizedBox(height: 12),
          _Progress(order.timeline, cashToConfirm: _cashToConfirm(order)),
        ],
        if (order.canCancel) ...[
          const SizedBox(height: 12),
          Center(
            child: TextLink(
              'Cancelar pedido',
              color: AppColors.ink,
              onTap: () => _confirmCancel(context, ref),
            ),
          ),
        ],
      ],
    );
  }

  /// Efectivo recibido que Jime todavía no confirmó con la caja.
  static bool _cashToConfirm(OrderDetail order) =>
      order.summary.paymentMethod == PaymentMethod.cash &&
      order.payment?.status == PaymentStatus.submitted;

  Future<void> _confirmCancel(BuildContext context, WidgetRef ref) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const _CancelDialog(),
    );
    if (reason == null || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(ordersRepositoryProvider)
          .cancel(order.summary.id, reason: reason.isEmpty ? null : reason);
      messenger.showSnackBar(
        SnackBar(content: Text('Pedido ${order.summary.number} cancelado.')),
      );
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
    if (context.mounted) refreshSalesData(ref);
  }
}

/// Devuelve el motivo (puede ir vacío) o `null` si se arrepiente.
class _CancelDialog extends StatefulWidget {
  const _CancelDialog();

  @override
  State<_CancelDialog> createState() => _CancelDialogState();
}

class _CancelDialogState extends State<_CancelDialog> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('¿Cancelar este pedido?'),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Los productos vuelven al stock disponible.'),
          const SizedBox(height: 12),
          LabeledField(label: 'Motivo (opcional)', controller: _reason),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Volver'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, _reason.text.trim()),
          style: TextButton.styleFrom(foregroundColor: AppColors.alert),
          child: const Text('Cancelar pedido'),
        ),
      ],
    );
  }
}

/// Registrado → pago confirmado → listo → entregado.
class _Progress extends StatelessWidget {
  const _Progress(this.timeline, {required this.cashToConfirm});

  final List<TimelineStep> timeline;
  final bool cashToConfirm;

  String _label(OrderStatus status) => switch (status) {
    OrderStatus.pendingPayment => 'Registrado',
    OrderStatus.paid =>
      cashToConfirm ? 'Pagado en efectivo' : 'Pago confirmado',
    OrderStatus.ready => 'Listo',
    _ => status.label,
  };

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      shape: const Border(),
      collapsedShape: const Border(),
      backgroundColor: AppColors.alt,
      collapsedBackgroundColor: AppColors.alt,
      minTileHeight: 46,
      leading: const Icon(Icons.history),
      tilePadding: const EdgeInsets.symmetric(horizontal: 13),
      childrenPadding: const EdgeInsets.fromLTRB(13, 0, 13, 10),
      title: const Text('Avance del pedido'),
      children: [
        for (final step in timeline)
          DetailRow(
            _label(step.status),
            step.at == null ? 'Pendiente' : clockTime(step.at!),
          ),
      ],
    );
  }
}

class _ProductLine extends StatelessWidget {
  const _ProductLine(this.line);

  final OrderLine line;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          ProductTile(
            category: line.category,
            imageUrl: line.imageUrl,
            size: 44,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  line.itemCode,
                  style: AppText.mono(11, color: AppColors.muted),
                ),
                Text(
                  line.name,
                  style: AppText.body(15, FontWeight.w600, height: 1.2),
                ),
                Text(
                  '${line.quantity} × ${line.unitPrice.formatInline()} · ${line.priceType.label}',
                  style: AppText.body(
                    13,
                    FontWeight.w400,
                    color: AppColors.muted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              line.total.format(),
              textAlign: TextAlign.end,
              style: AppText.display(17),
            ),
          ),
        ],
      ),
    );
  }
}

class _Payment extends ConsumerWidget {
  const _Payment(this.order, this.today);

  final OrderDetail order;
  final DateTime today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final method = order.summary.paymentMethod;
    final payment = order.payment;
    final proofUrl = payment?.proofUrl;
    final reviewer =
        method == PaymentMethod.qr && order.origin != OrderOrigin.web
        ? 'Miguel'
        : 'Jimena';
    final muted = AppText.body(
      13,
      FontWeight.w400,
      color: AppColors.muted,
      height: 1.3,
    );

    final String? note;
    if (payment?.status == PaymentStatus.confirmed) {
      note = '$reviewer confirmó el pago.';
    } else if (method == PaymentMethod.cash &&
        payment?.status == PaymentStatus.submitted) {
      note = 'Jimena confirma el efectivo al cerrar caja.';
    } else {
      note = null;
    }

    return ChamferBox(
      color: AppColors.receiptSurface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            'Pago ${method == PaymentMethod.cash ? 'en efectivo' : 'por ${method.label}'}',
            icon: paymentIcon(method),
            showRule: false,
          ),
          if (order.paymentQrUrl case final qr?) ...[
            const SizedBox(height: 8),
            QrPaymentCard(
              url: qr,
              amount: order.summary.total,
              phone: order.customerPhone,
              orderNumber: order.summary.number,
            ),
          ],
          if (payment?.reference != null)
            DetailRow('Referencia', payment!.reference!),
          if (payment?.status == PaymentStatus.rejected) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: const BoxDecoration(
                color: AppColors.alt,
                border: Border(
                  left: BorderSide(color: AppColors.alert, width: 6),
                ),
              ),
              child: Text(
                '$reviewer rechazó el comprobante'
                '${payment!.rejectReason == null ? '.' : ': ${payment.rejectReason}'}',
                style: AppText.body(
                  14,
                  FontWeight.w600,
                  color: AppColors.alert,
                ),
              ),
            ),
          ],
          if (proofUrl != null) ...[
            if (payment?.submittedAt != null)
              DetailRow(
                'Comprobante',
                'Subido ${longDate(payment!.submittedAt!, today)}',
              ),
            const SizedBox(height: 6),
            _ProofRow(
              url: proofUrl,
              waiting: order.summary.status == OrderStatus.paymentReview,
              reviewer: reviewer,
              onChange: order.canUploadProof
                  ? () => _attach(context, ref)
                  : null,
            ),
          ],
          if (order.canUploadProof &&
              (proofUrl == null ||
                  payment?.status == PaymentStatus.rejected)) ...[
            const SizedBox(height: 10),
            CutButton(
              label:
                  order.paymentQrUrl != null &&
                      payment?.status != PaymentStatus.rejected
                  ? 'Ya pagó'
                  : 'Subir comprobante',
              icon: Icons.upload_file_outlined,
              fontSize: 17,
              onPressed: () => _attach(context, ref),
            ),
          ],
          if (note != null) ...[
            const SizedBox(height: 4),
            Text(note, style: muted),
          ],
        ],
      ),
    );
  }

  Future<void> _attach(BuildContext context, WidgetRef ref) async {
    final source = await chooseProofSource(context);
    if (source == null || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final file = await pickPhoto(context, ref, source);
    if (file == null || !context.mounted) return;
    final updated = await reviewAndSendProof(
      context,
      orderId: order.summary.id,
      file: file,
    );
    if (updated == null || !context.mounted) return;
    refreshSalesData(ref);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Comprobante enviado. ${order.summary.paymentMethod == PaymentMethod.qr && order.origin != OrderOrigin.web ? 'Miguel' : 'Jimena'} lo va a revisar.',
        ),
      ),
    );
  }
}

class _ProofRow extends StatelessWidget {
  const _ProofRow({
    required this.url,
    required this.waiting,
    required this.reviewer,
    this.onChange,
  });

  final String url;
  final bool waiting;
  final String reviewer;
  final VoidCallback? onChange;

  @override
  Widget build(BuildContext context) {
    final filename = attachmentName(url);
    final image = attachmentImage(url);
    const icon = Icon(Icons.image_outlined, color: AppColors.ink);
    final onChange = this.onChange;
    final thumbnail = ChamferBox(
      color: AppColors.bg,
      padding: EdgeInsets.zero,
      cut: 8,
      child: SizedBox.square(
        dimension: 48,
        child: image == null
            ? icon
            : Image(
                image: image,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => icon,
              ),
      ),
    );
    return Row(
      children: [
        if (image == null)
          thumbnail
        else
          Material(
            type: MaterialType.transparency,
            child: Tooltip(
              message: 'Ver comprobante',
              child: InkWell(
                onTap: () => openProofPhoto(context, image),
                child: thumbnail,
              ),
            ),
          ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(filename, style: AppText.body(14, FontWeight.w600)),
              if (waiting)
                Text(
                  'Lo revisa $reviewer.',
                  style: AppText.body(
                    12.5,
                    FontWeight.w400,
                    color: AppColors.muted,
                  ),
                ),
            ],
          ),
        ),
        if (onChange != null)
          TextLink('Cambiar', icon: Icons.chevron_right, onTap: onChange),
      ],
    );
  }
}
