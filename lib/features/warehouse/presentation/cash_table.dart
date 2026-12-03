/// El desglose de caja que ven Almacén y Control.
library;

import 'package:flutter/material.dart';

import '../../../core/money/money.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/chamfer.dart';
import '../../../core/ui/ficha.dart';
import '../../orders/presentation/order_widgets.dart' show paymentIcon;
import '../domain/warehouse.dart';

class CashSummary extends StatelessWidget {
  const CashSummary(this.day, {super.key, required this.title});

  final CashDay day;
  final String title;

  @override
  Widget build(BuildContext context) {
    final paid = day.paidOrders == 1
        ? '1 pedido cobrado'
        : '${day.paidOrders} pedidos cobrados';
    return ChamferBox(
      color: AppColors.cyan,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title,
            icon: Icons.account_balance_wallet_outlined,
            iconColor: AppColors.ink,
            showRule: false,
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                day.collected.format(),
                style: AppText.display(
                  40,
                  weight: FontWeight.w800,
                  height: 1.1,
                ),
              ),
            ),
          ),
          Text(
            day.pendingOrders == 0
                ? paid
                : '$paid · ${day.pendingOrders} por cobrar',
            style: AppText.body(13.5, FontWeight.w400),
          ),
        ],
      ),
    );
  }
}

class CashLineRow extends StatelessWidget {
  const CashLineRow({
    super.key,
    required this.line,
    required this.received,
    required this.difference,
  });

  final CashLine line;
  final Widget received;
  final Money? difference;

  @override
  Widget build(BuildContext context) {
    final difference = this.difference;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: ChamferBox(
        color: AppColors.alt,
        cut: 9,
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 6,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        paymentIcon(line.method),
                        size: 17,
                        color: AppColors.violet,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          line.method.label,
                          style: AppText.body(15, FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Según pedidos ${line.expected.formatInline()}',
                    style: AppText.body(
                      13,
                      FontWeight.w400,
                      color: AppColors.muted,
                    ),
                  ),
                  if (difference != null) ...[
                    const SizedBox(height: 3),
                    IconStatus(
                      difference.isZero ? MarkKind.ok : MarkKind.bad,
                      difference.isZero
                          ? 'Cuadra'
                          : '${difference.isNegative ? 'Faltan' : 'Sobran'} ${(difference.isNegative ? Money.zero - difference : difference).formatInline()}',
                    ),
                  ],
                  if (line.note case final note? when note.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      note,
                      style: AppText.body(
                        13,
                        FontWeight.w400,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 5,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Recibido (Bs)',
                    textAlign: TextAlign.right,
                    style: AppText.body(13, FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  received,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// `+Bs 20`, `−Bs 50` o `Bs 0`.
String _signed(Money difference) =>
    '${difference > Money.zero ? '+' : ''}${difference.format()}';

/// Las diferencias por método siguen visibles aunque se compensen en el total.
class CashDifference extends StatelessWidget {
  const CashDifference({
    super.key,
    required this.total,
    required this.hasDifference,
  });

  final Money? total;
  final bool hasDifference;

  @override
  Widget build(BuildContext context) {
    final total = this.total;
    final (kind, label, surface) = switch ((total, hasDifference)) {
      (null, _) => (
        MarkKind.pending,
        'Completa lo recibido',
        AppColors.receiptSurface,
      ),
      (final total?, true) when total.isZero => (
        MarkKind.bad,
        'Hay diferencias por método',
        AppColors.alertSurface,
      ),
      (_, true) => (MarkKind.bad, 'Diferencia neta', AppColors.alertSurface),
      (_, false) => (
        MarkKind.ok,
        'Todos los métodos cuadran',
        AppColors.commissionSurface,
      ),
    };
    return ChamferBox(
      color: surface,
      cut: 10,
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 10,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          IconStatus(kind, label),
          if (total != null && hasDifference)
            Text(
              _signed(total),
              style: AppText.mono(
                14,
                weight: FontWeight.w700,
                color: AppColors.alert,
              ),
            ),
        ],
      ),
    );
  }
}

class CashDetails extends StatelessWidget {
  const CashDetails({
    super.key,
    required this.title,
    required this.icon,
    required this.children,
    this.subtitle,
  });

  final String title;
  final IconData icon;
  final List<Widget> children;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final subtitle = this.subtitle;
    const shape = BeveledRectangleBorder(
      borderRadius: BorderRadius.only(topRight: Radius.circular(9)),
    );
    return ExpansionTile(
      title: Text(title, style: AppText.body(14, FontWeight.w600)),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle,
              style: AppText.body(
                12.5,
                FontWeight.w400,
                color: AppColors.muted,
              ),
            ),
      leading: Icon(icon, size: 19),
      tilePadding: const EdgeInsets.symmetric(horizontal: 10),
      childrenPadding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
      shape: shape,
      collapsedShape: shape,
      clipBehavior: Clip.antiAlias,
      backgroundColor: AppColors.receiptSurface,
      collapsedBackgroundColor: AppColors.receiptSurface,
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }
}

class SentCashLines extends StatelessWidget {
  const SentCashLines(this.day, {super.key});

  final CashDay day;

  @override
  Widget build(BuildContext context) {
    final note = day.note;
    final incomplete = day.lines.any((line) => line.difference == null);
    final hasDifference = day.lines.any(
      (line) => line.difference?.isZero == false,
    );
    final difference = incomplete
        ? null
        : day.lines.fold(Money.zero, (sum, line) => sum + line.difference!);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final line in day.lines)
          CashLineRow(
            line: line,
            difference: line.difference,
            received: Text(
              line.counted?.format(symbol: false) ?? '—',
              textAlign: TextAlign.right,
              style: AppText.mono(13.5, weight: FontWeight.w700),
            ),
          ),
        CashDifference(total: difference, hasDifference: hasDifference),
        if (note != null) ...[
          const SizedBox(height: 8),
          CashDetails(
            title: 'Ver nota del cierre',
            icon: Icons.notes,
            children: [Text(note, style: AppText.body(14, FontWeight.w400))],
          ),
        ],
      ],
    );
  }
}

class PendingCollectionRow extends StatelessWidget {
  const PendingCollectionRow(this.pending, {super.key});

  final PendingCollection pending;

  @override
  Widget build(BuildContext context) {
    final seller = pending.sellerName;
    final detail = pending.detail;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  seller == null
                      ? pending.number
                      : '${pending.number} · $seller',
                  style: AppText.mono(11.5, color: AppColors.muted),
                ),
                Text(
                  pending.customerName,
                  style: AppText.body(15, FontWeight.w600),
                ),
                Text(
                  detail == null
                      ? pending.method.label
                      : '${pending.method.label} · $detail',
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
          Expanded(
            child: Text(
              pending.total.format(),
              textAlign: TextAlign.right,
              style: AppText.display(17),
            ),
          ),
        ],
      ),
    );
  }
}

/// Lo que todavía no se cobró ese día.
List<Widget> pendingCollections(CashDay day) => [
  if (day.pending.isNotEmpty) ...[
    const SizedBox(height: 14),
    CashDetails(
      title: day.pending.length == 1
          ? '1 pendiente de cobro'
          : '${day.pending.length} pendientes de cobro',
      icon: Icons.schedule,
      children: [
        for (final pending in day.pending) PendingCollectionRow(pending),
      ],
    ),
  ],
];
