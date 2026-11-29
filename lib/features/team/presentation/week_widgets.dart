/// Textos y piezas que comparten «Mi semana», «Evidencia» y sus detalles.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/chamfer.dart';
import '../../../core/ui/ficha.dart';
import '../domain/bonus.dart';
import '../domain/kpi.dart';
import '../domain/my_week.dart';

/// `22`, `99,6`.
String kpiNumber(double value) => value == value.roundToDouble()
    ? value.toStringAsFixed(0)
    : value.toStringAsFixed(1).replaceFirst('.', ',');

/// «22 / 27», «99,6 / 99 %» y «— / 27» si Jime todavía no carga el valor.
String kpiProgress(WeekIndicator item) {
  final actual = item.indicator.actual;
  final suffix = item.unit == KpiUnit.percent ? ' %' : '';
  return '${actual == null ? '—' : kpiNumber(actual)} / '
      '${kpiNumber(item.indicator.target)}$suffix';
}

/// `30/11`.
String dayMonth(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}';

(MarkKind, String) complianceMark(Compliance compliance) =>
    switch (compliance) {
      Compliance.passes => (MarkKind.ok, 'Cumple'),
      Compliance.fails => (MarkKind.bad, 'No cumple'),
      Compliance.pending => (MarkKind.pending, 'Pendiente'),
    };

/// El estado de la evidencia de un indicador, dicho como en el diseño.
(MarkKind, String) evidenceMark(WeekIndicator item) {
  final status = item.indicator.evidence;
  return switch (status) {
    EvidenceStatus.missing => (MarkKind.pending, 'Sin evidencia'),
    EvidenceStatus.validated => (MarkKind.ok, 'Validada por Jime'),
    EvidenceStatus.observed => (MarkKind.bad, 'Observada por Jime'),
    EvidenceStatus.inReview => (
      MarkKind.pending,
      '${_countInReview(item)} · En revisión',
    ),
  };
}

/// «3 enlaces», «1 foto» o, si hay de varios tipos, «2 evidencias».
String _countInReview(WeekIndicator item) {
  final sent = item.evidence
      .where((e) => e.status == EvidenceStatus.inReview)
      .toList();
  final count = sent.isEmpty ? 1 : sent.length;
  final kinds = {for (final e in sent) e.kind};
  final (one, many) = switch (kinds.length == 1 ? kinds.single : null) {
    EvidenceKind.photo => ('foto', 'fotos'),
    EvidenceKind.link => ('enlace', 'enlaces'),
    EvidenceKind.order => ('pedido', 'pedidos'),
    null => ('evidencia', 'evidencias'),
  };
  return '$count ${count == 1 ? one : many}';
}

/// Cómo se nombra una evidencia enviada: el archivo, el enlace o el pedido.
String evidenceTitle(Evidence e) => switch (e.kind) {
  EvidenceKind.photo => e.url == null ? 'Foto' : attachmentName(e.url!),
  EvidenceKind.link =>
    e.url?.replaceFirst(RegExp(r'^https?://'), '') ?? 'Enlace',
  EvidenceKind.order => 'Pedido ${e.orderNumber ?? ''}'.trim(),
};

(MarkKind, String) evidenceStatusMark(EvidenceStatus status) =>
    switch (status) {
      EvidenceStatus.validated => (MarkKind.ok, 'Validada'),
      EvidenceStatus.observed => (MarkKind.bad, 'Observada'),
      EvidenceStatus.inReview ||
      EvidenceStatus.missing => (MarkKind.pending, 'En revisión'),
    };

MarkKind deliverableMark(DeliverableStatus status) => switch (status) {
  DeliverableStatus.onTime => MarkKind.ok,
  DeliverableStatus.late || DeliverableStatus.notValidated => MarkKind.bad,
  DeliverableStatus.pending || DeliverableStatus.inReview => MarkKind.pending,
};

/// Una fila que abre su detalle: texto a la izquierda y flecha a la derecha.
class OpenRow extends StatelessWidget {
  const OpenRow({super.key, required this.onTap, required this.children});

  final VoidCallback onTap;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.rule, width: 2)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: children,
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right, color: AppColors.muted),
          ],
        ),
      ),
    );
  }
}

/// Una entrega de Sistemas en una lista.
class DeliverableRow extends StatelessWidget {
  const DeliverableRow(this.deliverable, {super.key, required this.onTap});

  final Deliverable deliverable;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OpenRow(
      onTap: onTap,
      children: [
        Text(
          deliverable.title,
          style: AppText.body(14.5, FontWeight.w600, height: 1.2),
        ),
        const SizedBox(height: 2),
        Text(
          'VENCE ${dayMonth(deliverable.dueOn)}',
          style: AppText.mono(11.5, color: AppColors.muted),
        ),
        const SizedBox(height: 3),
        StatusMark(
          deliverableMark(deliverable.status),
          deliverable.status.label,
        ),
      ],
    );
  }
}

/// Aviso con una barra a la izquierda: rojo para lo que Jime observó.
class SideNote extends StatelessWidget {
  const SideNote(this.text, {super.key, this.alert = false});

  final String text;
  final bool alert;

  @override
  Widget build(BuildContext context) {
    final color = alert ? AppColors.alert : AppColors.ink;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.alt,
        border: Border(left: BorderSide(color: color, width: 6)),
      ),
      child: Text(
        text,
        style: AppText.body(14, FontWeight.w600, color: color, height: 1.3),
      ),
    );
  }
}

/// La imagen de [url]: de internet o, en la demo, del archivo del celular.
ImageProvider? attachmentImage(String url) {
  if (url.startsWith('http')) {
    final path = Uri.tryParse(url)?.path.toLowerCase() ?? '';
    const extensions = ['.jpg', '.jpeg', '.png'];
    return extensions.any(path.endsWith) ? NetworkImage(url) : null;
  }
  final file = File(url);
  return file.existsSync() ? FileImage(file) : null;
}

/// El nombre del archivo al final de una dirección. De una de internet se toma
/// solo la ruta: los enlaces firmados traen datos después del «?».
String attachmentName(String url) {
  if (url.startsWith('http')) {
    final segments = Uri.tryParse(url)?.pathSegments.where((s) => s.isNotEmpty);
    return segments?.lastOrNull ?? url;
  }
  final segments = url.split(RegExp(r'[/\\]')).where((s) => s.isNotEmpty);
  return segments.isEmpty ? url : Uri.decodeComponent(segments.last);
}

IconData evidenceIcon(EvidenceKind kind) => switch (kind) {
  EvidenceKind.photo => Icons.image_outlined,
  EvidenceKind.link => Icons.link,
  EvidenceKind.order => Icons.receipt_long_outlined,
};

/// Un adjunto ya enviado: una foto, un enlace o un pedido.
class AttachmentRow extends StatelessWidget {
  const AttachmentRow({
    super.key,
    required this.kind,
    required this.title,
    this.url,
    this.children = const [],
  });

  final EvidenceKind kind;
  final String title;
  final String? url;

  /// Fecha, estado y notas, debajo del título.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final url = this.url;
    final link = kind == EvidenceKind.link && url != null
        ? Uri.tryParse(url)
        : null;
    final canOpen =
        link != null &&
        link.host.isNotEmpty &&
        (link.scheme == 'https' || link.scheme == 'http');
    final image = kind == EvidenceKind.photo && url != null
        ? attachmentImage(url)
        : null;
    final icon = Icon(evidenceIcon(kind), color: AppColors.ink);

    Widget thumbnail = ChamferBox(
      color: AppColors.alt,
      padding: EdgeInsets.zero,
      cut: 10,
      child: SizedBox.square(
        dimension: 48,
        child: image == null
            ? icon
            : Image(
                image: image,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => icon,
              ),
      ),
    );
    if (image != null) {
      thumbnail = Semantics(
        button: true,
        label: 'Ver la foto $title',
        excludeSemantics: true,
        child: InkWell(
          onTap: () => _showPhoto(context, image),
          child: thumbnail,
        ),
      );
    }
    if (canOpen) {
      thumbnail = Tooltip(
        message: 'Abrir enlace',
        child: InkWell(onTap: () => _open(context, link), child: thumbnail),
      );
    }

    final titleText = Text(
      title,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: AppText.body(
        14.5,
        FontWeight.w600,
        height: 1.2,
        color: canOpen ? AppColors.violet : AppColors.ink,
      ),
    );

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.rule, width: 2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          thumbnail,
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (canOpen)
                  InkWell(onTap: () => _open(context, link), child: titleText)
                else
                  titleText,
                ...children,
              ],
            ),
          ),
          if (kind == EvidenceKind.link && url != null)
            IconButton(
              tooltip: 'Copiar enlace',
              icon: const Icon(Icons.copy, size: 20, color: AppColors.violet),
              onPressed: () => _copy(context, url),
            ),
        ],
      ),
    );
  }

  Future<void> _open(BuildContext context, Uri link) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (await launchUrl(link, mode: LaunchMode.externalApplication)) return;
    } on PlatformException {
      // Se conserva la opción de copiar si el dispositivo no abre el enlace.
    }
    if (!context.mounted) return;
    messenger.showSnackBar(
      const SnackBar(content: Text('No se pudo abrir el enlace.')),
    );
  }

  Future<void> _copy(BuildContext context, String url) async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: url));
    messenger.showSnackBar(const SnackBar(content: Text('Enlace copiado.')));
  }

  static void _showPhoto(BuildContext context, ImageProvider image) {
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: InteractiveViewer(child: Image(image: image)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cerrar'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pasos que sigue una evidencia después de adjuntarla.
class ReviewSteps extends StatelessWidget {
  const ReviewSteps({super.key});

  static const _steps = [
    (Icons.send_outlined, 'Envío'),
    (Icons.rate_review_outlined, 'Revisión de Jime'),
    (Icons.fact_check_outlined, 'Validada u observada'),
  ];

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Envías, Jime revisa y queda validada u observada',
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (index, (icon, label)) in _steps.indexed) ...[
            if (index > 0)
              const Padding(
                padding: EdgeInsets.only(top: 2),
                child: Icon(
                  Icons.chevron_right,
                  size: 15,
                  color: AppColors.muted,
                ),
              ),
            Expanded(
              child: Column(
                children: [
                  Icon(icon, size: 19, color: AppColors.violet),
                  const SizedBox(height: 4),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: AppText.body(
                      12,
                      FontWeight.w500,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
