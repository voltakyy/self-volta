import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:self_volta/pages/home_page.dart';
import 'package:self_volta/services/prayer_service.dart';
import 'package:self_volta/store.dart';
import 'package:self_volta/theme.dart';

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await AppState.I.load();
    PrayerService.instance;
    final loader = FontLoader('Manrope')
      ..addFont(rootBundle.load('assets/fonts/Manrope-Variable.ttf'));
    await loader.load();
  });

  testWidgets('Beranda bento & scroll water slosh bebas overflow', (
    tester,
  ) async {
    final errors = <String>[];
    final old = FlutterError.onError;
    FlutterError.onError = (d) => errors.add(d.exceptionAsString());
    try {
      tester.view.physicalSize = const Size(360, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 900),
              textScaler: TextScaler.linear(1.5),
            ),
            child: Scaffold(body: HomePage(onNavigate: (_) {})),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('WORKOUT'), findsOneWidget);
      expect(find.text('KEUANGAN'), findsOneWidget);
      expect(find.text('Jatah hari ini'), findsOneWidget);
      expect(find.text('STUDY'), findsOneWidget);
      expect(find.text('− Keluar'), findsOneWidget);
      expect(find.text('+ Masuk'), findsOneWidget);

      // Scroll triggers water slosh cleanly without overflow.
      await tester.drag(find.byType(ListView), const Offset(0, -180));
      await tester.pump(const Duration(milliseconds: 120));

      // Pop-up Keluar & Masuk.
      await tester.tap(find.text('− Keluar'));
      await tester.pumpAndSettle();
      expect(find.text('Catat pengeluaran'), findsOneWidget);
      Navigator.of(tester.element(find.text('Catat pengeluaran'))).pop();
      await tester.pumpAndSettle();

      await tester.tap(find.text('+ Masuk'));
      await tester.pumpAndSettle();
      expect(find.text('Catat pemasukan'), findsOneWidget);
      Navigator.of(tester.element(find.text('Catat pemasukan'))).pop();
      await tester.pumpAndSettle();

      expect(errors, isEmpty);
    } finally {
      FlutterError.onError = old;
    }
  });
}
