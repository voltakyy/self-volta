import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:self_volta/data.dart';
import 'package:self_volta/pages/home/pulau_scene.dart';
import 'package:self_volta/pages/money_week_chart.dart';
import 'package:self_volta/store.dart';
import 'package:self_volta/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final st = AppState.I;

  setUpAll(() async {
    for (final f in ['Manrope', 'Fredoka']) {
      await (FontLoader(
        f,
      )..addFont(rootBundle.load('assets/fonts/$f-Variable.ttf'))).load();
    }
  });

  test('minggu membagi habis setiap bulan tanpa sisa', () {
    for (var y = 2024; y <= 2029; y++) {
      for (var mo = 1; mo <= 12; mo++) {
        final w = monthWeeks(y, mo);
        expect(w.every((r) => r.length == 7), isTrue);
        final totalDays = DateTime(y, mo + 1, 0).day;
        final days = [
          for (final r in w)
            for (final d in r)
              if (d > 0) d,
        ];
        expect(days, [for (var d = 1; d <= totalDays; d++) d]);
        expect(w.first.first, 1);
        expect(w.first.last, 7);
      }
    }
  });

  for (final (w, scale) in const [
    (320.0, 1.0),
    (320.0, 2.0),
    (360.0, 1.3),
    (412.0, 1.0),
  ]) {
    testWidgets('kolom mudah diketuk di ${w.toInt()}px teks $scale', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      // Februari 2026 pas empat minggu lebih; bulan lampau, jadi tetap.
      st.calYear = 2026;
      st.calMonth = 3;
      st.budget = 750000;
      final key = AppState.keyOf(2026, 3);
      st.txns = [
        Txn(1, 3, 'Kos', 1245484, 'kos', bln: key),
        Txn(2, 5, 'Makan', 20000, 'makan', bln: key),
        Txn(3, 5, 'Bensin', 9500, 'transport', bln: key),
      ];
      tester.view.physicalSize = Size(w, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      addTearDown(() {
        final n = DateTime.now();
        st.calYear = n.year;
        st.calMonth = n.month;
        st.txns = [];
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(),
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(w, 1400),
              textScaler: TextScaler.linear(scale),
            ),
            child: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(30),
                child: ListenableBuilder(
                  listenable: st,
                  builder: (_, _) => MoneyWeekChart(m: st.moneyOf(2026, 3)),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Bulan lampau dibuka di belanja terakhirnya.
      expect(find.text('Kamis, 5 Maret'), findsOneWidget);
      expect(find.text('Lihat 2 catatan'), findsOneWidget);
      final col = tester.getSize(find.byKey(const Key('batang-5')));
      expect(col.width, greaterThan(36));
      expect(col.height, greaterThan(180));

      // Ketuk puncak kolom yang kosong, jauh dari batangnya.
      final top = tester.getRect(find.byKey(const Key('batang-3'))).topCenter;
      await tester.tapAt(top + const Offset(0, 6));
      await tester.pumpAndSettle();
      expect(find.text('Selasa, 3 Maret'), findsOneWidget);
      expect(find.textContaining('dari rata-rata aman'), findsOneWidget);

      // Geser jari sepanjang kolom minggu 1 (1–7).
      final g = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('batang-3'))),
      );
      await g.moveBy(const Offset(24, 0));
      await tester.pump();
      await g.moveTo(tester.getCenter(find.byKey(const Key('batang-7'))));
      await tester.pump();
      await g.up();
      await tester.pumpAndSettle();
      expect(find.text('Sabtu, 7 Maret'), findsOneWidget);
      expect(find.text('Catat belanja'), findsOneWidget);

      await tester.tap(find.byKey(const Key('minggu-1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('batang-8')), findsOneWidget);
      await tester.tap(find.byKey(const Key('minggu-0')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('batang-5')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('grafik-rincian')));
      await tester.pumpAndSettle();
      expect(find.text('Bensin'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  test('huruf hias jadi huruf biasa', () {
    expect(plainLetters('🍳 𝗦𝗮𝗿𝗮𝗽𝗮𝗻 𝟬𝟱.𝟰𝟬'), '🍳 Sarapan 05.40');
    expect(plainLetters('𝐀𝐳 𝘼𝙯'), 'Az Az');
    expect(plainLetters('Café · biasa'), 'Café · biasa');
  });

  test('semua gambar pulau tersedia', () {
    final names = {
      'awan',
      'bukit',
      for (var i = 0; i <= 3; i++) 'jadwal_$i',
      'jadwal_3_on',
      for (var i = 0; i <= 10; i++) 'air_$i',
      'air_10_on',
      for (final id in Pulau.order.skip(2)) ...[id, '${id}_on'],
    };
    for (final n in names) {
      expect(File('assets/pulau/$n.webp').existsSync(), isTrue, reason: n);
    }
  });
}
