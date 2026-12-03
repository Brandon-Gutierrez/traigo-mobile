import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:traigo/app/router.dart';
import 'package:traigo/core/media/photo_picker.dart';
import 'package:traigo/features/orders/application/orders_providers.dart';
import 'package:traigo/features/orders/domain/orders.dart';

import '../../fixtures/sales_samples.dart';
import '../../support/sales_helpers.dart';
import '../../support/test_app.dart';

void main() {
  late FakePhotoPicker picker;

  setUp(() {
    picker = FakePhotoPicker(
      file: const UploadFile(path: '/no/existe/foto.jpg', filename: 'foto.jpg'),
    );
  });

  Future<void> openOrders(WidgetTester tester, {String code = 'ALI-04'}) async {
    await openTab(
      tester,
      code,
      null,
      height: 1500,
      overrides: [photoPickerProvider.overrideWithValue(picker)],
    );
    await scrollAndTap(tester, find.text('Ver todas'));
  }

  Future<void> openOrder(WidgetTester tester, String customer) async {
    await openOrders(tester);
    await scrollAndTap(tester, find.text(customer));
  }

  testWidgets(
    'un pedido pendiente mantiene el QR y permite adjuntar el comprobante',
    (tester) async {
      final order = OrderDetail.fromJson({
        ...orderDetailJson,
        'status': 'pending_payment',
        'payment_qr_url': 'https://store.example/qr.png',
        'payment': {'method': 'qr', 'status': 'pending'},
      });
      await openTab(
        tester,
        'ALI-04',
        null,
        overrides: [orderDetailProvider.overrideWith((ref, id) async => order)],
      );
      containerOf(tester)
          .read(routerProvider)
          .go(AppRoutes.order(order.summary.id));
      await tester.pumpAndSettle();

      await scrollUntil(tester, find.text('QR de Traigo'));
      expect(find.text('Compartir por WhatsApp'), findsOneWidget);
      await scrollAndTap(tester, find.text('Ya pagó'));
      expect(find.text('Tomar foto'), findsOneWidget);
      expect(find.text('Elegir de la galería'), findsOneWidget);
    },
  );

  testWidgets('«Mis pedidos» muestra solo los míos con su fecha y estado', (
    tester,
  ) async {
    await openOrders(tester);

    expect(find.text('Comisión del mes'), findsOneWidget);
    expect(find.text('N-1046  11:09'), findsOneWidget);
    expect(find.text('N-1040  Ayer'), findsOneWidget);
    expect(find.text('N-1038  1 dic'), findsOneWidget);
    expect(find.textContaining('N-1043'), findsNothing, reason: 'es de Kim');
    expect(find.text('Comprobante en revisión'), findsOneWidget);
    expect(find.text('Cancelado'), findsOneWidget);
  });

  testWidgets('las pestañas filtran por estado', (tester) async {
    await openOrders(tester);

    await scrollAndTap(tester, find.text('En revisión'));
    expect(find.textContaining('N-104'), findsOneWidget);

    await scrollAndTap(tester, find.text('Por pagar'));
    expect(find.text('No tienes pedidos en «Por pagar».'), findsOneWidget);
  });

  testWidgets('el detalle muestra avance, productos, pago y comisión', (
    tester,
  ) async {
    await openOrder(tester, 'Mariela Quispe');

    expect(find.text('N-1046 · Hoy 11:09'), findsOneWidget);
    expect(findTextContaining('2 × Bs 87 · minorista'), findsOneWidget);
    expect(find.text('comprobante-qr.jpg'), findsOneWidget);
    expect(find.text('Subido Hoy 11:25'), findsOneWidget);
    expect(find.text('Al cobrar'), findsOneWidget);
    expect(find.text('Por definir'), findsOneWidget);
    await scrollAndTap(tester, find.text('Avance del pedido'));
    expect(find.text('Registrado'), findsOneWidget);
    expect(find.text('Pago confirmado'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cambiar el comprobante: elegir, revisar y enviar', (
    tester,
  ) async {
    await openOrder(tester, 'Mariela Quispe');

    await scrollAndTap(tester, find.text('Cambiar'));
    await tester.tap(find.text('Elegir de la galería'));
    await tester.pumpAndSettle();

    expect(picker.sources, [PhotoSource.gallery]);
    expect(find.text('Enviar comprobante'), findsOneWidget);
    await tester.enterText(field('Referencia (opcional)'), '0045-7710');
    await tester.tap(find.text('Enviar'));
    await tester.pumpAndSettle();

    expect(
      find.text('Comprobante enviado. Miguel lo va a revisar.'),
      findsOneWidget,
    );
    expect(find.text('foto.jpg'), findsOneWidget);
    expect(find.text('0045-7710'), findsOneWidget);
  });

  testWidgets('si se arrepiente de la foto, no cambia nada', (tester) async {
    picker.file = null;
    await openOrder(tester, 'Mariela Quispe');

    await scrollAndTap(tester, find.text('Cambiar'));
    await tester.tap(find.text('Tomar foto'));
    await tester.pumpAndSettle();

    expect(picker.sources, [PhotoSource.camera]);
    expect(find.text('Enviar comprobante'), findsNothing);
    expect(find.text('comprobante-qr.jpg'), findsOneWidget);
  });

  testWidgets('sin permiso para la cámara lo explica', (tester) async {
    picker.error = PlatformException(code: 'camera_access_denied');
    await openOrder(tester, 'Mariela Quispe');

    await scrollAndTap(tester, find.text('Cambiar'));
    await tester.tap(find.text('Tomar foto'));
    await tester.pumpAndSettle();

    expect(
      find.text('No se pudo abrir la cámara. Revisa los permisos de la app.'),
      findsOneWidget,
    );
  });

  testWidgets('cancelar pide confirmación y devuelve el stock', (tester) async {
    await openOrder(tester, 'Mariela Quispe');

    await scrollAndTap(tester, find.text('Cancelar pedido'));
    await tester.tap(find.text('Volver'));
    await tester.pumpAndSettle();
    expect(find.text('Comprobante en revisión'), findsOneWidget);

    await scrollAndTap(tester, find.text('Cancelar pedido'));
    await tester.tap(find.widgetWithText(TextButton, 'Cancelar pedido'));
    await tester.pumpAndSettle();

    expect(find.text('Pedido N-1046 cancelado.'), findsOneWidget);
    expect(find.text('Cancelado'), findsOneWidget);
    expect(find.text('Cancelar pedido'), findsNothing);
    expect(find.text('Avance del pedido'), findsNothing);

    await tapTab(tester, 'Catálogo');
    await search(tester, '8107');
    expect(find.text('Disponible 47'), findsOneWidget);
  });

  testWidgets('un pedido en efectivo no pide comprobante', (tester) async {
    await openOrder(tester, 'Rosa Mamani');

    expect(find.text('Subir comprobante'), findsNothing);
    expect(find.text('Cancelar pedido'), findsNothing);
    expect(
      find.text('Jimena confirma el efectivo al cerrar caja.'),
      findsOneWidget,
    );
    await scrollAndTap(tester, find.text('Avance del pedido'));
    expect(find.text('Pagado en efectivo'), findsOneWidget);
  });

  testWidgets('desde el Inicio se abre una venta de hoy', (tester) async {
    await openTab(tester, 'ALI-04', null, height: 1500);

    await scrollAndTap(tester, find.text('Valeria Paz'));

    expect(find.text('N-1045 · Hoy 10:41'), findsOneWidget);
  });

  testWidgets('almacén puede entrar a sus pedidos y registrar ventas', (
    tester,
  ) async {
    await openTab(tester, 'ISA-03', null);
    final router = containerOf(tester).read(routerProvider);

    for (final route in [
      AppRoutes.orders,
      AppRoutes.order('1046'),
      AppRoutes.sellCustomer,
    ]) {
      router.go(route);
      await tester.pumpAndSettle();
      expect(
        router.routerDelegate.currentConfiguration.uri.path,
        route,
        reason: route,
      );
    }
    router.go(AppRoutes.product('p-8107'));
    await tester.pumpAndSettle();
    expect(find.text('8107 · Tomatodos'), findsOneWidget);
  });
}
