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

  testWidgets('Beranda bento, navigasi pilar & sinkronisasi air berjalan', (
    tester,
  ) async {
    final errors = <String>[];
    final old = FlutterError.onError;
    FlutterError.onError = (d) => errors.add(d.exceptionAsString());
    final routes = <String>[];
    try {
      await tester.runAsync(() => AppState.I.setWaterMlToday(600));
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
            child: Scaffold(body: HomePage(onNavigate: routes.add)),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('WORKOUT'), findsOneWidget);
      expect(find.text('KEUANGAN'), findsOneWidget);
      expect(find.text('Jatah hari ini'), findsOneWidget);
      expect(find.text('STUDY'), findsOneWidget);
      expect(find.text('0,6'), findsOneWidget);

      // Update air dari luar Beranda ikut sinkron live.
      await tester.runAsync(() => AppState.I.addWaterMlToday(600));
      await tester.pump(const Duration(milliseconds: 80));
      expect(find.text('1,2'), findsOneWidget);

      // Scroll triggers water slosh cleanly without overflow.
      await tester.drag(find.byType(ListView), const Offset(0, -180));
      await tester.pump(const Duration(milliseconds: 120));

      // Scroll balik ke atas lalu uji tap seluruh pilar.
      await tester.drag(find.byType(ListView), const Offset(0, 180));
      await tester.pump(const Duration(milliseconds: 120));

      await tester.tap(find.text('WORKOUT'));
      await tester.pump(const Duration(milliseconds: 30));
      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.pump(const Duration(milliseconds: 30));
      await tester.tap(find.text('STUDY'));
      await tester.pump(const Duration(milliseconds: 30));
      await tester.tap(find.text('KEUANGAN'));
      await tester.pump(const Duration(milliseconds: 30));

      expect(routes, ['workout', 'air', 'study', 'keuangan']);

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
