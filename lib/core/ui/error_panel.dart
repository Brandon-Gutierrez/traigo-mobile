import 'package:flutter/material.dart';

import '../network/api_exception.dart';
import '../theme/app_theme.dart';
import 'chamfer.dart';
import 'cut_button.dart';

/// Texto de error listo para mostrar, venga de la API o de un fallo inesperado.
String errorMessage(Object error) =>
    error is ApiException ? error.message : 'Algo salió mal. Intenta de nuevo.';

/// Aviso de error con botón para reintentar. Se usa en lugar del contenido
/// que no se pudo cargar.
class ErrorPanel extends StatelessWidget {
  const ErrorPanel({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return ErrorNotice(
      message,
      action: CutButton(
        label: 'Reintentar',
        icon: Icons.refresh,
        height: 48,
        fontSize: 17,
        color: AppColors.ink,
        onPressed: onRetry,
      ),
    );
  }
}

/// Mensaje de error legible por el lector de pantalla, con una acción opcional.
class ErrorNotice extends StatelessWidget {
  const ErrorNotice(this.message, {super.key, this.action});

  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return ChamferBox(
      color: AppColors.alt,
      accent: AppColors.alert,
      cut: 11,
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            liveRegion: true,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.error_outline,
                  size: 19,
                  color: AppColors.alert,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    message,
                    style: AppText.body(
                      14,
                      FontWeight.w600,
                      color: AppColors.ink,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (action case final action?) ...[
            const SizedBox(height: 10),
            action,
          ],
        ],
      ),
    );
  }
}
