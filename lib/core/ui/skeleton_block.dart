import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'chamfer.dart';

/// Bloque gris que ocupa el lugar de un contenido mientras carga.
class SkeletonBlock extends StatelessWidget {
  const SkeletonBlock({super.key, required this.height, this.width});

  final double height;
  final double? width;

  @override
  Widget build(BuildContext context) {
    return ChamferBox(
      color: AppColors.receiptSurface,
      padding: EdgeInsets.zero,
      child: SizedBox(
        height: height,
        width: width ?? double.infinity,
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 13),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FractionallySizedBox(
                widthFactor: 0.32,
                child: ColoredBox(
                  color: AppColors.rule,
                  child: SizedBox(height: 7),
                ),
              ),
              SizedBox(height: 8),
              FractionallySizedBox(
                widthFactor: 0.56,
                child: ColoredBox(
                  color: AppColors.rule,
                  child: SizedBox(height: 5),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
