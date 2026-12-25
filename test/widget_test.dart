import 'package:self_volta/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:self_volta/main.dart';
import 'package:self_volta/store.dart';
import 'package:self_volta/data.dart';
import 'package:self_volta/services/prayer_service.dart';
import 'package:flutter/services.dart';

void main() {
  setUpAll(() async {
    // Panaskan singleton PrayerService (timer detik) di luar FakeAsync agar
    // tidak tersisa sebagai pending timer pada test widget pertama.
    PrayerService.instance;
    // Muat font asli (Inter) seperti di HP; font bawaan test (Ahem) membuat
    // semua glyph kotak penuh sehingga memunculkan overflow palsu.
    final loader = FontLoader('Manrope')
      ..addFont(rootBundle.load('assets/fonts/Manrope-Variable.ttf'));
    await loader.load();
    await (FontLoader('Fredoka')
          ..addFont(rootBundle.load('assets/fonts/Fredoka-Variable.ttf')))
        .load();
  });

  test('centang makan format e{h}-{m} masuk hitungan paket', () async {
    SharedPreferences.setMockInitialValues({});
    final st = AppState.I;
    st.eaten.clear();
    expect(st.eatIn(0), 0);
    st.toggleEat('e1-1');
    st.toggleEat('e1-2');
    expect(st.eatIn(0), 2);
    expect(st.eatenCount, 2);
    expect(st.eatIn(1), 0);
    st.eaten.clear();
  });

  test('kalender: tiap bulan lembaran baru (bucket yyyy-MM)', () async {
    SharedPreferences.setMockInitialValues({});
    final st = AppState.I;
    final oy = st.calYear, om = st.calMonth;
    st.eaten.clear();
    st.toggleEat('e1-1');
    expect(st.eatenCount, 1);
    // Pindah bulan lain -> kosong (lembaran baru), balik -> utuh lagi.
    st.calYear = 1999;
    st.calMonth = 1;
    expect(st.eatenCount, 0);
    st.toggleEat('e5-2');
    expect(st.eatenCount, 1);
    st.calYear = oy;
    st.calMonth = om;
    expect(st.eatenCount, 1);
    expect(st.eatDay(1), 1);
    st.eaten.clear();
  });

  test('kalender: panjang bulan beneran (kabisat otomatis)', () {
    expect(AppState.daysIn(2024, 2), 29);
    expect(AppState.daysIn(2023, 2), 28);
    expect(AppState.daysIn(2026, 2), 28);
    expect(AppState.daysIn(2026, 10), 31);
    expect(AppState.daysIn(2026, 4), 30);
    expect(BULAN_ID[10], 'Oktober');
    expect(HARI_ID[DateTime(2026, 10, 11).weekday], 'Minggu');
  });

  test('keuangan: transaksi ikut bulan tampil', () async {
    SharedPreferences.setMockInitialValues({});
    final st = AppState.I;
    final oy = st.calYear, om = st.calMonth;
    st.txns.clear();
    await st.addTxn('tes bulan', 25000, hari: 5);
    expect(st.txnByDay(5), 25000);
    expect(st.txnsSel.length, 1);
    st.calYear = 1999;
    st.calMonth = 1;
    expect(st.txnByDay(5), 0);
    expect(st.txnsSel, isEmpty);
    st.calYear = oy;
    st.calMonth = om;
    expect(st.txnByDay(5), 25000);
    st.txns.clear();
    await st.save();
  });

  test('keuangan: pemasukan terpisah dari pengeluaran', () async {
    SharedPreferences.setMockInitialValues({});
    final st = AppState.I;
    st.txns.clear();
    await st.addTxn('gaji', 500000, hari: 1, kat: 'masuk');
    await st.addTxn('belanja', 25000, hari: 1, kat: 'protein');
    expect(st.totalIn, 500000);
    expect(st.totalOut, 25000);
    expect(st.txnByDay(1), 25000);
    expect(st.txnInByDay(1), 500000);
    expect(st.sisa, st.income + 500000 - 25000);
    st.txns.clear();
    await st.save();
  });

  test('ORPHAN_LATCH: hapus riwayat bumbu/beras mereset status', () async {
    SharedPreferences.setMockInitialValues({});
    final st = AppState.I;
    st.txns.clear();
    st.bumbuStock = false;
    st.bumbuBeras = false;
    st.bumbuFin = false;
    st.berasFin = false;
    st.bumbuTxnId = -1;
    st.berasTxnId = -1;
    // Beli -> tercatat + status true.
    await st.buyBumbu();
    expect(st.bumbuStock, true);
    expect(st.bumbuFin, true);
    expect(st.txns.length, 1);
    final bid = st.bumbuTxnId;
    expect(bid != -1, true);
    // Hapus riwayatnya -> status ikut reset (tidak yatim).
    await st.delTxn(bid);
    expect(st.txns, isEmpty);
    expect(st.bumbuStock, false);
    expect(st.bumbuFin, false);
    expect(st.bumbuTxnId, -1);
    // Beli ulang tercatat lagi (latch terbuka kembali).
    await st.buyBumbu();
    expect(st.txns.length, 1);
    expect(st.bumbuFin, true);
    // Varian beras.
    await st.buyBeras();
    expect(st.bumbuBeras, true);
    await st.delTxn(st.berasTxnId);
    expect(st.bumbuBeras, false);
    expect(st.berasFin, false);
    // Hapus semua mereset semuanya.
    await st.buyBumbu();
    await st.buyBeras();
    await st.clearTxns();
    expect(st.txns, isEmpty);
    expect(st.bumbuStock, false);
    expect(st.bumbuBeras, false);
    expect(st.bumbuFin, false);
    expect(st.berasFin, false);
    await st.save();
  });

  test('ORPHAN_LATCH: repair saat load + lompat ke bulan record', () async {
    SharedPreferences.setMockInitialValues({});
    final st = AppState.I;
    // Skenario yatim total: flag true tanpa record -> reset saat load.
    st.txns.clear();
    st.bumbuStock = true;
    st.bumbuFin = true;
    st.bumbuTxnId = -1;
    st.bumbuBeras = true;
    st.berasFin = true;
    st.berasTxnId = -1;
    await st.save();
    await st.load();
    expect(st.bumbuStock, false);
    expect(st.bumbuFin, false);
    expect(st.bumbuBeras, false);
    expect(st.berasFin, false);
    // Adopsi: record lama tanpa id -> id diadopsi, resolve ke bulannya.
    await st.addTxn(
      'Stok bumbu lengkap (garam+gula+bawang)',
      31000,
      kat: 'lain',
    );
    st.bumbuStock = true;
    st.bumbuFin = true;
    st.bumbuTxnId = -1;
    await st.save();
    await st.load();
    expect(st.bumbuFin, true);
    expect(st.bumbuTxnId != -1, true);
    final m = await st.resolveBumbuMonth(true);
    expect(m, st.selKey);
    // Bersih-bersih.
    st.txns.clear();
    st.bumbuStock = false;
    st.bumbuFin = false;
    st.bumbuTxnId = -1;
    st.bumbuBeras = false;
    st.berasFin = false;
    st.berasTxnId = -1;
    await st.save();
  });

  test('workout: reset manual mengosongkan checklist', () async {
    SharedPreferences.setMockInitialValues({});
    final st = AppState.I;
    st.workoutDone.clear();
    st.toggleWork('senin-0');
    st.toggleWork('rabu-1');
    expect(st.workoutDone.length, 2);
    await st.resetWorkout();
    expect(st.workoutDone, isEmpty);
    await st.save();
  });

  test(
    'ORPHAN_SHORTCUT: hapus txn bumbu lalu beli ulang muncul di Riwayat',
    () async {
      SharedPreferences.setMockInitialValues({});
      final st = AppState.I;
      st.txns.clear();
      st.bumbuStock = false;
      st.bumbuFin = false;
      st.bumbuTxnId = -1;
      st.bumbuBeras = false;
      st.berasFin = false;
      st.berasTxnId = -1;
      // 1. Beli bumbu -> tercatat di Riwayat bulan tampil.
      await st.buyBumbu();
      expect(st.txnsSel.any((t) => t.id == st.bumbuTxnId), true);
      // 2. Shortcut (+) resolve ke bulan record.
      expect(await st.resolveBumbuMonth(true), st.selKey);
      // 3. Hapus dari Riwayat -> shortcut yatim: resolve null + status reset.
      final goneId = st.bumbuTxnId;
      await st.delTxn(goneId);
      expect(st.txnsSel.any((t) => t.id == goneId), false);
      expect(st.bumbuStock, false);
      expect(st.bumbuFin, false);
      expect(await st.resolveBumbuMonth(true), isNull);
      // 4. Beli ulang -> muncul lagi di Riwayat (Riwayat berfungsi).
      await st.buyBumbu();
      expect(st.bumbuFin, true);
      expect(st.txnsSel.any((t) => t.id == st.bumbuTxnId), true);
      // Bersih-bersih.
      await st.clearTxns();
    },
  );

  testWidgets('CAL_DAY_INPUT: sheet tanggal bisa catat belanja', (
    WidgetTester tester,
  ) async {
    final st = AppState.I;
    const day = 1;
    final before = st.txnByDay(day);
    await tester.pumpWidget(const SelfVoltaApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Uang').last);
    await tester.pumpAndSettle();
    final list = find.byType(ListView).first;
    final cell = find.byKey(const Key('kalender-$day'));
    final tab = find.text('Kalender');
    for (var i = 0; i < 25 && tab.hitTestable().evaluate().isEmpty; i++) {
      await tester.drag(list, const Offset(0, -300));
      await tester.pumpAndSettle();
    }
    await tester.tap(tab);
    await tester.pumpAndSettle();
    for (var i = 0; i < 25 && cell.hitTestable().evaluate().isEmpty; i++) {
      await tester.drag(list, const Offset(0, -300));
      await tester.pumpAndSettle();
    }
    await tester.tap(cell);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('hari-catat')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('money-amount')), '12000');
    await tester.pumpAndSettle();
    final save = find.widgetWithText(FilledButton, 'Simpan pengeluaran').last;
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    // Tercatat di tanggal yang dibuka, bukan hari ini.
    expect(st.txnByDay(day), before + 12000);
    st.txns.removeWhere((t) => t.jml == 12000);
    await st.flushNow();
    await tester.pumpAndSettle(const Duration(seconds: 6));
  });

  testWidgets('kalender uang tampil di halaman Uang', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const SelfVoltaApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Uang').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('uang-atur')), findsOneWidget);
    // Kalender ada di paling bawah (sliver malas: scroll sampai label bulan).
    final list = find.byType(ListView).first;
    final cell = find.byKey(const Key('kalender-1'));
    final tab = find.text('Kalender');
    for (var i = 0; i < 25 && tab.hitTestable().evaluate().isEmpty; i++) {
      await tester.drag(list, const Offset(0, -400));
      await tester.pumpAndSettle();
    }
    await tester.tap(tab);
    await tester.pumpAndSettle();
    expect(cell, findsOneWidget);
    final last = AppState.daysIn(AppState.I.calYear, AppState.I.calMonth);
    expect(find.byKey(Key('kalender-$last')), findsOneWidget);
  });

  testWidgets('SELF VOLTA boots to Beranda', (WidgetTester tester) async {
    await tester.pumpWidget(const SelfVoltaApp());
    await tester.pumpAndSettle();
    expect(find.text('SELF VOLTA'), findsWidgets);
    expect(find.textContaining('hari beruntun'), findsOneWidget);
  });

  testWidgets('semua halaman ke-render tanpa exception', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const SelfVoltaApp());
    await tester.pumpAndSettle();

    Future<void> viaNav(String label, String judul) async {
      await tester.tap(find.text(label).last); // nama pilar ada di Beranda juga
      await tester.pumpAndSettle();
      expect(find.textContaining(judul), findsWidgets);
    }

    await viaNav('Latihan', 'Kalistenik di kamar, tanpa alat.');
    await viaNav('Beranda', 'hari beruntun');
    await viaNav('Uang', 'Uang');
    await viaNav('Makan', 'Dapur');

    Finder drawerItem(String label) =>
        find.descendant(of: find.byType(Drawer), matching: find.text(label));

    Future<void> openDrawer() async {
      await tester.tap(find.byIcon(Icons.menu_rounded).first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
    }

    Future<void> viaDrawer(
      String item,
      String judul, {
      bool mayRepeat = false,
    }) async {
      await openDrawer();
      final scrollable = find.descendant(
        of: find.byType(Drawer),
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        drawerItem(item),
        120,
        scrollable: scrollable,
      );
      await tester.ensureVisible(drawerItem(item).last);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(drawerItem(item).last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(
        find.textContaining(judul),
        mayRepeat ? findsWidgets : findsOneWidget,
      );
    }

    await viaDrawer('Beranda', 'hari beruntun');
    await viaDrawer('Jadwal Harian', 'Jadwal Harian', mayRepeat: true);
    await viaDrawer('Fokus belajar', 'Fokus belajar', mayRepeat: true);
    await viaDrawer('Latihan', 'Kalistenik di kamar, tanpa alat.');
    await viaDrawer('Choice Plan', 'Sesi latihan yang kamu susun sendiri.');
    await viaDrawer('Jadwal makan & resep', 'Dapur');
    await viaDrawer('Kombinasi paket', 'Belum ada paket dipilih');
    await viaDrawer('Booster berat badan', 'Catat booster hari ini');
    await viaDrawer('Tips masak cepat', 'Saat memasak');
    await viaDrawer('Tabungan piano', 'Tabungan piano', mayRepeat: true);
    await viaDrawer('Panduan', 'Pilih bagian yang ingin kamu pahami.');
  });

  testWidgets('panduan masak planning bisa dibuka', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const SelfVoltaApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Makan').last);
    await tester.pumpAndSettle();
    final btn = find.text('Resep lengkap');
    final list = find.byType(ListView).first;
    for (var i = 0; i < 30 && btn.hitTestable().evaluate().isEmpty; i++) {
      await tester.drag(list, const Offset(0, -400));
      await tester.pumpAndSettle();
    }
    await tester.tap(btn.hitTestable().first);
    await tester.pumpAndSettle();
    expect(find.text('Panduan Masak 15 Menit'), findsOneWidget);
  });

  testWidgets('shortcut Booster tidak menghancurkan shell', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const SelfVoltaApp());
    await tester.pumpAndSettle();
    expect(find.textContaining('hari beruntun'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.menu_rounded).first);
    await tester.pumpAndSettle();
    final scrollable = find.descendant(
      of: find.byType(Drawer),
      matching: find.byType(Scrollable),
    );
    final item = find.descendant(
      of: find.byType(Drawer),
      matching: find.text('Booster berat badan'),
    );
    await tester.scrollUntilVisible(item, 200, scrollable: scrollable);
    await tester.tap(item);
    await tester.pumpAndSettle();

    // halaman Booster tampil...
    expect(find.text('Catat booster hari ini'), findsOneWidget);
    // ...DAN shell tetap hidup: bottom nav + tombol drawer masih ada.
    expect(find.text('Uang'), findsOneWidget);
    expect(find.byIcon(Icons.menu_rounded).first, findsOneWidget);
  });

  testWidgets('tab bawah Planning <-> Beranda tetap di shell', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const SelfVoltaApp());
    await tester.pumpAndSettle();
    expect(find.textContaining('hari beruntun'), findsOneWidget);

    // Beranda -> Planning via tab bawah.
    await tester.tap(find.text('Makan').last);
    await tester.pumpAndSettle();
    expect(find.text('Dapur'), findsOneWidget);

    // Planning -> Beranda via tab bawah.
    await tester.tap(find.text('Beranda').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('hari beruntun'), findsOneWidget);

    // Shell tetap hidup.
    expect(find.text('Uang'), findsWidgets);
    expect(find.byIcon(Icons.menu_rounded).first, findsOneWidget);
  });

  testWidgets('jadwal pengingat latihan bisa diatur dari halaman Latihan', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final st = AppState.I;
    st.workoutReminderOn = true;
    st.workoutReminderDays = {1, 3, 5};
    st.workoutReminderMin = 16 * 60 + 30;

    await tester.pumpWidget(const SelfVoltaApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Latihan').last);
    await tester.pumpAndSettle();

    final btn = find.byKey(const Key('workout-reminder-btn'));
    expect(btn, findsOneWidget);
    await tester.tap(btn);
    await tester.pumpAndSettle();

    // Sheet pengaturan: hari + jam + switch.
    expect(find.text('Pengingat latihan'), findsOneWidget);
    expect(find.text('Hari latihan'), findsOneWidget);
    expect(find.text('Jam pengingat'), findsOneWidget);

    // User menambah hari Selasa: jadwal langsung tersimpan.
    await tester.tap(find.byKey(const Key('hari-latihan-2')));
    await tester.pumpAndSettle();
    expect(st.workoutReminderDays.contains(2), true);

    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(st.workoutReminderOn, false);

    await tester.tap(find.text('Selesai'));
    await tester.pumpAndSettle();
    expect(find.text('Hari latihan'), findsNothing);

    // Kembalikan default agar test lain tidak terpengaruh.
    st.workoutReminderOn = true;
    st.workoutReminderDays = {1, 3, 5};
    st.workoutReminderMin = 16 * 60 + 30;
  });

  test(
    'ThousandsSeparatorInputFormatter: format angka dengan titik ribuan',
    () {
      expect(ThousandsSeparatorInputFormatter.format('50000'), '50.000');
      expect(ThousandsSeparatorInputFormatter.format('1500000'), '1.500.000');
      expect(ThousandsSeparatorInputFormatter.format('250'), '250');
      expect(ThousandsSeparatorInputFormatter.format(''), '');
      expect(ThousandsSeparatorInputFormatter.format('abc12345xyz'), '12.345');
    },
  );
}
