import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_routes.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/async_page.dart';
import '../../../core/ui/chamfer.dart';
import '../../../core/ui/dialogs.dart';
import '../../../core/ui/ficha.dart';
import '../../../core/ui/form_pieces.dart';
import '../../team/presentation/week_widgets.dart' show WeekSection;
import '../application/control_providers.dart';
import '../domain/admin.dart';
import 'panel_widgets.dart';

class AccessScreen extends StatelessWidget {
  const AccessScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AsyncPage(
      provider: teamAccountsProvider,
      header: [
        BackLink('Más', onTap: () => context.go(AppRoutes.more)),
        const PageTitle('Accesos del equipo', size: 28),
        const SizedBox(height: 14),
      ],
      builder: (context, ref, accounts) => [
        if (accounts.isEmpty)
          const WeekSection(
            title: 'Sin cuentas disponibles',
            icon: Icons.groups_outlined,
            children: [HintText('Aparecerán aquí al activarlas.')],
          ),
        for (final account in accounts)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _Account(account),
          ),
      ],
    );
  }
}

class _Account extends ConsumerWidget {
  const _Account(this.account);

  final TeamAccount account;

  Future<void> _revoke(BuildContext context, WidgetRef ref) async {
    final ok = await confirmAction(
      context,
      title: '¿Cerrar las sesiones de ${account.name}?',
      body: 'Tendrá que volver a entrar con su código y PIN.',
      action: 'Cerrar sesiones',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    await runPanelAction(
      context,
      () => ref.read(adminRepositoryProvider).revokeSessions(account.id),
      success: 'Sesiones de ${account.name} cerradas.',
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ChamferBox(
      key: ValueKey('account-${account.id}'),
      color: AppColors.receiptSurface,
      cut: 11,
      padding: const EdgeInsets.fromLTRB(13, 12, 13, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.person_outline,
                color: AppColors.violet,
                size: 24,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(account.name, style: AppText.display(18)),
                    Text(
                      '${account.code} · ${account.title}',
                      style: AppText.body(
                        13,
                        FontWeight.w400,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          TextLink(
            'Cerrar sesiones',
            color: AppColors.ink,
            icon: Icons.logout,
            onTap: () => _revoke(context, ref),
          ),
        ],
      ),
    );
  }
}
