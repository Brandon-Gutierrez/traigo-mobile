/// Encabezados, datos, progreso, estados y enlaces.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Etiqueta de la sección con una acción opcional.
class SectionHeader extends StatelessWidget {
  const SectionHeader(
    this.label, {
    super.key,
    this.trailing,
    this.icon,
    this.iconColor = AppColors.violet,
    this.showRule = false,
  });

  final String label;
  final Widget? trailing;
  final IconData? icon;
  final Color iconColor;
  final bool showRule;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showRule)
          ColoredBox(
            color: AppColors.ink,
            child: SizedBox(height: icon == null ? 3 : 2),
          ),
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: trailing == null ? 28 : 40),
          child: Row(
            children: [
              if (icon case final icon?) ...[
                Icon(icon, size: 16, color: iconColor),
                const SizedBox(width: 7),
              ],
              Expanded(
                child: Text(
                  icon == null ? label.toUpperCase() : label,
                  style: icon == null ? AppText.label() : AppText.display(16),
                  semanticsLabel: label,
                ),
              ),
              if (trailing case final trailing?)
                if (icon == null)
                  trailing
                else ...[
                  const SizedBox(width: 6),
                  Flexible(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: trailing,
                    ),
                  ),
                ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Dato y valor dentro de una tarjeta. Ambos pueden ocupar varias líneas.
class DetailRow extends StatelessWidget {
  const DetailRow(
    this.label,
    this.value, {
    super.key,
    this.labelStyle,
    this.valueStyle,
  });

  final String label;
  final String value;
  final TextStyle? labelStyle;
  final TextStyle? valueStyle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: labelStyle ?? AppText.body(14, FontWeight.w500),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: valueStyle ?? AppText.body(14, FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

/// Avance en una escala con un mínimo o un escalón marcado.
class ProgressTrack extends StatelessWidget {
  const ProgressTrack({
    super.key,
    required this.value,
    required this.threshold,
    required this.label,
    this.color = AppColors.violet,
    this.trackColor = AppColors.weekRule,
    this.markerColor = AppColors.ink,
    this.height = 5,
  });

  final double value;
  final double threshold;
  final String label;
  final Color color;
  final Color trackColor;
  final Color markerColor;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          const markerWidth = 2.0;
          return SizedBox(
            height: height + 4,
            child: Stack(
              children: [
                Positioned.fill(
                  top: 2,
                  bottom: 2,
                  child: ColoredBox(color: trackColor),
                ),
                PositionedDirectional(
                  start: 0,
                  top: 2,
                  bottom: 2,
                  width: width * value.clamp(0, 1),
                  child: ColoredBox(color: color),
                ),
                PositionedDirectional(
                  start:
                      math.max(0, width - markerWidth) * threshold.clamp(0, 1),
                  width: markerWidth,
                  top: 0,
                  bottom: 0,
                  child: ColoredBox(color: markerColor),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

enum MarkKind { ok, pending, bad }

class IconStatus extends StatelessWidget {
  const IconStatus(this.kind, this.text, {super.key, this.icon});

  final MarkKind kind;
  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final (symbol, color) = switch (kind) {
      MarkKind.ok => (Icons.check_circle_outline, AppColors.commissionInk),
      MarkKind.pending => (Icons.schedule_outlined, AppColors.ink),
      MarkKind.bad => (Icons.error_outline, AppColors.alert),
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon ?? symbol, size: 17, color: color),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            style: AppText.body(13, FontWeight.w600, color: color),
          ),
        ),
      ],
    );
  }
}

/// Enlace subrayado en violeta con un área de toque cómoda.
class TextLink extends StatelessWidget {
  const TextLink(
    this.label, {
    super.key,
    required this.onTap,
    this.color = AppColors.violet,
    this.icon,
  });

  final String label;
  final VoidCallback onTap;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      link: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  label,
                  style: AppText.body(
                    14,
                    FontWeight.w600,
                    color: color,
                    decoration: icon == null ? TextDecoration.underline : null,
                  ),
                ),
              ),
              if (icon case final icon?) Icon(icon, size: 16, color: color),
            ],
          ),
        ),
      ),
    );
  }
}
