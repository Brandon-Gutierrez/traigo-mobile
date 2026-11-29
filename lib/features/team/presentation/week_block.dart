import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/money/money.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/chamfer.dart';
import '../../../core/ui/ficha.dart';
import '../domain/bonus.dart';

/// El bloque cian del día: cuánto cobró el equipo frente a la meta de la
/// semana.
class WeekBlock extends StatelessWidget {
  const WeekBlock({
    super.key,
    required this.title,
    required this.percent,
    required this.collected,
    required this.target,
    this.period,
    this.note,
  });

  final String title;
  final int percent;
  final Money collected;
  final Money target;
  final String? period;
  final String? note;

  /// Debajo de este ancho el detalle pasa bajo la cifra grande.
  static const _sideBySideWidth = 270.0;

  @override
  Widget build(BuildContext context) {
    if (period case final period?) return _withPeriod(context, period);

    final figure = Text(
      '$percent %',
      maxLines: 1,
      softWrap: false,
      // La cifra ya es enorme: no necesita crecer más con la letra del sistema.
      textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.1),
      style: AppText.display(48, weight: FontWeight.w800, height: 1.05),
    );
    final detail = Text(
      'cobrado ${collected.formatInline()} de ${target.formatInline()}',
      style: AppText.body(14.5, FontWeight.w400, height: 1.25),
    );

    return SizedBox(
      width: double.infinity,
      child: ChamferBox(
        color: AppColors.cyan,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title.toUpperCase(),
              style: AppText.label(color: AppColors.ink),
            ),
            const SizedBox(height: 2),
            LayoutBuilder(
              builder: (context, constraints) =>
                  constraints.maxWidth < _sideBySideWidth
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [figure, detail],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        figure,
                        const SizedBox(width: 10),
                        Flexible(child: detail),
                      ],
                    ),
            ),
            const SizedBox(height: 8),
            TickRuler(
              count: 20,
              filled: math.min(20, percent ~/ 5),
              semanticLabel: '$percent por ciento de la meta del equipo',
              on: AppColors.ink,
              off: AppColors.bg,
            ),
          ],
        ),
      ),
    );
  }

  Widget _withPeriod(BuildContext context, String period) {
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final maximum = BonusLevel.superior.fromPercent;
    final figure = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Text(
        '$percent %',
        style: AppText.display(49, weight: FontWeight.w800, height: 1),
      ),
    );

    Widget amounts(TextAlign align) => Column(
      crossAxisAlignment: align == TextAlign.end
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Text(
          '${collected.format()} cobrados',
          style: AppText.body(14, FontWeight.w700),
          textAlign: align,
        ),
        Text(
          'Meta de ${target.format()}',
          style: AppText.body(13, FontWeight.w500),
          textAlign: align,
        ),
      ],
    );

    return ChamferBox(
      color: AppColors.cyan,
      cut: 17,
      padding: const EdgeInsets.fromLTRB(13, 10, 13, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title,
            icon: Icons.card_giftcard_rounded,
            iconColor: AppColors.ink,
            showRule: false,
            trailing: Text(
              period,
              textAlign: TextAlign.end,
              style: AppText.mono(11),
            ),
          ),
          const SizedBox(height: 5),
          LayoutBuilder(
            builder: (context, constraints) =>
                constraints.maxWidth < 218 * scale
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      figure,
                      const SizedBox(height: 3),
                      amounts(TextAlign.start),
                    ],
                  )
                : Row(
                    children: [
                      Flexible(flex: 9, child: figure),
                      const SizedBox(width: 8),
                      Expanded(flex: 10, child: amounts(TextAlign.end)),
                    ],
                  ),
          ),
          const SizedBox(height: 7),
          ProgressTrack(
            value: target.isZero
                ? 0
                : collected.cents / target.cents * 100 / maximum,
            threshold: BonusLevel.complete.fromPercent / maximum,
            label:
                '$percent por ciento de la meta. Premio completo al 100 por ciento.',
            color: AppColors.ink,
            trackColor: const Color(0x85FFFFFF),
            markerColor: AppColors.bg,
            height: 7,
          ),
          if (note case final note?) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(Icons.north_east, size: 14),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(note, style: AppText.body(12, FontWeight.w500)),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
