import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_routes.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/chamfer.dart';
import '../../../core/ui/cut_button.dart';
import '../../../core/ui/ficha.dart';
import '../../../core/ui/form_pieces.dart';
import '../../auth/presentation/auth_frame.dart' show FormError;
import '../application/orders_providers.dart';
import '../application/sale_draft.dart';
import '../domain/orders.dart';
import 'commission_line.dart';
import 'order_widgets.dart';
import 'qr_payment_card.dart';

/// Registrar venta, paso 2: cliente, cómo llegó, entrega y forma de pago.
class SaleCustomerScreen extends ConsumerStatefulWidget {
  const SaleCustomerScreen({super.key});

  @override
  ConsumerState<SaleCustomerScreen> createState() => _SaleCustomerScreenState();
}

class _SaleCustomerScreenState extends ConsumerState<SaleCustomerScreen> {
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _address;
  late final TextEditingController _shippingCost;

  bool _busy = false;
  String? _error;

  /// La venta quizá ya se registró: se ofrece revisar «Mis pedidos».
  bool _checkOrders = false;

  @override
  void initState() {
    super.initState();
    final draft = ref.read(saleDraftProvider);
    _name = TextEditingController(text: draft.customerName);
    _phone = TextEditingController(text: draft.customerPhone);
    _address = TextEditingController(text: draft.address);
    _shippingCost = TextEditingController(text: draft.shippingCostInput);
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    _shippingCost.dispose();
    super.dispose();
  }

  SaleDraftController get _draft => ref.read(saleDraftProvider.notifier);

  Future<void> _submit() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
      _checkOrders = false;
    });
    try {
      final sale = ref.read(saleDraftProvider).toSale();
      final order = await ref.read(ordersRepositoryProvider).create(sale);
      if (!mounted) return;
      _finish(order);
    } on ConflictException catch (e) {
      await _handleConflict(e);
    } on ValidationException catch (e) {
      _draft.renewRequestKey();
      if (e.code == 'payment_qr_unavailable') {
        ref.invalidate(salePaymentQrProvider);
      }
      _fail(e.message);
    } on NetworkException catch (e) {
      // No se sabe si llegó: se reintenta con la misma clave.
      _fail(
        '${e.message}\nPuedes reintentar: la venta no se registrará dos veces.',
      );
    } on ApiException catch (e) {
      _fail(e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Precios o stock cambiaron: se traen de nuevo para que la persona revise.
  Future<void> _handleConflict(ConflictException error) async {
    _draft.renewRequestKey();
    if (error.code == 'idempotency_conflict') {
      if (mounted) setState(() => _checkOrders = true);
      _fail(
        'Es posible que la venta ya se haya registrado. Revísalo antes de intentar otra vez.',
      );
      return;
    }
    final catalog = ref.read(catalogRepositoryProvider);
    for (final line in ref.read(saleDraftProvider).lines) {
      try {
        final fresh = await catalog.item(line.item.id);
        if (!mounted) return;
        _draft.refreshItem(fresh);
      } on ApiException {
        // Si no se puede actualizar, queda como estaba.
      }
    }
    refreshSalesData(ref);
    _fail(error.message);
  }

  void _fail(String message) {
    HapticFeedback.heavyImpact();
    if (mounted) setState(() => _error = message);
  }

  /// Deja la pestaña «Vender» lista para la siguiente y abre el pedido nuevo.
  void _finish(OrderDetail order) {
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final controller = _draft;
    refreshSalesData(ref);
    router.go(AppRoutes.sell);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      controller.reset();
      router.go(AppRoutes.order(order.summary.id));
      messenger.showSnackBar(
        SnackBar(content: Text('Venta ${order.summary.number} registrada.')),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(saleDraftProvider);
    final cart = draft.cart;
    final error = _error;
    final paymentQr = ref.watch(salePaymentQrProvider);
    final qr = paymentQr.value;
    final shipping = draft.shippingCost;
    final showQr =
        draft.paymentMethod == PaymentMethod.qr &&
        qr != null &&
        shipping != null;
    final blocked =
        draft.blockedReason(ref.watch(nowProvider)()) ??
        (draft.paymentMethod == PaymentMethod.qr && qr == null
            ? 'Elige otro método de pago'
            : null);

    return SafeArea(
      bottom: false,
      child: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
        children: [
          BackLink('Productos', onTap: () => context.go(AppRoutes.sell)),
          Text('Entrega y cobro', style: AppText.display(28, height: 1.1)),
          const SizedBox(height: 4),
          Text(
            'Paso 2 de 2',
            style: AppText.body(13, FontWeight.w500, color: AppColors.muted),
          ),
          if (cart.lines.isEmpty) ...[
            const SizedBox(height: 14),
            if (error != null) ...[
              FormError(error),
              const SizedBox(height: 14),
            ],
            CutButton(
              label: 'Elegir productos',
              onPressed: () => context.go(AppRoutes.sell),
            ),
          ] else ...[
            const SizedBox(height: 12),
            _CheckoutSection(
              label: 'Cliente',
              icon: Icons.person_outline,
              color: AppColors.alt,
              children: [
                LabeledField(
                  label: 'Nombre',
                  controller: _name,
                  enabled: !_busy,
                  textCapitalization: TextCapitalization.words,
                  inputFormatters: [LengthLimitingTextInputFormatter(80)],
                  onChanged: (v) =>
                      _draft.edit((d) => d.copyWith(customerName: v)),
                ),
                const SizedBox(height: 12),
                LabeledField(
                  label: 'WhatsApp',
                  controller: _phone,
                  mono: true,
                  enabled: !_busy,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]')),
                    LengthLimitingTextInputFormatter(15),
                  ],
                  onChanged: (v) =>
                      _draft.edit((d) => d.copyWith(customerPhone: v)),
                ),
                const SizedBox(height: 12),
                _CheckoutChoice<OrderOrigin>(
                  label: '¿Cómo llegó?',
                  options: [
                    for (final o in OrderOrigin.internalChoices) (o, o.label),
                  ],
                  selected: draft.origin,
                  onSelected: _busy
                      ? null
                      : (o) => _draft.edit((d) => d.copyWith(origin: o)),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _CheckoutSection(
              label: 'Entrega',
              icon: Icons.local_shipping_outlined,
              color: AppColors.weekSurface,
              children: [
                _CheckoutChoice<DeliveryType>(
                  label: 'Modalidad',
                  options: [for (final t in DeliveryType.values) (t, t.label)],
                  selected: draft.deliveryType,
                  onSelected: _busy
                      ? null
                      : (t) => _draft.edit((d) => d.copyWith(deliveryType: t)),
                ),
                if (draft.deliveryType.needsDestination) ...[
                  const SizedBox(height: 12),
                  LabeledField(
                    label: switch (draft.deliveryType) {
                      DeliveryType.agreedPoint => 'Lugar acordado',
                      DeliveryType.intercity => 'Destino del envío',
                      _ => 'Dirección',
                    },
                    controller: _address,
                    enabled: !_busy,
                    textCapitalization: TextCapitalization.sentences,
                    inputFormatters: [LengthLimitingTextInputFormatter(200)],
                    onChanged: (v) =>
                        _draft.edit((d) => d.copyWith(address: v)),
                  ),
                  const SizedBox(height: 12),
                  LabeledField(
                    label: 'Costo de entrega (Bs)',
                    controller: _shippingCost,
                    enabled: !_busy,
                    mono: true,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                      LengthLimitingTextInputFormatter(12),
                    ],
                    onChanged: (v) =>
                        _draft.edit((d) => d.copyWith(shippingCostInput: v)),
                  ),
                ],
                const SizedBox(height: 12),
                _DeliveryTime(draft: draft, enabled: !_busy),
              ],
            ),
            const SizedBox(height: 12),
            _CheckoutSection(
              label: 'Cobro',
              icon: Icons.payments_outlined,
              color: AppColors.receiptSurface,
              children: [
                ChoiceBlocks<PaymentMethod>(
                  wrapLabels: true,
                  iconFor: paymentIcon,
                  options: [
                    if (qr != null) (PaymentMethod.qr, PaymentMethod.qr.label),
                    (PaymentMethod.cash, PaymentMethod.cash.label),
                  ],
                  selected: draft.paymentMethod,
                  onSelected: _busy
                      ? null
                      : (m) => _draft.edit((d) => d.copyWith(paymentMethod: m)),
                ),
                const SizedBox(height: 5),
                if (qr == null)
                  Text(
                    paymentQr.isLoading
                        ? 'Cargando QR…'
                        : 'Sin QR. Puedes cobrar en efectivo.',
                  ),
                if (paymentQr.hasError)
                  TextLink(
                    'Reintentar QR',
                    onTap: () => ref.invalidate(salePaymentQrProvider),
                  ),
                if (draft.paymentMethod == PaymentMethod.cash)
                  const Text('Registra la venta al recibir el efectivo.'),
                const SizedBox(height: 8),
                if (showQr)
                  QrPaymentCard(
                    url: qr,
                    amount: draft.total,
                    phone: draft.customerPhone,
                  )
                else if (shipping != null)
                  DetailRow(
                    'Total a cobrar',
                    draft.total.format(),
                    valueStyle: AppText.display(22),
                  )
                else
                  DetailRow('Total de productos', cart.total.format()),
                if (showQr) ...[
                  const SizedBox(height: 6),
                  const Text('Sube el comprobante desde el pedido.'),
                ],
              ],
            ),
            const SizedBox(height: 10),
            CommissionLine(
              label: 'Comisión estimada',
              amount: cart.estimatedCommission,
              highlight: true,
            ),
            if (error != null) ...[
              const SizedBox(height: 10),
              FormError(error),
              if (_checkOrders)
                TextLink(
                  'Ver mis pedidos',
                  onTap: () => context.go(AppRoutes.orders),
                ),
            ],
            const SizedBox(height: 12),
            CutButton(
              label: _busy ? 'Registrando…' : (blocked ?? 'Registrar venta'),
              onPressed: blocked == null ? _submit : null,
              busy: _busy,
              icon: Icons.check_rounded,
              fontSize: 17,
            ),
          ],
        ],
      ),
    );
  }
}

class _CheckoutSection extends StatelessWidget {
  const _CheckoutSection({
    required this.label,
    required this.icon,
    required this.children,
    required this.color,
  });

  final String label;
  final IconData icon;
  final List<Widget> children;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ChamferBox(
      color: color,
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(label, icon: icon, showRule: false),
          const SizedBox(height: 7),
          ...children,
        ],
      ),
    );
  }
}

class _CheckoutChoice<T> extends StatelessWidget {
  const _CheckoutChoice({
    required this.label,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final List<(T, String)> options;
  final T? selected;
  final ValueChanged<T>? onSelected;

  @override
  Widget build(BuildContext context) {
    final onSelected = this.onSelected;
    return DropdownButtonFormField<T>(
      initialValue: options.any((option) => option.$1 == selected)
          ? selected
          : null,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        fillColor: AppColors.bg,
        border: const OutlineInputBorder(borderSide: BorderSide.none),
        enabledBorder: const OutlineInputBorder(borderSide: BorderSide.none),
      ),
      hint: const Text('Elige una opción'),
      items: [
        for (final (value, text) in options)
          DropdownMenuItem<T>(value: value, child: Text(text)),
      ],
      onChanged: onSelected == null
          ? null
          : (value) {
              if (value != null) onSelected(value);
            },
    );
  }
}

/// «Entrega acordada»: el día y la hora que se le prometieron al cliente.
class _DeliveryTime extends ConsumerWidget {
  const _DeliveryTime({required this.draft, required this.enabled});

  final SaleDraft draft;
  final bool enabled;

  static String _two(int n) => n.toString().padLeft(2, '0');

  /// La próxima hora en punto. Desde las 23:00 no queda ninguna para hoy: se
  /// proponen las 23:59 en vez de las 0:00, que ya habrían pasado.
  static TimeOfDay _suggestedTime(DateTime now, _Day? day) {
    if (now.hour == 23 && (day == null || day == _Day.today)) {
      return const TimeOfDay(hour: 23, minute: 59);
    }
    return TimeOfDay(hour: (now.hour + 1) % 24, minute: 0);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(nowProvider)();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final date = draft.deliveryDate;
    final time = draft.deliveryTime;
    final controller = ref.read(saleDraftProvider.notifier);

    final selected = date == null
        ? null
        : (DateUtils.isSameDay(date, today)
              ? _Day.today
              : (DateUtils.isSameDay(date, tomorrow)
                    ? _Day.tomorrow
                    : _Day.other));

    Future<void> pickDay(_Day day) async {
      if (!enabled) return;
      if (day != _Day.other) {
        controller.edit(
          (d) => d.copyWith(deliveryDate: day == _Day.today ? today : tomorrow),
        );
        return;
      }
      // Sin esto, al cerrar el selector vuelve a abrirse el teclado.
      FocusManager.instance.primaryFocus?.unfocus();
      final picked = await showDatePicker(
        context: context,
        initialDate: date == null || date.isBefore(today) ? today : date,
        firstDate: today,
        lastDate: today.add(const Duration(days: 90)),
        helpText: 'Día de entrega',
      );
      if (picked != null) {
        controller.edit((d) => d.copyWith(deliveryDate: picked));
      }
    }

    Future<void> pickTime() async {
      FocusManager.instance.primaryFocus?.unfocus();
      final picked = await showTimePicker(
        context: context,
        initialTime: time ?? _suggestedTime(now, selected),
        helpText: 'Hora de entrega',
      );
      if (picked != null) {
        controller.edit((d) => d.copyWith(deliveryTime: picked));
      }
    }

    final timeText = time == null
        ? 'Elegir hora'
        : '${_two(time.hour)}:${_two(time.minute)}';

    return Labeled(
      'Día y hora',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ChoiceBlocks<_Day>(
            options: [
              (_Day.today, 'Hoy'),
              (_Day.tomorrow, 'Mañana'),
              (
                _Day.other,
                selected == _Day.other
                    ? '${_two(date!.day)}/${_two(date.month)}'
                    : 'Otro día',
              ),
            ],
            selected: selected,
            wrapLabels: true,
            onSelected: enabled ? pickDay : null,
          ),
          const SizedBox(height: 8),
          PickerField(
            value: timeText,
            placeholder: time == null,
            icon: Icons.schedule,
            semanticLabel: 'Hora de entrega: $timeText. Cambiar',
            onTap: enabled ? pickTime : null,
          ),
        ],
      ),
    );
  }
}

enum _Day { today, tomorrow, other }
