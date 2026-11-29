import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/money/money.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/chamfer.dart';
import '../../../core/ui/ficha.dart';

class QrPaymentCard extends StatelessWidget {
  const QrPaymentCard({
    super.key,
    required this.url,
    required this.amount,
    this.phone,
    this.orderNumber,
  });

  final String url;
  final Money amount;
  final String? phone;
  final String? orderNumber;

  String? get _recipient {
    final raw = phone?.trim() ?? '';
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (raw.startsWith('+') && digits.length >= 8 && digits.length <= 15) {
      return digits;
    }
    if (digits.length == 8) return '591$digits';
    if (digits.length == 11 && digits.startsWith('591')) return digits;
    return null;
  }

  Future<void> _whatsApp(BuildContext context, String recipient) async {
    final order = orderNumber == null ? 'tu compra' : 'el pedido $orderNumber';
    final text =
        'Hola, para pagar $order en Traigo escanea este QR y transfiere '
        '${amount.format()}.\n$url';
    final link = Uri.https('wa.me', '/$recipient', {'text': text});
    try {
      if (await launchUrl(link, mode: LaunchMode.externalApplication)) return;
    } on PlatformException {
      // El dispositivo puede no disponer de una app que abra el enlace.
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('No se pudo abrir WhatsApp.')));
  }

  @override
  Widget build(BuildContext context) {
    final recipient = _recipient;
    return ChamferBox(
      color: AppColors.receiptSurface,
      accent: AppColors.sky,
      padding: const EdgeInsets.fromLTRB(13, 8, 13, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader(
            'QR de Traigo',
            icon: Icons.qr_code,
            showRule: false,
          ),
          LeaderRow(
            'Total a cobrar',
            amount.format(),
            valueStyle: AppText.display(24, weight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Center(
            child: ColoredBox(
              color: AppColors.bg,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Image.network(
                  url,
                  width: 200,
                  height: 200,
                  fit: BoxFit.contain,
                  semanticLabel: 'QR de pago de Traigo',
                  errorBuilder: (_, _, _) =>
                      const Text('No se pudo cargar el QR.'),
                ),
              ),
            ),
          ),
          if (recipient != null)
            TextLink(
              'Preparar mensaje en WhatsApp',
              icon: Icons.open_in_new,
              onTap: () => _whatsApp(context, recipient),
            ),
        ],
      ),
    );
  }
}
