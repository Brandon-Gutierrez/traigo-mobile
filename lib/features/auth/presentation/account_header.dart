import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/brand_logo.dart';
import '../../../core/ui/chamfer.dart';
import '../../../core/ui/ficha.dart';
import '../application/session_controller.dart';

/// Pide confirmar y cierra la sesión.
Future<void> confirmLogout(BuildContext context, WidgetRef ref) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('¿Cerrar sesión?'),
      content: const Text('Tendrás que ingresar otra vez con tu código y tu PIN.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          style: TextButton.styleFrom(foregroundColor: AppColors.alert),
          child: const Text('Cerrar sesión'),
        ),
      ],
    ),
  );
  if (confirmed == true && context.mounted) {
    await ref.read(sessionControllerProvider.notifier).logout();
  }
}

/// Encabezado de la primera pantalla de cada rol: marca, saludo, puesto y el
/// acceso a la cuenta.
class AccountHeader extends StatelessWidget {
  const AccountHeader({
    super.key,
    required this.greeting,
    required this.detail,
    this.compact = false,
  });

  final String greeting;

  /// Puesto y código.
  final String detail;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BrandLogo(BrandAsset.wordmark, width: compact ? 89 : 96),
              const SizedBox(height: 8),
              Text(
                greeting,
                style: AppText.display(compact ? 28 : 30, height: 1.1),
              ),
              const SizedBox(height: 4),
              Text(
                compact ? detail : detail.toUpperCase(),
                style: AppText.mono(
                  compact ? 11 : 12,
                  color: AppColors.muted,
                  letterSpacing: compact ? null : 0.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        if (compact)
          ClipPath(
            clipper: const ChamferClipper(cut: 9),
            child: Material(
              color: AppColors.alt,
              child: IconButton(
                icon: const Icon(Icons.person_outline, size: 20, color: AppColors.ink),
                tooltip: 'Mi cuenta',
                onPressed: () => context.push(AppRoutes.account),
              ),
            ),
          )
        else
          SquareIconButton(
            icon: Icons.person_outline,
            tooltip: 'Mi cuenta',
            onPressed: () => context.push(AppRoutes.account),
          ),
      ],
    );
  }
}
