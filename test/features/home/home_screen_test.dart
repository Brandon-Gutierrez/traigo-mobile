import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:traigo/core/demo/demo_backend.dart';
import 'package:traigo/core/network/api_exception.dart';
import 'package:traigo/core/providers.dart';
import 'package:traigo/features/home/domain/home.dart';
import 'package:traigo/features/team/domain/bonus.dart';

import '../../support/test_app.dart';

/// Devuelve un Inicio fijo.
class FixedHomeRepository implements HomeRepository {
  FixedHomeRepository(this.home);

  final TeamHome home;

  @override
  Future<TeamHome> load() async => home;
}

/// El Inicio de Dana después de que Jime cerró su semana.
TeamHome closedByControl(String reason) {
  final home = (DemoBackend()..login('SIS-06', '1234')).home();
  return TeamHome(
    week: home.week,
    collected: home.collected,
    fundShareRate: home.fundShareRate,
    kpi: MyKpi(
      scorePercent: home.kpi.scorePercent,
      minimumPercent: home.kpi.minimumPercent,
      compliance: Compliance.fails,
      indicators: home.kpi.indicators,
      deliverables: home.kpi.deliverables,
      closedReason: reason,
    ),
  );
}

/// Puede fallar la primera vez (sin internet) y después responde con los datos
/// del servidor de prueba. Cuenta cuántas veces se le pidió el Inicio.
class CountingHomeRepository implements HomeRepository {
  CountingHomeRepository({this.failFirst = false});

  final DemoBackend _backend = DemoBackend()..login('ALI-04', '1234');
  final bool failFirst;
  int calls = 0;

  @override
  Future<TeamHome> load() async {
    calls++;
    if (failFirst && calls == 1) throw const NetworkException();
    return _backend.home();
  }
}

void main() {
  /// Abre la app ya ingresada. El alto grande hace que la lista construya
  /// también lo que en un celular queda más abajo.
  Future<void> openAs(
    WidgetTester tester,
    String code, {
    double height = 1500,
  }) async {
    useMobileScreen(tester, height: height);
    await tester.pumpWidget(testApp(tokens: signedInTokens(code)));
    await tester.pumpAndSettle();
  }

  testWidgets('Inicio de Alison: bono, KPI, comisión y ventas de hoy', (
    tester,
  ) async {
    await openAs(tester, 'ALI-04');

    expect(find.text('Hola, Alison'), findsOneWidget);
    expect(find.text('Ventas · ALI-04'), findsOneWidget);

    expect(find.text('Bono del equipo'), findsOneWidget);
    expect(find.text('1–6 dic'), findsOneWidget);
    expect(find.text('104 %'), findsOneWidget);
    expect(find.text('Bs 41.600 cobrados'), findsOneWidget);
    expect(find.text('Meta de Bs 40.000'), findsOneWidget);
    expect(find.text('Faltan Bs 4.400 para el bono superior'), findsOneWidget);
    expect(find.text('Nueva venta'), findsOneWidget);
    expect(find.text('Asistencia'), findsOneWidget);

    expect(find.text('Tu semana'), findsOneWidget);
    expect(find.text('83 %'), findsOneWidget);
    expect(find.text('Mínimo 80 %'), findsOneWidget);
    expect(find.text('Bono estimado'), findsOneWidget);
    expect(find.text('Bs 300'), findsOneWidget);
    expect(find.text('Comisión del mes'), findsOneWidget);
    expect(find.text('Por definir'), findsOneWidget);
    expect(find.text('Fecha de pago por definir.'), findsNothing);

    expect(find.text('Ventas de hoy'), findsOneWidget);
    expect(find.text('Tomatodos de Messi × 2'), findsOneWidget);
    expect(find.text('Mariela Quispe'), findsOneWidget);
    expect(find.byTooltip('Pago por QR'), findsNWidgets(2));

    await scrollAndTap(tester, find.text('Comisión del mes'));
    expect(find.text('Porcentaje por definir.'), findsOneWidget);
    expect(find.text('Fecha de pago por definir.'), findsOneWidget);

    expect(find.text('CAJA DE HOY'), findsNothing);
    expect(find.text('EVIDENCIA PENDIENTE'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Kim ve que todavía no llega a su mínimo', (tester) async {
    await openAs(tester, 'KIM-05');

    expect(find.text('85 %'), findsOneWidget);
    expect(find.text('Todavía no llegas a tu mínimo'), findsOneWidget);
    expect(find.text('Comisión del mes'), findsOneWidget);
  });

  testWidgets('Isaí conserva el cierre de caja y ve sus comisiones', (
    tester,
  ) async {
    await openAs(tester, 'ISA-03');

    expect(find.text('Cierre de caja'), findsOneWidget);
    expect(find.text('CAJA DE HOY'), findsOneWidget);
    expect(find.text('Bs 3.241'), findsOneWidget);
    expect(find.text('Sin enviar a Jime'), findsOneWidget);
    expect(find.text('Faltan cerrar 2 días anteriores'), findsOneWidget);
    expect(find.text('ALMACÉN'), findsOneWidget);
    expect(find.textContaining('4 por entregar'), findsOneWidget);
    expect(find.text('Comisión del mes'), findsOneWidget);
    expect(find.text('Ventas de hoy'), findsOneWidget);
  });

  testWidgets('Ailén sube evidencia y ve la que está en revisión', (
    tester,
  ) async {
    await openAs(tester, 'AIL-02');

    expect(find.text('Subir evidencia'), findsOneWidget);
    expect(find.text('EVIDENCIA PENDIENTE'), findsOneWidget);
    expect(find.text('LIVES realizados'), findsOneWidget);
    expect(find.text('En revisión'), findsOneWidget);
    expect(find.text('ENTREGAS TÉCNICAS'), findsNothing);
  });

  testWidgets('Dana queda pendiente hasta que se validen sus entregas', (
    tester,
  ) async {
    await openAs(tester, 'SIS-06');

    expect(find.text('Hola, Dana'), findsOneWidget);
    expect(find.text('ENTREGAS TÉCNICAS'), findsOneWidget);
    expect(find.text('2 de 4'), findsOneWidget);
    expect(find.text('Pendiente: faltan entregas por validar'), findsOneWidget);
    expect(find.text('Bs 150'), findsOneWidget);
  });

  testWidgets('si Jime cerró su semana, lo dice con el motivo', (tester) async {
    useMobileScreen(tester, height: 1500);
    await tester.pumpWidget(
      testApp(
        tokens: signedInTokens('SIS-06'),
        overrides: [
          homeRepositoryProvider.overrideWithValue(
            FixedHomeRepository(
              closedByControl('Solo 2 de 4 entregas validadas.'),
            ),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Jime cerró tu semana: no cumple'), findsOneWidget);
    expect(
      find.text('Motivo: Solo 2 de 4 entregas validadas.'),
      findsOneWidget,
    );
    expect(find.text('Todavía no llegas a tu mínimo'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('con todo validado, Brandon no tiene pendientes', (tester) async {
    await openAs(tester, 'SIS-07');

    expect(find.text('Tus entregas están completas.'), findsOneWidget);
    expect(find.text('Toda tu evidencia está validada.'), findsOneWidget);
  });

  const actions = {
    'ALI-04': ('Nueva venta', 'PASO 1 DE 2 · PRODUCTOS'),
    'ISA-03': ('Cierre de caja', 'POR MÉTODO DE PAGO'),
    'AIL-02': ('Subir evidencia', 'LO QUE JIME TODAVÍA NO VALIDA · 1–6 DIC'),
  };
  for (final MapEntry(key: code, value: (action, arrival)) in actions.entries) {
    testWidgets('la acción principal de $code lleva a su pantalla', (
      tester,
    ) async {
      await openAs(tester, code);

      await tester.tap(find.text(action));
      await tester.pumpAndSettle();

      expect(find.text(arrival), findsOneWidget);
    });
  }

  testWidgets('«Ver semana» lleva a Mi semana', (tester) async {
    await openAs(tester, 'ALI-04');

    await tester.tap(find.text('Ver semana'));
    await tester.pumpAndSettle();

    expect(find.text('TU PUNTAJE'), findsOneWidget);
  });

  testWidgets('una evidencia pendiente del Inicio abre su detalle', (tester) async {
    await openAs(tester, 'AIL-02');

    await tester.tap(find.text('LIVES realizados'));
    await tester.pumpAndSettle();

    expect(find.text('Subir evidencia'), findsOneWidget);
    expect(find.text('LO QUE ENVIASTE'), findsOneWidget);
  });

  testWidgets('sin internet muestra el error y se recupera al reintentar', (tester) async {
    useMobileScreen(tester);
    final repo = CountingHomeRepository(failFirst: true);
    await tester.pumpWidget(testApp(
      tokens: signedInTokens(),
      overrides: [homeRepositoryProvider.overrideWithValue(repo)],
    ));
    await tester.pumpAndSettle();

    expect(find.textContaining('No hay conexión con el servidor'), findsOneWidget);
    expect(find.text('104 %'), findsNothing);

    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();

    expect(find.text('104 %'), findsOneWidget);
    expect(repo.calls, 2);
  });

  testWidgets('deslizar hacia abajo vuelve a pedir los datos', (tester) async {
    useMobileScreen(tester);
    final repo = CountingHomeRepository();
    await tester.pumpWidget(testApp(
      tokens: signedInTokens(),
      overrides: [homeRepositoryProvider.overrideWithValue(repo)],
    ));
    await tester.pumpAndSettle();
    expect(repo.calls, 1);

    await tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();

    expect(repo.calls, 2);
  });

  // Ningún Inicio debe desbordar, ni en un celular chico ni con letra grande.
  for (final code in ['AIL-02', 'ISA-03', 'ALI-04', 'KIM-05', 'SIS-06', 'SIS-07']) {
    testWidgets('el Inicio de $code cabe en 320 de ancho con letra grande', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      useMobileScreen(tester, width: 320, height: 640);
      await tester.pumpWidget(testApp(tokens: signedInTokens(code)));
      await tester.pumpAndSettle();

      for (var i = 0; i < 5; i++) {
        await tester.drag(find.byType(ListView), const Offset(0, -400));
        await tester.pumpAndSettle();
      }

      expect(tester.takeException(), isNull);
    });
  }
}
