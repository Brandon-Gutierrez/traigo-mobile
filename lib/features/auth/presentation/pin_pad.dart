import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/chamfer.dart';

/// Los recuadros de un código numérico. El que sigue se marca en violeta.
///
/// Con [obscure] muestra un punto por número (PIN); si no, el número escrito
/// (código de verificación).
class DigitBoxes extends StatelessWidget {
  const DigitBoxes({
    super.key,
    required this.value,
    required this.length,
    required this.semanticName,
    this.obscure = true,
    this.boxWidth = 62,
    this.boxHeight = 66,
    this.gap = 12,
    this.mainAxisAlignment = MainAxisAlignment.start,
  });

  final String value;
  final int length;

  /// Para el lector de pantalla. Ej: «PIN».
  final String semanticName;
  final bool obscure;
  final double boxWidth;
  final double boxHeight;
  final double gap;
  final MainAxisAlignment mainAxisAlignment;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$semanticName, ${value.length} de $length números ingresados',
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, constraints) {
            // En pantallas angostas los recuadros se achican para no salirse.
            final spacing = math.min(gap, constraints.maxWidth / (2 * length));
            final width = math.min(
              boxWidth,
              (constraints.maxWidth - spacing * (length - 1)) / length,
            );
            return Row(
              mainAxisAlignment: mainAxisAlignment,
              children: [
                for (var i = 0; i < length; i++) ...[
                  if (i > 0) SizedBox(width: spacing),
                  _box(i, width),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _box(int index, double width) {
    final active = index == value.length;
    const side = BorderSide(color: AppColors.violet, width: 2);
    final filled = index < value.length;
    return Container(
      width: width,
      height: boxHeight,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: active ? AppColors.weekSurface : AppColors.alt,
        border: active
            ? const Border(
                top: side,
                left: side,
                right: side,
                bottom: BorderSide(color: AppColors.violet, width: 3),
              )
            : const Border(bottom: BorderSide(color: AppColors.ink, width: 3)),
      ),
      child: Text(
        filled ? (obscure ? '•' : value[index]) : '',
        textScaler: TextScaler.noScaling,
        style: AppText.display(obscure ? 34 : 30),
      ),
    );
  }
}

/// Teclado numérico grande del diseño: 1 al 9, 0 y borrar.
class PinPad extends StatelessWidget {
  const PinPad({super.key, required this.onDigit, required this.onBackspace});

  final ValueChanged<String>? onDigit;
  final VoidCallback? onBackspace;

  static const _rows = [
    ['1', '2', '3'],
    ['4', '5', '6'],
    ['7', '8', '9'],
    ['', '0', '<'],
  ];

  static const _keyHeight = 49.0;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var r = 0; r < _rows.length; r++) ...[
          if (r > 0) const SizedBox(height: 7),
          Row(
            children: [
              for (var c = 0; c < 3; c++) ...[
                if (c > 0) const SizedBox(width: 8),
                Expanded(child: _key(_rows[r][c])),
              ],
            ],
          ),
        ],
      ],
    );
  }

  Widget _key(String value) {
    if (value.isEmpty) return const SizedBox(height: _keyHeight);
    final erase = value == '<';
    final digit = onDigit;
    final onTap = erase
        ? onBackspace
        : (digit == null ? null : () => digit(value));
    final color = onTap == null ? AppColors.muted : AppColors.ink;
    return Semantics(
      key: ValueKey(erase ? 'pin-backspace' : 'pin-key-$value'),
      button: true,
      label: erase ? 'Borrar último número' : value,
      enabled: onTap != null,
      excludeSemantics: true,
      onTap: onTap,
      child: ClipPath(
        clipper: const ChamferClipper(cut: 8),
        child: Material(
          color: onTap != null && erase ? AppColors.weekSurface : AppColors.alt,
          child: InkWell(
            onTap: onTap,
            focusColor: AppColors.weekSurface,
            splashColor: AppColors.weekRule,
            child: SizedBox(
              height: _keyHeight,
              child: Center(
                child: erase
                    ? Icon(Icons.backspace_outlined, size: 22, color: color)
                    : Text(
                        value,
                        textScaler: TextScaler.noScaling,
                        style: AppText.display(
                          23,
                          weight: FontWeight.w600,
                          color: color,
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
