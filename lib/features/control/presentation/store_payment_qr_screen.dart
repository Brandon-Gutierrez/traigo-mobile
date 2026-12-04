import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../app/app_routes.dart';
import '../../../core/network/upload_file.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/async_page.dart';
import '../../../core/ui/dialogs.dart';
import '../../../core/ui/error_panel.dart';
import '../../../core/ui/ficha.dart';
import '../../../core/ui/form_pieces.dart';
import '../../../core/ui/photo_field.dart';
import '../../auth/application/session_controller.dart';
import '../../team/presentation/week_widgets.dart' show WeekSection;
import '../application/control_providers.dart';

class StorePaymentQrScreen extends StatelessWidget {
  const StorePaymentQrScreen({super.key});

  @override
  Widget build(BuildContext context) => AsyncPage(
    provider: storePaymentQrProvider,
    header: [
      BackLink('Más', onTap: () => context.go(AppRoutes.more)),
      const PageTitle('QR de cobros', subtitle: 'Tienda en línea'),
      const SizedBox(height: 12),
    ],
    builder: (context, ref, url) => [
      _QrSettings(url: url, key: ValueKey(ref.watch(sessionMemberIdProvider))),
    ],
  );
}

class _QrSettings extends ConsumerStatefulWidget {
  const _QrSettings({required this.url, super.key});

  final String? url;

  @override
  ConsumerState<_QrSettings> createState() => _QrSettingsState();
}

class _QrSettingsState extends ConsumerState<_QrSettings> {
  UploadFile? _photo;
  String? _requestKey;
  bool _busy = false;
  String? _error;

  Future<void> _change({required bool remove}) async {
    final photo = _photo;
    final requestKey = _requestKey;
    if (_busy || (!remove && (photo == null || requestKey == null))) return;
    final repository = ref.read(adminRepositoryProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (remove) {
        await repository.removeStorePaymentQr();
      } else {
        await repository.uploadStorePaymentQr(photo!, requestKey: requestKey!);
      }
      if (!mounted) return;
      setState(() {
        _photo = null;
        _requestKey = null;
      });
      container
        ..invalidate(storePaymentQrProvider)
        ..invalidate(salePaymentQrProvider)
        ..invalidate(auditProvider);
      messenger.showSnackBar(
        SnackBar(content: Text(remove ? 'QR retirado.' : 'QR publicado.')),
      );
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final url = widget.url;
    final isDemo = ref.watch(appConfigProvider).isDemo;
    final ImageProvider? preview = url == null
        ? null
        : isDemo && url.startsWith('file:')
        ? FileImage(File.fromUri(Uri.parse(url)))
        : NetworkImage(url);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WeekSection(
          title: 'QR publicado',
          icon: Icons.qr_code,
          color: preview == null
              ? AppColors.receiptSurface
              : AppColors.commissionSurface,
          children: [
            if (preview == null)
              const IconStatus(
                MarkKind.pending,
                'La tienda no recibe pedidos en línea.',
              )
            else ...[
              const IconStatus(MarkKind.ok, 'Disponible para cobrar'),
              const SizedBox(height: 8),
              Center(
                child: ColoredBox(
                  color: AppColors.bg,
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Image(
                      image: preview,
                      width: 176,
                      height: 176,
                      fit: BoxFit.contain,
                      semanticLabel: 'QR publicado de Traigo',
                      errorBuilder: (_, _, _) =>
                          const Text('No se pudo cargar el QR.'),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        WeekSection(
          title: url == null ? 'Subir un QR' : 'Cambiar el QR',
          icon: Icons.upload_outlined,
          color: AppColors.weekSurface,
          children: [
            Text(
              'Usa el QR de la cuenta de Traigo. Máximo 2 MB.',
              style: AppText.body(13, FontWeight.w500, color: AppColors.muted),
            ),
            const SizedBox(height: 8),
            PhotoField(
              file: _photo,
              enabled: !_busy,
              maxBytes: 2 * 1024 * 1024,
              onChanged: (photo) => setState(() {
                _photo = photo;
                _requestKey = photo == null ? null : const Uuid().v4();
                _error = null;
              }),
            ),
            if (_error case final error?) ...[
              const SizedBox(height: 8),
              ErrorNotice(error),
            ],
            const SizedBox(height: 10),
            ActionButton(
              label: 'Publicar QR',
              icon: Icons.check,
              confirm: () => confirmAction(
                context,
                title: '¿Publicar este QR?',
                body: 'Se usará para cobrar en la tienda en línea y en las ventas del equipo.',
                action: 'Publicar',
              ),
              onPressed: _photo == null || _busy
                  ? null
                  : () => _change(remove: false),
            ),
          ],
        ),
        if (url != null) ...[
          const SizedBox(height: 12),
          ActionButton(
            label: 'Retirar QR',
            icon: Icons.delete_outline,
            color: AppColors.alert,
            confirm: () => confirmAction(
              context,
              title: '¿Retirar el QR?',
              body: 'La tienda dejará de recibir pedidos en línea. En la app seguirá disponible el efectivo.',
              action: 'Retirar',
              destructive: true,
            ),
            onPressed: _busy ? null : () => _change(remove: true),
          ),
        ],
      ],
    );
  }
}
