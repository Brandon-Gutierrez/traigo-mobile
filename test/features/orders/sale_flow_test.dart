import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:traigo/core/demo/demo_backend.dart';
import 'package:traigo/core/network/api_exception.dart';
import 'package:traigo/core/providers.dart';
import 'package:traigo/core/network/paged_result.dart';
import 'package:traigo/features/orders/application/sale_draft.dart';
import 'package:traigo/features/orders/domain/orders.dart';

import '../../support/sales_helpers.dart';
import '../../support/test_app.dart';

/// Repositorio de pedidos que falla al registrar las primeras veces.
class FailingOrdersRepository implements OrdersRepository {
  FailingOrdersRepository(this.failures);

  final List<ApiException> failures;
  final DemoBackend backend = DemoBackend()..login('ALI-04', '1234');
  final List<NewSale> sent = [];

  @override
  Future<OrderDetail> create(NewSale sale) async {
    sent.add(sale);
    if (failures.isNotEmpty) throw failures.removeAt(0);
    return backend.sales.create(backend.requireMember(), sale);
  }

  @override
  Future<OrderDetail> detail(String id) async =>
      backend.sales.order(backend.requireMember(), id);

  @override
  Future<PagedResult<OrderSummary>> list({
    OrderFilter filter = OrderFilter.all,
    int page = 1,
  }) async =>
      backend.sales.orders(backend.requireMember(), filter: filter, page: page);

  @override
  Future<OrderDetail> cancel(String id, {String? reason}) =>
      throw UnimplementedError();

  @override
  Future<OrderDetail> uploadProof(
    String id, {
    required UploadFile file,
    required String clientUuid,
    String? reference,
  }) => throw UnimplementedError();
}

void main() {
  /// Agrega un producto desde «Agregar producto», buscándolo por código.
  Future<void> pickProduct(
    WidgetTester tester,
    String code,
    String name,
  ) async {
    await search(tester, code);
    await scrollAndTap(tester, find.text(name));
  }

  /// Escribe la cantidad de la línea [code].
  Future<void> typeQuantity(
    WidgetTester tester,
    String code,
    int current,
    int quantity,
  ) async {
    await scrollAndTap(
      tester,
      find.descendant(
        of: find.byKey(ValueKey('sale-line-$code')),
        matching: find.text('$current'),
      ),
    );
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      '$quantity',
    );
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
  }

  Future<void> choose<T>(WidgetTester tester, String label) async {
    await scrollAndTap(tester, find.byType(DropdownButtonFormField<T>));
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  /// Deja el paso 2 completo con una venta de 1 Tomatodos de Messi.
  Future<void> fillCustomer(WidgetTester tester) async {
    await tester.enterText(field('Nombre'), 'Mariela Quispe');
    await tester.enterText(field('WhatsApp'), '71234567');
    await choose<OrderOrigin>(tester, 'Presencial');
    await chooseDelivery(tester);
    await scrollAndTap(tester, find.text('Efectivo'));
  }

  testWidgets('una venta completa: precio por mayor, cliente y pedido nuevo', (
    tester,
  ) async {
    await openTab(
      tester,
      'KIM-05',
      'Vender',
      height: 1500,
      overrides: [
        salePaymentQrProvider.overrideWith(
          (_) async => 'https://store.example/qr.png',
        ),
      ],
    );
    expect(find.text('Agrega productos'), findsOneWidget);

    await scrollAndTap(tester, find.text('Elegir productos'));
    await pickProduct(tester, '8107', 'Tomatodos de Messi');

    expect(findTextContaining('Bs 87 c/u'), findsOneWidget);
    expect(find.text('Faltan 23 u. para precio por mayor'), findsOneWidget);

    await typeQuantity(tester, '8107', 1, 24);
    expect(findTextContaining('Bs 82 c/u · Por mayor'), findsOneWidget);

    await scrollAndTap(tester, find.text('Agregar producto'));
    await pickProduct(tester, 'FSYB-1109W', 'Maceta tipo cemento pequeño');
    await typeQuantity(tester, 'FSYB-1109W', 1, 10);

    expect(find.text('Faltan 14 u. para precio por mayor'), findsOneWidget);
    expect(find.text('Bs 1.968'), findsWidgets);
    expect(find.text('Bs 2.268'), findsOneWidget);

    await scrollAndTap(tester, find.text('Continuar'));
    expect(find.text('Entrega y cobro'), findsOneWidget);
    expect(find.text('Escribe el nombre del cliente'), findsOneWidget);

    await tester.enterText(field('Nombre'), 'Comercio El Hogar');
    await tester.pump();
    expect(find.text('Escribe su WhatsApp'), findsOneWidget);
    await tester.enterText(field('WhatsApp'), '71234567');
    await tester.pump();
    expect(find.text('Elige cómo llegó'), findsOneWidget);
    await choose<OrderOrigin>(tester, 'Mayorista');
    expect(find.text('Elige el día de entrega'), findsOneWidget);
    await scrollAndTap(tester, find.text('Mañana'));
    expect(find.text('Elige la hora de entrega'), findsOneWidget);
    await chooseDelivery(tester);
    await scrollAndTap(tester, find.text('QR'));
    expect(find.text('QR de Traigo'), findsOneWidget);
    expect(find.text('Compartir por WhatsApp'), findsOneWidget);
    expect(find.text('Bs 2.268'), findsOneWidget);
    await scrollAndTap(tester, find.text('Registrar venta'));

    // Abre el pedido nuevo.
    expect(find.textContaining('N-1047 · Hoy'), findsOneWidget);
    expect(findTextContaining('Mañana '), findsOneWidget);
    expect(find.text('Venta N-1047 registrada.'), findsOneWidget);
    expect(find.text('Por pagar'), findsOneWidget);
    expect(find.text('Subir comprobante'), findsOneWidget);

    // «Vender» queda lista para la siguiente venta.
    await tapTab(tester, 'Vender');
    expect(find.text('Elegir productos'), findsOneWidget);

    // El stock quedó reservado.
    await tapTab(tester, 'Catálogo');
    await search(tester, '8107');
    expect(find.text('Disponible 21'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'sin QR ofrece efectivo y solo cobra entrega en las modalidades acordadas',
    (tester) async {
      await openTab(tester, 'ALI-04', 'Vender', height: 1500);
      await scrollAndTap(tester, find.text('Elegir productos'));
      await pickProduct(tester, '8107', 'Tomatodos de Messi');
      await scrollAndTap(tester, findTextContaining('Continuar'));
      await fillCustomer(tester);

      expect(find.text('QR'), findsNothing);
      expect(find.text('Sin QR. Puedes cobrar en efectivo.'), findsOneWidget);
      expect(field('Costo de entrega (Bs)'), findsNothing);
      await choose<DeliveryType>(tester, 'Delivery local');
      expect(find.text('Escribe la dirección o destino'), findsOneWidget);
      await tester.enterText(field('Dirección'), 'Av. Blanco Galindo km 4');
      await tester.pump();
      expect(find.text('Ingresa el costo de entrega'), findsOneWidget);
      await tester.enterText(field('Costo de entrega (Bs)'), '15,50');
      await tester.pump();

      expect(
        find.text('Registra la venta al recibir el efectivo.'),
        findsOneWidget,
      );
      expect(find.text('Bs 102,50'), findsOneWidget);

      await choose<DeliveryType>(tester, 'Otra ciudad');
      expect(field('Destino del envío'), findsOneWidget);
      expect(field('Costo de entrega (Bs)'), findsOneWidget);
      await choose<DeliveryType>(tester, 'Punto acordado');
      expect(field('Lugar acordado'), findsOneWidget);
      expect(field('Costo de entrega (Bs)'), findsOneWidget);
      await choose<DeliveryType>(tester, 'En tienda');
      expect(field('Costo de entrega (Bs)'), findsNothing);
      expect(find.text('Bs 87'), findsOneWidget);
    },
  );

  testWidgets('lo escrito se conserva al ir a otra pestaña y volver', (
    tester,
  ) async {
    await openTab(tester, 'ALI-04', 'Vender', height: 1500);
    await scrollAndTap(tester, find.text('Elegir productos'));
    await pickProduct(tester, '8107', 'Tomatodos de Messi');
    await scrollAndTap(tester, findTextContaining('Continuar'));
    await tester.enterText(field('Nombre'), 'Valeria Paz');

    await tapTab(tester, 'Catálogo');
    await tapTab(tester, 'Vender');

    expect(find.text('Valeria Paz'), findsOneWidget);
  });

  testWidgets('quitar el único producto vuelve al comienzo', (tester) async {
    await openTab(tester, 'ALI-04', 'Vender', height: 1500);
    await scrollAndTap(tester, find.text('Elegir productos'));
    await pickProduct(tester, '8107', 'Tomatodos de Messi');

    await scrollAndTap(tester, find.byTooltip('Quitar Tomatodos de Messi'));

    expect(find.text('Elegir productos'), findsOneWidget);
  });

  testWidgets('si se corta internet, reintentar usa la misma clave', (
    tester,
  ) async {
    final repo = FailingOrdersRepository([const NetworkException()]);
    await openTab(
      tester,
      'ALI-04',
      'Vender',
      height: 1500,
      overrides: [ordersRepositoryProvider.overrideWithValue(repo)],
    );
    await scrollAndTap(tester, find.text('Elegir productos'));
    await pickProduct(tester, '8107', 'Tomatodos de Messi');
    await scrollAndTap(tester, findTextContaining('Continuar'));
    await fillCustomer(tester);

    await scrollAndTap(tester, find.text('Registrar venta'));
    expect(
      find.textContaining('la venta no se registrará dos veces'),
      findsOneWidget,
    );

    await scrollAndTap(tester, find.text('Registrar venta'));

    expect(repo.sent.map((s) => s.clientUuid).toSet(), hasLength(1));
    expect(find.textContaining('N-1047'), findsWidgets);
  });

  testWidgets(
    'si el precio cambió, avisa, y el siguiente envío es otra petición',
    (tester) async {
      final repo = FailingOrdersRepository([
        const ConflictException(
          code: 'price_changed',
          message: 'Los precios cambiaron. Revisa el total antes de registrar.',
        ),
      ]);
      await openTab(
        tester,
        'ALI-04',
        'Vender',
        height: 1500,
        overrides: [ordersRepositoryProvider.overrideWithValue(repo)],
      );
      await scrollAndTap(tester, find.text('Elegir productos'));
      await pickProduct(tester, '8107', 'Tomatodos de Messi');
      await scrollAndTap(tester, findTextContaining('Continuar'));
      await fillCustomer(tester);

      await scrollAndTap(tester, find.text('Registrar venta'));

      expect(
        find.text('Los precios cambiaron. Revisa el total antes de registrar.'),
        findsOneWidget,
      );
      expect(containerOf(tester).read(saleDraftProvider).lines, hasLength(1));
      expect(
        containerOf(tester).read(saleDraftProvider).requestKey,
        isNot(repo.sent.single.clientUuid),
      );
    },
  );

  testWidgets('si la venta quizá ya se registró, ofrece revisar mis pedidos', (
    tester,
  ) async {
    final repo = FailingOrdersRepository([
      const ConflictException(code: 'idempotency_conflict', message: 'x'),
    ]);
    await openTab(
      tester,
      'ALI-04',
      'Vender',
      height: 1500,
      overrides: [ordersRepositoryProvider.overrideWithValue(repo)],
    );
    await scrollAndTap(tester, find.text('Elegir productos'));
    await pickProduct(tester, '8107', 'Tomatodos de Messi');
    await scrollAndTap(tester, findTextContaining('Continuar'));
    await fillCustomer(tester);
    await scrollAndTap(tester, find.text('Registrar venta'));

    expect(
      find.textContaining('Es posible que la venta ya se haya registrado'),
      findsOneWidget,
    );
    await scrollAndTap(tester, find.text('Ver mis pedidos'));
    expect(find.text('Mis pedidos'), findsWidgets);
  });
}
