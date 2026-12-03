import 'package:flutter/material.dart';

import '../../../core/money/money.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/chamfer.dart';
import '../../../core/ui/ficha.dart';

/// El bloque cian del día: cuánto cobró el equipo frente a la meta de la
/// semana.
class WeekBlock extends StatelessWidget {
  const WeekBlock({
    super.key,
    required this.title,
    required this.percent,
    required this.collected,
    required this.target,
    required this.period,
    this.note,
    this.onOpen,
  });

  final String title;
  final int percent;
  final Money collected;
  final Money target;
  final String period;
  final String? note;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final figureText = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Text(
        '$percent %',
        style: AppText.display(27, weight: FontWeight.w800, height: 1),
      ),
    );
    final figure = Semantics(
      label: '$percent por ciento de la meta del equipo',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: 92,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: CircularProgressIndicator(
                value: (percent / 100).clamp(0.0, 1.0),
                backgroundColor: const Color(0x85FFFFFF),
                color: AppColors.ink,
                strokeWidth: 6,
                strokeCap: StrokeCap.round,
              ),
            ),
            Padding(padding: const EdgeInsets.all(10), child: figureText),
          ],
        ),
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

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title,
          icon: Icons.card_giftcard_rounded,
          iconColor: AppColors.ink,
          showRule: false,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  period,
                  textAlign: TextAlign.end,
                  style: AppText.mono(11),
                ),
              ),
              if (onOpen != null) const Icon(Icons.chevron_right, size: 16),
            ],
          ),
        ),
        const SizedBox(height: 5),
        LayoutBuilder(
          builder: (context, constraints) => constraints.maxWidth < 218 * scale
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
                    figure,
                    const SizedBox(width: 8),
                    Expanded(flex: 10, child: amounts(TextAlign.end)),
                  ],
                ),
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
    );
    return ClipPath(
      clipper: const ChamferClipper(cut: 17),
      child: Material(
        color: AppColors.cyan,
        child: InkWell(
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(13, 10, 13, 12),
            child: content,
          ),
        ),
      ),
    );
  }
}
