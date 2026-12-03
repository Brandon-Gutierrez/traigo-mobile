import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:traigo/core/demo/demo_repositories.dart';
import 'package:traigo/core/network/api_exception.dart';
import 'package:traigo/core/providers.dart';
import 'package:traigo/core/storage/last_code_storage.dart';
import 'package:traigo/features/auth/domain/auth.dart';
import 'package:traigo/features/auth/presentation/pin_pad.dart' show DigitBoxes;

import '../../support/test_app.dart';

Finder get codeField => find.byType(TextField);

class _InterruptedRestore extends DemoAuthRepository {
  _InterruptedRestore(super.backend, super.latency, super.tokens);

  final firstAttempt = Completer<void>();
  int _attempts = 0;

  @override
  Future<Session?> restore() async {
    if (_attempts++ == 0) await firstAttempt.future;
    return super.restore();
  }
}

void main() {
  testWidgets('al iniciar muestra la carga y permite recuperar una sesión tras un error',
      (tester) async {
    useMobileScreen(tester, width: 320, height: 640);
    final tokens = signedInTokens();
    late _InterruptedRestore repository;
    await tester.pumpWidget(testApp(tokens: tokens, overrides: [
      authRepositoryProvider.overrideWith((ref) =>
          repository = _InterruptedRestore(ref.watch(demoBackendProvider), Duration.zero, tokens)),
    ]));
    await tester.pump();
    expect(find.text('Cargando información…'), findsOneWidget);

    repository.firstAttempt.completeError(const NetworkException());
    await tester.pumpAndSettle();
    expect(findTextContaining('No hay conexión con el servidor'), findsOneWidget);
    expect(await tokens.read(), isNotNull);
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();

    expect(find.text('Hola, Alison'), findsOneWidget);
    expect(find.text('Reintentar'), findsNothing);
  });

  testWidgets('sin sesión guardada la app abre en el ingreso', (tester) async {
    useMobileScreen(tester, height: 1200);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();

    expect(find.text('Inicia sesión'), findsOneWidget);
    expect(find.text('Código de integrante'), findsOneWidget);
    expect(find.text('Escribe tu código'), findsOneWidget);
    expect(findTextContaining('Modo demo · PIN 1234'), findsOneWidget);
  });

  testWidgets('el ingreso cabe en un celular chico sin desbordar', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    useMobileScreen(tester, width: 320, height: 640);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('precarga el último código y centra los cuatro recuadros del PIN', (tester) async {
    useMobileScreen(tester, height: 1200);
    await tester.pumpWidget(testApp(lastCode: MemoryLastCodeStorage('ALI-04')));
    await tester.pumpAndSettle();

    expect(tester.widget<TextField>(codeField).controller!.text, 'ALI-04');
    expect(find.text('Faltan 4 números'), findsOneWidget);
    final pin = find.byType(DigitBoxes);
    final boxes = find.descendant(of: pin, matching: find.byType(Container));
    expect(boxes, findsNWidgets(4));
    final left = tester.getTopLeft(boxes.first).dx;
    final right = tester.getTopRight(boxes.last).dx;
    expect((left + right) / 2, closeTo(tester.getCenter(pin).dx, 0.01));
  });

  testWidgets('el botón dice cuánto falta y se habilita con código y 4 números',
      (tester) async {
    useMobileScreen(tester, height: 1200);
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();

    await tester.enterText(codeField, 'ali-04');
    await tester.pump();
    expect(find.text('Faltan 4 números'), findsOneWidget);

    await tapDigits(tester, '123');
    expect(find.text('Falta 1 número'), findsOneWidget);

    await tapDigits(tester, '4');
    expect(find.text('Entrar'), findsOneWidget);
  });

  testWidgets('borrar quita el último número', (tester) async {
    useMobileScreen(tester, height: 1200);
    await tester.pumpWidget(testApp(lastCode: MemoryLastCodeStorage('ALI-04')));
    await tester.pumpAndSettle();

    await tapDigits(tester, '12');
    expect(find.text('Faltan 2 números'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('pin-backspace')));
    await tester.pump();
    expect(find.text('Faltan 3 números'), findsOneWidget);
  });

  testWidgets('un PIN incorrecto muestra el error, limpia el PIN y no entra',
      (tester) async {
    useMobileScreen(tester, height: 1200);
    await tester.pumpWidget(testApp(lastCode: MemoryLastCodeStorage('ALI-04')));
    await tester.pumpAndSettle();

    await tapDigits(tester, '9999');
    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();

    expect(find.text('Código o PIN incorrectos.'), findsOneWidget);
    expect(find.text('Faltan 4 números'), findsOneWidget);
    expect(find.text('Inicia sesión'), findsOneWidget);
  });

  testWidgets('código y PIN correctos llevan a Inicio y recuerdan el código',
      (tester) async {
    useMobileScreen(tester, height: 1200);
    final lastCode = MemoryLastCodeStorage();
    await tester.pumpWidget(testApp(lastCode: lastCode));
    await tester.pumpAndSettle();

    await tester.enterText(codeField, 'ali-04');
    await tester.pump();
    await tapDigits(tester, '1234');
    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();

    expect(find.text('Hola, Alison'), findsOneWidget);
    expect(find.text('Inicia sesión'), findsNothing);
    expect(await lastCode.read(), 'ALI-04');
    expect(await containerOf(tester).read(tokenStorageProvider).read(), isNotNull);
  });

  testWidgets('Mi cuenta valida y cambia el PIN propio sin cerrar la sesión', (tester) async {
    useMobileScreen(tester, width: 320, height: 640);
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final tokens = signedInTokens();
    await tester.pumpWidget(testApp(tokens: tokens));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Mi cuenta'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cambiar mi PIN'));
    await tester.pumpAndSettle();

    final current = find.byKey(const ValueKey('PIN actual'));
    final next = find.byKey(const ValueKey('Nuevo PIN'));
    final repeat = find.byKey(const ValueKey('Repítelo'));
    for (final field in [current, next, repeat]) {
      expect(tester.widget<TextField>(field).textAlign, TextAlign.center);
    }
    await tester.enterText(current, '0000');
    await tester.enterText(next, '4821');
    await tester.enterText(repeat, '4822');
    await tester.pumpAndSettle();
    expect(find.text('Los PIN nuevos no coinciden.'), findsOneWidget);

    final save = find.text('Guardar PIN');
    await tester.enterText(repeat, '4821');
    await tester.pumpAndSettle();
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('El PIN actual no coincide.'), findsOneWidget);
    expect(await tokens.read(), isNotNull);

    await tester.ensureVisible(current);
    await tester.enterText(current, '1234');
    await tester.pumpAndSettle();
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('PIN cambiado'), findsOneWidget);
    expect(await tokens.read(), isNotNull);
    await tester.tap(find.text('Volver a mi cuenta'));
    await tester.pumpAndSettle();
    expect(find.text('Cambiar mi PIN'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
