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
    await (FontLoader(
      'Fredoka',
    )..addFont(rootBundle.load('assets/fonts/Fredoka-Variable.ttf'))).load();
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

      Future<void> tapKey(String key) async {
        await tester.ensureVisible(find.byKey(Key(key)));
        await tester.pump();
        await tester.tap(find.byKey(Key(key)));
        // Tidak menunggu pulau berhenti bergerak: Urungkan hanya 3 detik.
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      // Benda di pulau membuka ruangnya, tidak pindah halaman.
      await tapKey('pilar-air');
      expect(find.text('0,6 L'), findsOneWidget);
      await tester.runAsync(() => AppState.I.addWaterMlToday(600));
      await tester.pumpAndSettle();
      expect(find.text('1,2 L'), findsOneWidget);

      await tapKey('air-minum');
      expect(AppState.I.waterMlToday, 1450);
      await tapKey('air-catatan');
      await tapKey('water-add-600');
      expect(AppState.I.waterMlToday, 2050);
      await tapKey('lembar-urungkan');
      expect(AppState.I.waterMlToday, 1450);
      Navigator.of(tester.element(find.byKey(const Key('water-add-250'))))
          .pop();
      await tester.pumpAndSettle();
      expect(routes, isEmpty);

      for (final (room, open) in [
        ('pilar-jadwal', 'jadwal-semua'),
        ('pilar-latihan', 'latihan-semua'),
        ('pilar-fokus', 'fokus-semua'),
        ('pilar-uang', 'uang-semua'),
      ]) {
        await tapKey(room);
        await tapKey(open);
      }
      expect(routes, ['jadwal', 'workout', 'study', 'keuangan']);

      // Catat cepat selalu masuk hari ini, walau halaman Uang sedang
      // membuka bulan lain.
      final now = DateTime.now();
      AppState.I.calYear = now.year - 1;
      addTearDown(() => AppState.I.calYear = now.year);
      final before = AppState.I.txns.length;
      await tapKey('uang-10000');
      expect(AppState.I.txns.length, before + 1);
      final t = AppState.I.txns.first;
      expect(
        (t.hari, t.bln),
        (now.day, '${now.year}-${now.month.toString().padLeft(2, '0')}'),
      );
      await tapKey('uang-catatan');
      expect(find.byKey(ValueKey('uang-${t.id}')), findsOneWidget);
      await tester.tap(find.byTooltip('Hapus ${t.ket}'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(AppState.I.txns.length, before);
      await tapKey('lembar-urungkan');
      expect(AppState.I.txns.length, before + 1);
      Navigator.of(tester.element(find.byKey(ValueKey('uang-${t.id}')))).pop();
      await tester.pumpAndSettle();

      await tapKey('uang-lain');
      expect(find.byKey(const Key('money-amount')), findsOneWidget);
      Navigator.of(tester.element(find.byKey(const Key('money-amount')))).pop();
      await tester.pumpAndSettle();

      expect(errors, isEmpty);
    } finally {
      FlutterError.onError = old;
    }
  });

  for (final (width, scale) in const [
    (320.0, 1.0),
    (320.0, 2.0),
    (360.0, 1.3),
    (412.0, 1.0),
  ]) {
    testWidgets('pulau ${width.toInt()}px teks $scale: semua ruang dan '
        'lembar muat', (tester) async {
      final st = AppState.I;
      await tester.runAsync(() async {
        st.studySubjects = [
          const StudySubject(id: 1, name: 'Matematika Diskrit Lanjut'),
        ];
        await st.logStudy(1, 25);
        final day = AppState.todayKey;
        st.todos = [
          SvTask(id: 1, title: 'Bangun', date: day, timeMin: 0),
          SvTask(
            id: 2,
            title: 'Kerjakan laporan praktikum struktur data',
            note: 'Bab tiga dan empat, kirim sebelum malam lewat email dosen.',
            date: day,
            timeMin: 1439,
          ),
          SvTask(id: 3, title: 'Cuci baju', date: day),
          const SvTask(id: 4, title: 'Kemarin', date: '2020-01-01'),
        ];
        st.workoutLogs
          ..clear()
          ..add(
            WorkoutLog(
              id: 1,
              date: day,
              plan: 'jumat',
              title: 'Full body',
              sets: 18,
              totalSets: 18,
              seconds: 1500,
              kcal: 90,
            ),
          );
      });
      tester.view.physicalSize = Size(width, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(),
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(width, 2400),
              textScaler: TextScaler.linear(scale),
            ),
            child: Scaffold(body: HomePage(onNavigate: (_) {})),
          ),
        ),
      );
      for (final (room, sheet) in const [
        ('jadwal', null),
        ('air', 'air-catatan'),
        ('latihan', 'latihan-catatan'),
        ('fokus', 'fokus-atur'),
        ('uang', 'uang-catatan'),
      ]) {
        await tester.tap(find.byKey(Key('pilar-$room')));
        await tester.pumpAndSettle();
        if (sheet == null) continue;
        await tester.tap(find.byKey(Key(sheet)));
        await tester.pumpAndSettle();
        expect(find.byTooltip('Tutup'), findsOneWidget, reason: room);
        await tester.tap(find.byTooltip('Tutup'));
        await tester.pumpAndSettle();
      }

      // Tugas lampau dipindah ke hari ini, lalu bisa diurungkan.
      await tester.tap(find.byKey(const Key('pilar-jadwal')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('pilar-tertinggal')));
      await tester.pumpAndSettle();
      expect(st.leftovers, isEmpty);
      await tester.tap(find.text('Urungkan'));
      await tester.pumpAndSettle();
      expect(st.leftovers.length, 1);

      expect(tester.takeException(), isNull);
    });
  }
}
