import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:traigo/app/router.dart';
import 'package:traigo/core/demo/demo_backend.dart';
import 'package:traigo/core/network/api_exception.dart';
import 'package:traigo/features/control/application/kpi_plans_providers.dart';
import 'package:traigo/features/control/data/kpi_plans_api_repository.dart';
import 'package:traigo/features/control/data/memory_kpi_plans_repository.dart';
import 'package:traigo/features/team/domain/my_week.dart';

import '../../support/fake_http_adapter.dart';
import '../../support/sales_helpers.dart';
import '../../support/test_app.dart';

Map<String, dynamic> draft() => {
  'member_id': '4',
  'label': 'Campaña de enero',
  'starts_on': '2027-01-18',
  'ends_on': '2027-01-22',
  'minimum_percent': 80,
  'indicators': [
    {
      'name': 'Contactos nuevos',
      'how_verified': 'Registro de contactos',
      'unit': 'count',
      'target': 10,
      'weight_percent': 100,
    },
  ],
};

Finder field(String label) => find.byWidgetPredicate(
  (w) => w is TextField && w.decoration?.labelText == label,
);

void main() {
  test(
    'la API crea con clave de reintento, edita y consulta solo lo propio',
    () async {
      final h = ApiHarness();
      final repo = KpiPlansApiRepository(h.api);
      h.adapter.reply(201, {});
      await repo.save(draft(), requestKey: 'request-kpi-1');
      expect(h.adapter.last.path, '/control/kpi-plans');
      expect(h.adapter.last.headers['Idempotency-Key'], 'request-kpi-1');
      expect(h.adapter.last.data, draft());
      h.adapter.reply(200, {});
      await repo.save(draft(), id: '21', requestKey: 'request-kpi-2');
      expect(h.adapter.last.method, 'PUT');
      expect(h.adapter.last.path, '/control/kpi-plans/21');
      h.adapter.reply(200, {'data': []});
      expect((await repo.list(mine: true)).plans, isEmpty);
      expect(h.adapter.last.path, '/me/kpi-plans');
    },
  );

  test(
    'la demo bloquea al llegar la fecha y permite evidencia y resultados',
    () async {
      var current = DemoBackend.members.firstWhere((m) => m.code == 'JIM-01');
      var date = DateTime(2027, 1, 17);
      final repo = MemoryKpiPlansRepository(() => current, () => date);
      await repo.save(draft(), requestKey: 'create-1');
      final plan = (await repo.list()).plans.single;
      expect(plan.editable, isTrue);
      date = DateTime(2027, 1, 18);
      await expectLater(
        repo.save(draft(), id: plan.id, requestKey: 'edit-1'),
        throwsA(isA<ValidationException>()),
      );
      current = DemoBackend.members.firstWhere((m) => m.code == 'ALI-04');
      expect((await repo.list(mine: true)).plans.single.editable, isFalse);
      await repo.submitEvidence(
        plan.indicators.single.indicator.id,
        const NewEvidence.link(
          clientUuid: 'e-1',
          url: 'https://example.test/contactos',
        ),
      );
      current = DemoBackend.members.firstWhere((m) => m.code == 'DIR-08');
      await repo.review(plan.indicators.single.indicator.id, 5);
      expect((await repo.list()).plans.single.scorePercent, 50);
    },
  );

  for (final code in ['JIM-01', 'DIR-08']) {
    testWidgets('$code programa un KPI desde Más, con meta, peso y fechas', (
      tester,
    ) async {
      await openTab(tester, code, 'Más', height: 1400);
      await scrollAndTap(tester, find.text('Programar KPI'));
      await scrollAndTap(tester, find.text('Crear programación'));
      await tester.tap(find.byType(DropdownButtonFormField<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Alison').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        field('Nombre del período'),
        'Prospección de diciembre',
      );
      await tester.tap(
        find.byWidgetPredicate((w) => w is DropdownButtonFormField).at(1),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Semana 2').last);
      await tester.pumpAndSettle();
      await tester.enterText(field('Nombre del KPI'), 'Contactos nuevos');
      await tester.enterText(
        field('Cómo se verificará'),
        'Registro de contactos',
      );
      await tester.enterText(field('Valor de la meta'), '12');
      await scrollAndTap(tester, find.text('Guardar programación'));
      expect(find.textContaining('Alison · Semana 2'), findsOneWidget);
      final plans = await containerOf(tester)
          .read(kpiPlansRepositoryProvider)
          .list();
      expect(plans.plans.single.indicators.single.indicator.target, 12);
      expect(plans.plans.single.indicators.single.indicator.weight, 1);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'los miembros ven sus períodos y la edición se bloquea al empezar',
    (tester) async {
      useMobileScreen(tester, height: 1200);
      var date = DateTime(2027, 1, 17);
      final admin = DemoBackend.members.firstWhere((m) => m.code == 'JIM-01');
      final repo = MemoryKpiPlansRepository(() => admin, () => date);
      await repo.save(draft(), requestKey: 'setup-1');
      date = DateTime(2027, 1, 18);
      await tester.pumpWidget(
        testApp(
          tokens: signedInTokens('JIM-01'),
          overrides: [kpiPlansRepositoryProvider.overrideWithValue(repo)],
        ),
      );
      await tester.pumpAndSettle();
      final id = (await repo.list()).plans.single.id;
      containerOf(tester)
          .read(routerProvider)
          .go('${AppRoutes.kpiPlans}/$id/edit');
      await tester.pumpAndSettle();
      expect(
        find.text('El período ya empezó. Sus KPI no se pueden modificar.'),
        findsOneWidget,
      );
      expect(find.text('Guardar programación'), findsNothing);
      expect(
        canOpen(
          DemoBackend.members.firstWhere((m) => m.code == 'ALI-04').role,
          AppRoutes.kpiPlans,
        ),
        isFalse,
      );
      expect(
        canOpen(
          DemoBackend.members.firstWhere((m) => m.code == 'ALI-04').role,
          AppRoutes.myKpiPlans,
        ),
        isTrue,
      );
    },
  );
}
