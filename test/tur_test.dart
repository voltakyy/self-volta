import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:self_volta/pages/shell.dart';
import 'package:self_volta/services/prayer_service.dart';
import 'package:self_volta/store.dart';
import 'package:self_volta/theme.dart';
import 'package:self_volta/tour/chapters.dart';
import 'package:self_volta/tour/tour.dart';
import 'package:self_volta/ui_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final st = AppState.I;
  final shots = Platform.environment['TUR_SHOTS'];

  setUpAll(() async {
    PrayerService.instance; // detaknya hidup sepanjang proses

    for (final f in ['Manrope', 'Fredoka']) {
      await (FontLoader(
        f,
      )..addFont(rootBundle.load('assets/fonts/$f-Variable.ttf'))).load();
    }
    if (shots != null) {
      final b = File(
        '/home/claude/tools/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      ).readAsBytesSync();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(Future.value(ByteData.sublistView(b)))).load();
    }
  });

  Future<void> boot(
    WidgetTester tester,
    Size size, {
    double scale = 1,
    List<String>? saved,
  }) async {
    SharedPreferences.setMockInitialValues({'sv_tur': ?saved});
    if (Tour.I.active) Tour.I.close();
    await tester.runAsync(Tour.I.load);
    final day = AppState.todayKey;
    st.todos = [
      SvTask(id: 1, title: 'Kuliah', date: day, timeMin: 1000),
      const SvTask(id: 2, title: 'Kemarin', date: '2020-01-01'),
    ];
    st.goal = const SavingGoal(name: 'Sepeda', target: 1500000);
    st.savings = [const SavingEntry(1, 400000, '1-12-2026')];
    st.waterMlByDate.clear();
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(() {
      if (Tour.I.active) Tour.I.close();
    });
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: const HomeShell(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
  }

  final card = find.byKey(const Key('tur-kartu'));

  for (final (w, h, scale) in const [
    (390.0, 844.0, 1.0),
    (320.0, 640.0, 1.0),
    (360.0, 740.0, 1.3),
  ]) {
    testWidgets('semua langkah tur tersorot di ${w.toInt()}x${h.toInt()} '
        'teks $scale', (tester) async {
      await boot(tester, Size(w, h), scale: scale, saved: ['off']);
      for (final MapEntry(key: page, value: steps) in kTours.entries) {
        // ignore: avoid_dynamic_calls
        (tester.state(find.byType(HomeShell)) as dynamic).openPageForTest(page);
        await tester.pumpAndSettle();
        Tour.I.start(tester.element(find.byType(HomeShell)), page);
        await settle(tester);
        for (final (i, step) in steps.indexed) {
          final why = '$page langkah ${i + 1} (${step.target})';
          expect(find.text(step.title), findsWidgets, reason: why);
          final hole = tester.getRect(find.byKey(Key(step.target)).first);
          final screen = Offset.zero & Size(w, h);
          final seen = hole.intersect(screen);
          expect(
            seen.width > 20 && seen.height > 20,
            isTrue,
            reason: '$why terlihat',
          );
          final box = tester.getRect(card);
          expect(screen.contains(box.topLeft), isTrue, reason: why);
          expect(screen.contains(box.bottomRight), isTrue, reason: why);
          // Kartu tidak boleh menutupi seluruh benda yang dijelaskannya.
          final over = hole.intersect(box);
          final hidden = over.width > 0 && over.height > 0
              ? over.height / seen.height
              : 0.0;
          expect(hidden, lessThan(.62), reason: '$why tertutup kartu');
          if (shots != null && scale == 1 && w == 390) {
            await expectLater(
              find.byType(MaterialApp),
              matchesGoldenFile('$shots/${page}_$i.png'),
            );
          }
          await tester.tap(find.byKey(const Key('tur-lanjut')));
          await settle(tester);
        }
        expect(Tour.I.active, isFalse, reason: page);
        expect(Tour.I.isDone(page), isTrue);
      }
      await tester.pump(const Duration(seconds: 5));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('pengguna baru: ditawari, ikut, coba ketuk, lalu halaman lain', (
    tester,
  ) async {
    await boot(tester, const Size(390, 844));
    await settle(tester);
    expect(find.byKey(const Key('tur-mulai')), findsOneWidget);
    if (shots != null) {
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('$shots/tawaran.png'),
      );
    }
    await tester.tap(find.byKey(const Key('tur-mulai')));
    await settle(tester);
    expect(find.text('Sholat dan cuaca'), findsOneWidget);

    // Bagian yang tidak disorot tidak bereaksi.
    await tester.tapAt(const Offset(60, 815));
    await settle(tester);
    expect(find.text('Sholat dan cuaca'), findsOneWidget);

    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byKey(const Key('tur-lanjut')));
      await settle(tester);
    }
    // Langkah coba: ketukan sungguhan sampai ke widgetnya.
    expect(find.text('Buka satu ruang'), findsOneWidget);
    await tester.tapAt(
      tester.getCenter(find.byKey(const Key('pilar-air')).first),
    );
    await settle(tester);
    expect(find.text('Catat langsung'), findsOneWidget);
    expect(find.byKey(const Key('air-minum')), findsOneWidget);
    // Menyorot tombol tidak ikut menekannya.
    expect(st.waterMlToday, 0);
    await tester.tap(find.byKey(const Key('tur-kembali')));
    await settle(tester);
    expect(find.text('Buka satu ruang'), findsOneWidget);
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byKey(const Key('tur-lanjut')));
      await settle(tester);
    }
    expect(Tour.I.active, isFalse);

    // Halaman lain menjelaskan dirinya sekali saja.
    await tester.tap(find.text('Uang').last);
    await settle(tester);
    expect(find.text('Mulai dari sini'), findsOneWidget);
    await tester.tap(find.byKey(const Key('tur-lewati')));
    await settle(tester);
    expect(Tour.I.active, isFalse);
    await tester.tap(find.text('Latihan').last);
    await settle(tester);
    expect(Tour.I.active, isFalse, reason: 'sudah memilih lewati');

    // Bisa diulang dari Panduan.
    await tester.tap(find.byKey(const Key('tur-panduan')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('tur-ulang')));
    await settle(tester);
    expect(find.text('Sholat dan cuaca'), findsOneWidget);
    // Tombol Kembali HP menutup tur, bukan aplikasinya.
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(Tour.I.active, isFalse);
  });

  testWidgets('menolak tur tidak ditawari lagi', (tester) async {
    await boot(tester, const Size(390, 844));
    await settle(tester);
    await tester.tap(find.byKey(const Key('tur-tolak')));
    await settle(tester);
    expect(Tour.I.active, isFalse);
    await tester.runAsync(Tour.I.load);
    expect(Tour.I.shouldAsk, isFalse);
    expect(Tour.I.wants('home'), isFalse);
  });

  testWidgets('Urungkan hilang sendiri setelah 3 detik', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (c) => TextButton(
              onPressed: () => svToast(
                c,
                'Dihapus',
                action: SnackBarAction(label: 'Urungkan', onPressed: () {}),
              ),
              child: const Text('hapus'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('hapus'));
    await tester.pump();
    for (var i = 0; i < 28; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Urungkan'), findsOneWidget);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Urungkan'), findsNothing);
  });
}
