import 'package:flutter/material.dart';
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
  testWidgets(
    'solicita ubicación tras pulsar y confirma con la hora del servidor',
    (tester) async {
      useMobileScreen(tester, width: 320, height: 844);
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final harness = ApiHarness();
      final shift = {
        'date': '2026-12-01',
        'site': 'Sede principal',
        'can_configure': false,
        'radius_m': 50,
        'max_accuracy_m': 30,
        'entry_at': null,
        'exit_at': null,
        'last_mark_id': null,
        'active_entry_at': null,
        'next_kind': 'entry',
      };
      const markedAt = '2026-12-01T08:00:04-04:00';
      harness.adapter
        ..reply(200, {
          'data': shift,
        })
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
            ...shift,
            'entry_at': markedAt,
            'last_mark_id': '1',
            'active_entry_at': markedAt,
            'next_kind': 'exit',
          },
        })
        ..reply(200, {
          'data': [
            {'id': '1', 'kind': 'entry', 'date': '2026-12-01', 'marked_at': markedAt},
          ],
        });
      var readings = 0;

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
            attendanceLocationProvider.overrideWithValue(() async {
              readings++;
              return AttendanceFix(
                latitude: -17,
                longitude: -63,
                accuracy: 10,
                capturedAt: DateTime.parse('2026-12-01T08:00:00-04:00'),
              );
            }),
          ],
          child: const MaterialApp(home: AttendanceScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(readings, 0);
      expect(harness.adapter.requests.map((request) => request.path), [
        '/me/attendance',
        '/me/attendance/history',
      ]);

      await tester.tap(find.text('Marcar entrada'));
      await tester.pumpAndSettle();

      expect(readings, 1);
      final sent = harness.adapter.requests.singleWhere((request) => request.method == 'POST');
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
      expect(find.textContaining('Asistencia registrada.'), findsOneWidget);
      expect(find.text('Marcar salida'), findsOneWidget);
      expect(find.text('Mi historial'), findsOneWidget);
      expect(find.text('Entrada'), findsOneWidget);
      expect(find.text('01/12/2026'), findsOneWidget);
      expect(find.text('08:00'), findsWidgets);
    },
  );
}
