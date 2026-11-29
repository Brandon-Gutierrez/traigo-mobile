import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/brand_logo.dart';
import '../../../core/ui/error_panel.dart';
import '../application/session_controller.dart';

/// Pantalla de arranque: recupera la sesión guardada. Si no hay internet
/// ofrece reintentar en lugar de sacar a la persona de su cuenta.
class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionControllerProvider);
    final error = session.error;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const BrandLogo(BrandAsset.wordmark, width: 146),
                  const SizedBox(height: 22),
                  if (session.isLoading || error == null)
                    Semantics(
                      liveRegion: true,
                      child: Column(
                        children: [
                          Text(
                            'Cargando tu sesión…',
                            style: AppText.body(15, FontWeight.w600),
                          ),
                          const SizedBox(height: 12),
                          const SizedBox(
                            width: 132,
                            child: LinearProgressIndicator(
                              backgroundColor: AppColors.weekRule,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ErrorPanel(
                      message: errorMessage(error),
                      onRetry: () => ref.invalidate(sessionControllerProvider),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
