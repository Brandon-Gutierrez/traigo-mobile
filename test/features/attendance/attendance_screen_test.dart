import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:traigo/core/config/app_config.dart';
import 'package:traigo/core/providers.dart';
import 'package:traigo/features/attendance/data/attendance_api.dart';
import 'package:traigo/features/attendance/data/attendance_location.dart';
import 'package:traigo/features/attendance/presentation/attendance_screen.dart';
import 'package:traigo/features/auth/application/session_controller.dart';

import '../../support/fake_http_adapter.dart';
import '../../support/test_app.dart' show useMobileScreen;

void main() {
  Future<void> open(
    WidgetTester tester,
    ApiHarness harness,
    Future<AttendanceFix> Function() location,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appConfigProvider.overrideWithValue(
            const AppConfig(
              mode: DataMode.live,
              baseUrl: 'http://test.local/api/v1',
            ),
          ),
          sessionMemberIdProvider.overrideWithValue('test-member'),
          apiClientProvider.overrideWithValue(harness.api),
          attendanceLocationProvider.overrideWithValue(location),
        ],
        child: const MaterialApp(home: AttendanceScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump();
    await tester.pumpAndSettle();
  }

  const state = {
    'site': 'Sede principal',
    'can_configure': false,
    'max_accuracy_m': 30,
    'last_mark_id': null,
    'active_entry_id': null,
    'active_entry_at': null,
    'next_kind': 'entry',
  };

  AttendanceFix fixAt(String time) => AttendanceFix(
    latitude: -17,
    longitude: -63,
    accuracy: 10,
    capturedAt: DateTime.parse(time),
  );

  testWidgets(
    'solicita ubicación tras pulsar y confirma con la hora del servidor',
    (tester) async {
      useMobileScreen(tester, width: 320, height: 844);
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final harness = ApiHarness();
      const markedAt = '2026-12-01T08:00:04-04:00';
      harness.adapter
        ..reply(200, {'data': state})
        ..reply(200, {'data': []})
        ..reply(200, {
          'data': {
            'accepted': true,
            'marked_at': markedAt,
            'message': 'Asistencia registrada.',
          },
        })
        ..reply(200, {
          'data': {
            ...state,
            'last_mark_id': '1',
            'active_entry_id': '1',
            'active_entry_at': markedAt,
            'next_kind': 'exit',
          },
        })
        ..reply(200, {
          'data': [
            {'id': '1', 'entry_at': markedAt, 'exit_at': null},
          ],
        });
      var readings = 0;
      final location = Completer<AttendanceFix>();
      await open(tester, harness, () {
        readings++;
        return location.future;
      });
      expect(readings, 0);
      expect(harness.adapter.requests.map((request) => request.path), [
        '/me/attendance',
        '/me/attendance/periods',
      ]);

      await tester.tap(find.text('Marcar entrada'));
      await tester.pump();
      expect(find.text('Obteniendo ubicación…'), findsOneWidget);
      location.complete(fixAt('2026-12-01T08:00:00-04:00'));
      await tester.pumpAndSettle();

      expect(readings, 1);
      final sent = harness.adapter.requests.singleWhere(
        (request) => request.method == 'POST',
      );
      expect(sent.path, '/me/attendance');
      expect(sent.headers['Idempotency-Key'], isNotEmpty);
      expect(sent.data, {
        'kind': 'entry',
        'previous_mark_id': null,
        'latitude': -17,
        'longitude': -63,
        'accuracy_m': 10,
        'captured_at': '2026-12-01T12:00:00.000Z',
      });
      expect(find.text('Entrada registrada a las 08:00'), findsOneWidget);
      expect(find.text('Marcar salida'), findsOneWidget);
      expect(find.text('Mi historial'), findsOneWidget);
      expect(find.text('Entrada'), findsOneWidget);
      expect(find.text('Por marcar'), findsOneWidget);
      expect(find.text('01/12/2026'), findsOneWidget);
      expect(find.text('08:00'), findsWidgets);
    },
  );

  testWidgets(
    'la salida de otra fecha cierra la entrada activa y reusa la clave tras un fallo de red',
    (tester) async {
      useMobileScreen(tester, width: 320, height: 1100);
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final harness = ApiHarness();
      const entry = '2026-12-02T23:45:00-04:00';
      const exit = '2026-12-03T00:15:00-04:00';
      harness.adapter
        ..reply(200, {
          'data': {
            ...state,
            'active_entry_id': '42',
            'last_mark_id': '42',
            'active_entry_at': entry,
            'next_kind': 'exit',
          },
        })
        ..reply(200, {
          'data': [
            {'id': '42', 'entry_at': entry, 'exit_at': null},
          ],
        })
        ..failConnection()
        ..reply(200, {
          'data': {
            'accepted': true,
            'marked_at': exit,
            'message': 'Asistencia registrada.',
          },
        })
        ..reply(200, {
          'data': {...state, 'last_mark_id': '43'},
        })
        ..reply(200, {
          'data': [
            {'id': '42', 'entry_at': entry, 'exit_at': exit},
            {
              'id': '30',
              'entry_at': null,
              'exit_at': '2026-12-01T09:00:00-04:00',
            },
          ],
        });

      await open(tester, harness, () async => fixAt(exit));
      expect(find.text('En curso'), findsOneWidget);
      expect(find.text('23:45'), findsOneWidget);
      expect(find.text('Configurar sede'), findsNothing);
      for (var attempt = 0; attempt < 2; attempt++) {
        await tester.tap(find.text('Marcar salida'));
        await tester.pumpAndSettle();
      }
      final sent = harness.adapter.requests
          .where((request) => request.method == 'POST')
          .toList();
      expect(sent, hasLength(2));
      expect(
        sent[1].headers['Idempotency-Key'],
        sent[0].headers['Idempotency-Key'],
      );
      expect(sent[1].data['previous_mark_id'], '42');
      expect(find.text('Marcar entrada'), findsOneWidget);
      expect(find.text('En curso'), findsNothing);
      expect(find.text('30 min · Entre dos días'), findsOneWidget);
      expect(find.text('02/12/2026'), findsOneWidget);
      expect(find.text('03/12/2026'), findsOneWidget);
      expect(find.text('Sin entrada registrada'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Jimena o Miguel pueden seleccionar el punto y guardar la sede desde su ubicación',
    (tester) async {
      useMobileScreen(tester, width: 320, height: 900);
      final harness = ApiHarness();
      final unconfigured = {
        ...state,
        'can_configure': true,
        'site': null,
        'next_kind': null,
      };
      harness.adapter
        ..reply(200, {'data': unconfigured})
        ..reply(200, {'data': []})
        ..reply(200, {'data': state})
        ..reply(200, {
          'data': {...state, 'can_configure': true},
        });
      await open(
        tester,
        harness,
        () async => fixAt('2026-12-03T08:00:00-04:00'),
      );

      expect(find.text('Sede sin configurar'), findsOneWidget);
      expect(find.text('Marcar entrada'), findsNothing);
      await tester.tap(find.text('Configurar sede'));
      await tester.pumpAndSettle();
      expect(find.text('Ubicación de la sede'), findsOneWidget);
      final map = tester.widget<FlutterMap>(find.byType(FlutterMap));
      expect(map.options.onTap, isNotNull);
      await tester.tap(find.byType(FlutterMap));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.text('Punto seleccionado'), findsOneWidget);
      await tester.tap(find.text('Usar mi ubicación'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guardar sede'));
      await tester.pumpAndSettle();

      final saved = harness.adapter.requests.singleWhere(
        (request) => request.method == 'PUT',
      );
      expect(saved.path, '/attendance/site');
      expect(saved.data, {'latitude': -17, 'longitude': -63});
      expect(find.text('Ubicación de la sede actualizada.'), findsOneWidget);
      expect(find.text('Marcar entrada'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
