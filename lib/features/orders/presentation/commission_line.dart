import 'package:flutter/material.dart';

import '../../../core/money/money.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/chamfer.dart';
import '../../../core/ui/ficha.dart';

/// Importe o porcentaje de comisión, cuando esté definido.
class CommissionLine extends StatelessWidget {
  const CommissionLine({
    super.key,
    required this.label,
    this.percent,
    this.amount,
    this.highlight = false,
  });

  final String label;

  /// % del producto (en la ficha).
  final double? percent;

  /// Monto ya calculado (en un pedido).
  final Money? amount;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final percent = this.percent;
    final value =
        amount?.formatFixed() ??
        (percent == null
            ? 'Por definir'
            : '${percent.toStringAsFixed(percent.truncateToDouble() == percent ? 0 : 2)} %');
    final known = amount != null || percent != null;
    final row = LeaderRow(
      label,
      value,
      labelStyle: AppText.body(14, FontWeight.w500),
      valueStyle: known
          ? AppText.mono(
              14,
              weight: FontWeight.w700,
              color: AppColors.commissionInk,
            )
          : AppText.body(12, FontWeight.w500, color: AppColors.muted),
    );
    if (!highlight) return row;

    return ChamferBox(
      color: AppColors.commissionSurface,
      padding: const EdgeInsets.fromLTRB(10, 5, 10, 6),
      child: Row(
        children: [
          const Icon(
            Icons.account_balance_wallet_outlined,
            size: 17,
            color: AppColors.commissionInk,
          ),
          const SizedBox(width: 7),
          Expanded(child: row),
        ],
      ),
    );
  }
}
