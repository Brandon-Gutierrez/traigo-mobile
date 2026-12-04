/// «Por autorizar»: lo que Dirección aprueba o devuelve.
library;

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
import '../../control/application/control_providers.dart';
import '../../control/presentation/panel_widgets.dart';
import '../../team/presentation/week_widgets.dart'
    show OpenRow, SideNote, WeekSection;
import '../domain/authorizations.dart';

class AuthorizationsScreen extends StatelessWidget {
  const AuthorizationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AsyncPage(
      provider: authorizationsProvider,
      header: const [PageTitle('Por autorizar'), SizedBox(height: 10)],
      builder: (context, ref, items) {
        final now = ref.watch(nowProvider)();
        final payments = items.where((item) => _isPayment(item.type)).toList();
        final prices = items.where((item) => !_isPayment(item.type)).toList();
        return [
          if (items.isEmpty)
            Text(
              'No hay nada esperando tu autorización.',
              style: AppText.body(15, FontWeight.w400, color: AppColors.muted),
            ),
          for (final (title, icon, color, group) in [
            (
              'Pagos',
              Icons.payments_outlined,
              AppColors.commissionSurface,
              payments,
            ),
            (
              'Precios y promociones',
              Icons.sell_outlined,
              AppColors.weekSurface,
              prices,
            ),
          ])
            if (group.isNotEmpty) ...[
              WeekSection(
                title: title,
                icon: icon,
                color: color,
                children: [
                  for (final item in group)
                    OpenRow(
                      showRule: false,
                      icon: _authorizationIcon(item.type),
                      onTap: () => context.go(
                        AppRoutes.authorization(item.type.apiValue, item.id),
                      ),
                      children: [
                        Text(
                          item.type.label,
                          style: AppText.body(
                            13,
                            FontWeight.w600,
                            color: AppColors.violet,
                          ),
                        ),
                        Text(
                          item.title,
                          style: AppText.body(
                            15.5,
                            FontWeight.w600,
                            height: 1.2,
                          ),
                        ),
                        Text(
                          [
                            'Lo envió ${item.requestedBy} ${timeAgo(item.requestedAt, now)}',
                            if (item.amount != null)
                              item.amount!.formatInline(),
                          ].join(' · '),
                          style: AppText.body(
                            13,
                            FontWeight.w400,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
              const SizedBox(height: 10),
            ],
        ];
      },
    );
  }
}

bool _isPayment(AuthorizationType type) =>
    type == AuthorizationType.weeklyBonus ||
    type == AuthorizationType.commissions;

IconData _authorizationIcon(AuthorizationType type) => switch (type) {
  AuthorizationType.weeklyBonus => Icons.emoji_events_outlined,
  AuthorizationType.commissions => Icons.payments_outlined,
  AuthorizationType.priceChange => Icons.sell_outlined,
  AuthorizationType.promotion => Icons.campaign_outlined,
};

class AuthorizationScreen extends StatelessWidget {
  const AuthorizationScreen({super.key, required this.type, required this.id});

  final AuthorizationType type;
  final String id;

  @override
  Widget build(BuildContext context) {
    return AsyncPage(
      provider: authorizationProvider((type: type, id: id)),
      header: [
        BackLink('Por autorizar', onTap: () => context.go(AppRoutes.approve)),
      ],
      builder: (context, ref, detail) => [_Detail(detail)],
    );
  }
}

class _Detail extends ConsumerWidget {
  const _Detail(this.detail);

  final AuthorizationDetail detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = detail.item;
    final now = ref.watch(nowProvider)();
    final amount = item.amount;
    final isPayment = _isPayment(item.type);
    final approveLabel = switch (item.type) {
      AuthorizationType.weeklyBonus ||
      AuthorizationType.commissions => 'Autorizar pago',
      AuthorizationType.priceChange => 'Aprobar el cambio',
      AuthorizationType.promotion => 'Aprobar la promoción',
    };

    Future<bool> askApproval() => confirmAction(
      context,
      title: '¿$approveLabel?',
      body: switch (item.type) {
        AuthorizationType.weeklyBonus =>
          'La semana queda cerrada: ya no se cambian los resultados.',
        AuthorizationType.commissions => 'Después se podrá registrar el pago.',
        AuthorizationType.priceChange => 'El precio nuevo se aplica enseguida.',
        AuthorizationType.promotion => 'La promoción se podrá publicar.',
      },
      action: 'Autorizar',
    );

    Future<void> approve() async {
      if (!context.mounted) return;
      final done = await runPanelAction(
        context,
        () =>
            ref.read(managementRepositoryProvider).approve(item.type, item.id),
        success: 'Autorizado.',
      );
      if (done && context.mounted) context.go(AppRoutes.approve);
    }

    Future<void> sendBack() async {
      final reason = await askReason(
        context,
        title: '¿Devolver para corregir?',
        label: 'Motivo',
        action: 'Devolver',
        destructive: true,
      );
      if (reason == null || !context.mounted) return;
      final done = await runPanelAction(
        context,
        () => ref
            .read(managementRepositoryProvider)
            .sendBack(item.type, item.id, reason: reason),
        success: 'Devuelto para corregir.',
      );
      if (done && context.mounted) context.go(AppRoutes.approve);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageTitle(switch (item.type) {
          AuthorizationType.weeklyBonus => 'Autorizar bono',
          AuthorizationType.commissions => 'Autorizar comisiones',
          AuthorizationType.priceChange => 'Aprobar precio',
          AuthorizationType.promotion => 'Aprobar promoción',
        }, size: 28),
        const SizedBox(height: 10),
        ChamferBox(
          color: isPayment
              ? AppColors.commissionSurface
              : AppColors.receiptSurface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionHeader(
                item.title,
                icon: _authorizationIcon(item.type),
                showRule: false,
              ),
              if (amount != null)
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    amount.format(),
                    style: AppText.display(
                      40,
                      weight: FontWeight.w800,
                      height: 1.1,
                    ),
                  ),
                ),
              Text(
                [
                  if (detail.pays.isNotEmpty)
                    'a ${detail.pays.length} ${detail.pays.length == 1 ? 'persona' : 'personas'}',
                  '${detail.pays.isEmpty ? 'Lo' : 'lo'} envió ${item.requestedBy} '
                      '${timeAgo(item.requestedAt, now)}',
                ].join(' · '),
                style: AppText.body(13.5, FontWeight.w400),
              ),
            ],
          ),
        ),
        if (detail.pays.isNotEmpty) ...[
          const SizedBox(height: 12),
          WeekSection(
            title: item.type == AuthorizationType.commissions
                ? 'Por persona'
                : 'Se paga',
            icon: Icons.people_outline,
            color: AppColors.commissionSurface,
            children: [
              for (final line in detail.pays)
                DetailRow(line.name, line.amount.format()),
            ],
          ),
        ],
        if (detail.unpaid.isNotEmpty) ...[
          const SizedBox(height: 10),
          WeekSection(
            title: 'No se paga',
            icon: Icons.info_outline,
            children: [
              for (final line in detail.unpaid) ...[
                DetailRow(
                  line.name,
                  line.amount.format(),
                  labelStyle: AppText.body(15, FontWeight.w600),
                ),
                if (line.reason != null) HintText(line.reason!),
              ],
            ],
          ),
        ],
        if (detail.changes.isNotEmpty) ...[
          const SizedBox(height: 12),
          WeekSection(
            title: 'Qué cambia',
            icon: Icons.swap_horiz,
            color: AppColors.weekSurface,
            children: [
              for (final change in detail.changes)
                DetailRow(
                  change.label,
                  change.before == null
                      ? change.after
                      : '${change.before} → ${change.after}',
                  valueStyle: AppText.mono(14, weight: FontWeight.w700),
                ),
            ],
          ),
        ],
        if (detail.checks.isNotEmpty) ...[
          const SizedBox(height: 12),
          WeekSection(
            title: item.type == AuthorizationType.weeklyBonus
                ? 'Revisión del cierre'
                : 'Al aprobar',
            icon: Icons.fact_check_outlined,
            color: AppColors.receiptSurface,
            children: [
              for (final check in detail.checks)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.check,
                        size: 18,
                        color: AppColors.violet,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          check,
                          style: AppText.body(14, FontWeight.w400, height: 1.3),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
        if (detail.blockedReason != null) ...[
          const SizedBox(height: 10),
          SideNote(detail.blockedReason!, alert: true),
        ],
        const SizedBox(height: 14),
        ActionButton(
          label: approveLabel,
          confirm: askApproval,
          onPressed: detail.canApprove ? approve : null,
        ),
        Center(
          child: TextLink(
            'Devolver para corregir',
            icon: Icons.reply_outlined,
            color: AppColors.ink,
            onTap: sendBack,
          ),
        ),
      ],
    );
  }
}
