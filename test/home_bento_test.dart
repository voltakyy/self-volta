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
      tester.view.physicalSize = const Size(360, 3000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 3000),
              textScaler: TextScaler.linear(1.5),
            ),
            child: Scaffold(body: HomePage(onNavigate: routes.add)),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Jadwal'), findsOneWidget);
      expect(find.text('Air minum'), findsOneWidget);
      expect(find.text('0,6 L'), findsOneWidget);

      // Update air dari luar Beranda ikut sinkron live.
      await tester.runAsync(() => AppState.I.addWaterMlToday(600));
      await tester.pump(const Duration(milliseconds: 80));
      expect(find.text('1,2 L'), findsOneWidget);

      Future<void> tapKey(String key) async {
        await tester.tap(find.byKey(Key(key)));
        await tester.pumpAndSettle();
      }

      // Air dicatat lewat pop-up, tidak pindah halaman.
      await tapKey('pilar-air');
      await tapKey('water-add-250');
      expect(AppState.I.waterMlToday, 1450);
      expect(routes, isEmpty);
      Navigator.of(
        tester.element(find.byKey(const Key('water-add-250'))),
      ).pop();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Jadwal'));
      await tester.pumpAndSettle();
      await tapKey('pilar-latihan');
      await tapKey('pilar-fokus');
      await tapKey('pilar-uang');
      expect(routes, ['jadwal', 'workout', 'study', 'keuangan']);

      // Pop-up Keluar & Masuk.
      for (final key in ['pilar-keluar', 'pilar-masuk']) {
        await tapKey(key);
        expect(find.byKey(const Key('money-amount')), findsOneWidget);
        Navigator.of(
          tester.element(find.byKey(const Key('money-amount'))),
        ).pop();
        await tester.pumpAndSettle();
      }

      expect(errors, isEmpty);
    } finally {
      FlutterError.onError = old;
    }
  });
}
