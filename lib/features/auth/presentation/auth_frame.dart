import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/brand_logo.dart';
import '../../../core/ui/chamfer.dart';
import '../../../core/ui/error_panel.dart';

/// Marco común del ingreso y del segundo paso.
class AuthFrame extends StatelessWidget {
  const AuthFrame({
    super.key,
    required this.title,
    required this.icon,
    required this.children,
    this.description,
    this.surface = AppColors.weekSurface,
    this.titleSize = 30,
  });

  final String title;
  final IconData icon;
  final List<Widget> children;
  final String? description;
  final Color surface;
  final double titleSize;

  @override
  Widget build(BuildContext context) {
    final description = this.description;
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: BrandLogo(BrandAsset.wordmark, width: 133),
                  ),
                  const SizedBox(height: 14),
                  ChamferBox(
                    color: surface,
                    accent: AppColors.violet,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(icon, color: AppColors.violet, size: 24),
                        const SizedBox(height: 5),
                        Semantics(
                          header: true,
                          child: Text(
                            title,
                            style: AppText.display(titleSize, height: 1.1),
                          ),
                        ),
                        if (description != null) ...[
                          const SizedBox(height: 5),
                          Text(
                            description,
                            style: AppText.body(
                              14,
                              FontWeight.w400,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  ...children,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Aviso de error del formulario.
class FormError extends StatelessWidget {
  const FormError(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) => ErrorNotice(message);
}

/// «Falta 1 número» / «Faltan 3 números».
String missingDigitsLabel(int missing) =>
    missing == 1 ? 'Falta 1 número' : 'Faltan $missing números';
