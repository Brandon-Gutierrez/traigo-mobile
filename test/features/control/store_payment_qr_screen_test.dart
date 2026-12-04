import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:traigo/core/media/photo_picker.dart';
import 'package:traigo/core/network/upload_file.dart';
import 'package:traigo/core/providers.dart';

import '../../support/sales_helpers.dart';
import '../../support/test_app.dart';

void main() {
  for (final code in ['JIM-01', 'DIR-08']) {
    testWidgets('$code publica y retira el QR desde Más', (tester) async {
      final file = File('assets/brand/mark-color.png').absolute;
      final picker = FakePhotoPicker(
        file: UploadFile(path: file.path, filename: 'qr.png'),
      );
      await openTab(
        tester,
        code,
        'Más',
        height: 1250,
        overrides: [photoPickerProvider.overrideWithValue(picker)],
      );

      await scrollAndTap(tester, find.text('QR de cobros'));
      expect(
        find.text('La tienda no recibe pedidos en línea.'),
        findsOneWidget,
      );
      await scrollAndTap(tester, find.text('Elegir de la galería'));
      await scrollAndTap(tester, find.text('Publicar QR'));
      await tester.tap(find.text('Publicar'));
      await tester.pumpAndSettle();

      final demo = containerOf(tester).read(demoBackendProvider);
      expect(demo.control.storePaymentQr, file.uri.toString());
      expect(find.text('Disponible para cobrar'), findsOneWidget);

      await scrollAndTap(tester, find.text('Retirar QR'));
      await tester.tap(find.text('Retirar'));
      await tester.pumpAndSettle();
      expect(demo.control.storePaymentQr, isNull);
      expect(
        find.text('La tienda no recibe pedidos en línea.'),
        findsOneWidget,
      );
    });
  }
}
