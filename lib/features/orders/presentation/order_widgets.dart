import 'package:flutter/material.dart';

import '../../../core/money/money.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/chamfer.dart';
import '../../../core/ui/ficha.dart';
import '../domain/orders.dart';

IconData paymentIcon(PaymentMethod method) => switch (method) {
  PaymentMethod.qr => Icons.qr_code,
  PaymentMethod.transfer => Icons.swap_horiz,
  PaymentMethod.cash => Icons.payments_outlined,
  PaymentMethod.card => Icons.credit_card_outlined,
};

class SaleTotal extends StatelessWidget {
  const SaleTotal(this.amount, {super.key, this.label = 'Total'});

  final Money amount;
  final String label;

  @override
  Widget build(BuildContext context) => ChamferBox(
    color: AppColors.cyan,
    padding: const EdgeInsets.fromLTRB(12, 7, 12, 8),
    child: DetailRow(
      label,
      amount.format(),
      labelStyle: AppText.body(16, FontWeight.w700),
      valueStyle: AppText.display(24, weight: FontWeight.w800),
    ),
  );
}

/// El estado de un pedido, con ícono y texto.
class OrderStatusMark extends StatelessWidget {
  const OrderStatusMark(this.status, {super.key});

  final OrderStatus status;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = switch (status) {
      OrderStatus.paid || OrderStatus.ready || OrderStatus.delivered => (
        Icons.check_circle_outline,
        AppColors.commissionInk,
      ),
      OrderStatus.pendingPayment ||
      OrderStatus.paymentReview => (Icons.schedule_outlined, AppColors.violet),
      OrderStatus.cancelled ||
      OrderStatus.expired ||
      OrderStatus.returned => (Icons.info_outline, AppColors.alert),
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 17, color: color),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            status.label,
            style: AppText.body(13, FontWeight.w700, color: color),
          ),
        ),
      ],
    );
  }
}

const _months = [
  'ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic',
];

const _weekdays = [
  'lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo',
];

/// `domingo 6 dic`.
String weekdayDate(DateTime date) =>
    '${_weekdays[date.weekday - 1]} ${date.day} ${_months[date.month - 1]}';

/// `11:09`, en la hora del celular.
String clockTime(DateTime at) {
  final local = at.toLocal();
  return '${local.hour.toString().padLeft(2, '0')}:'
      '${local.minute.toString().padLeft(2, '0')}';
}

int _daysAgo(DateTime at, DateTime today) {
  final local = at.toLocal();
  return DateTime.utc(today.year, today.month, today.day)
      .difference(DateTime.utc(local.year, local.month, local.day))
      .inDays;
}

/// En la lista: la hora si es de hoy, «Ayer» o «1 dic».
String shortDate(DateTime at, DateTime today) {
  final local = at.toLocal();
  return switch (_daysAgo(at, today)) {
    0 => clockTime(at),
    1 => 'Ayer',
    _ => '${local.day} ${_months[local.month - 1]}',
  };
}

/// En el detalle: «Hoy 11:09», «Ayer 16:20», «Mañana 10:00» o «1 dic 15:05».
String longDate(DateTime at, DateTime today) => '${dayLabel(at, today)} ${clockTime(at)}';

/// «Hoy», «Ayer», «Mañana» o «1 dic».
String dayLabel(DateTime at, DateTime today) {
  final local = at.toLocal();
  return switch (_daysAgo(at, today)) {
    0 => 'Hoy',
    1 => 'Ayer',
    -1 => 'Mañana',
    _ => '${local.day} ${_months[local.month - 1]}',
  };
}
