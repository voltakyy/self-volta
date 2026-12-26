import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as codec;
import 'package:self_volta/pages/profile_page.dart';
import 'package:self_volta/pages/tabungan/lembar.dart';
import 'package:self_volta/pages/tabungan_page.dart';
import 'package:self_volta/store.dart';
import 'package:self_volta/theme.dart';
import 'package:self_volta/widgets/photo_crop.dart';
import 'package:self_volta/widgets/sv_cover.dart';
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

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    st.txns.clear();
    st.savings.clear();
    st.goal = const SavingGoal();
    st.cover = null;
    st.xpClaimed.clear();
    st.xpDay = AppState.todayKey;
    final n = DateTime.now();
    st.calYear = n.year;
    st.calMonth = n.month;
  });

  group('logika', () {
    test('target bebas, setor, dan sisa', () async {
      await st.setGoal(const SavingGoal(name: 'Laptop', target: 7250000));
      await st.depositSaving(250000);
      expect(st.savingTotal, 250000);
      expect(st.savingLeft, 7000000);
      await st.setGoal(const SavingGoal(target: 200000));
      expect(st.savingReached, isTrue);
      expect(st.savingFrac, 1);
      expect(st.savingLeft, 0);
    });

    test('ambil jadi uang pegangan, budget belanja tidak bergeser', () async {
      final a = st.moneyNow;
      await st.depositSaving(100000);
      final w = (await st.withdrawSaving(40000, toCash: true))!;
      expect(st.savingTotal, 60000);
      expect(st.moneyNow.onHand, a.onHand - 60000);
      expect(st.moneyNow.spent, a.spent);
      expect(st.moneyNow.allowance, a.allowance);
      expect(await st.deleteSaving(w.id), isTrue);
      expect(st.savingTotal, 100000);
      expect(st.moneyNow.onHand, a.onHand - 100000);
    });

    test('langsung dipakai tidak menyentuh uang pegangan', () async {
      await st.depositSaving(100000);
      final before = st.moneyNow.onHand;
      await st.withdrawSaving(100000, toCash: false, note: 'Sepatu');
      expect(st.savingTotal, 0);
      expect(st.moneyNow.onHand, before);
      expect(st.txns.length, 1);
    });

    test('tidak bisa mengambil lebih, tidak bisa membuat isi minus', () async {
      final d = (await st.depositSaving(50000))!;
      expect(await st.withdrawSaving(50001, toCash: true), isNull);
      expect(await st.withdrawSaving(0, toCash: true), isNull);
      await st.withdrawSaving(30000, toCash: true);
      expect(await st.deleteSaving(d.id), isFalse);
      expect(st.savingAllows(d, amt: 29999), isFalse);
      expect(st.savingAllows(d, amt: 30000), isTrue);
      expect(st.savingTotal, 20000);
    });

    test('hapus lalu urungkan memulihkan isi, uang, dan XP', () async {
      final xp = st.xp;
      final d = (await st.depositSaving(50000))!;
      expect(st.xp, xp + 20);
      final t = st.txns.single;
      await st.deleteSaving(d.id);
      expect(st.xp, xp);
      expect(st.txns, isEmpty);
      await st.restoreSaving(d, t);
      expect(st.xp, xp + 20);
      expect(st.savingTotal, 50000);
      expect(st.txns.length, 1);
    });

    test('ubah catatan uang ikut mengubah celengan', () async {
      await st.depositSaving(50000);
      final t = st.txns.single;
      await st.updateTxn(t.id, ket: 'Bonus', jml: 75000, hari: 1, kat: 'makan');
      expect(st.txns.single.isSaving, isTrue);
      final e = st.savings.single;
      expect((e.amt, e.note, e.day!.day), (75000, 'Bonus', 1));
    });

    test('target tuntas dihitung hanya saat celengan penuh dipakai', () async {
      await st.setGoal(const SavingGoal(target: 100000));
      await st.depositSaving(90000);
      await st.withdrawSaving(10000, toCash: false);
      expect(st.goalsDone, 0);
      await st.depositSaving(20000);
      await st.withdrawSaving(100000, toCash: false);
      expect(st.goalsDone, 1);
    });

    test('data piano lama terbaca dengan target lamanya', () async {
      await st.importJson({
        'xp': 1,
        'txns': [
          {
            'id': 5,
            'hari': 3,
            'ket': 'Tabungan piano',
            'jml': 75000,
            'kat': 'tabungan',
            'bln': '2026-12',
          },
        ],
        'piano': [
          {'id': 6, 'week': 1, 'amt': 75000, 'date': '3-12-2026', 'txn': 5},
        ],
      });
      expect(st.savingTotal, 75000);
      expect(st.goal.target, 1500000);
      expect(st.txns.single.ket, 'Tabungan');
      // Target yang sengaja dihapus tidak muncul lagi.
      await st.setGoal(const SavingGoal());
      await st.importJson(st.toJson());
      expect(st.goal.isSet, isFalse);
    });

    test('gabung cadangan menjaga kaitan setoran dan tidak dobel', () async {
      await st.setGoal(const SavingGoal(name: 'Mudik', target: 900000));
      await st.depositSaving(40000);
      final file = st.toJson();
      final copy = {
        ...file,
        'txns': [for (final t in st.txns) t.toJson()],
        'piano': [for (final d in st.savings) d.toJson()],
        'goal': st.goal.toJson(),
      };
      await st.mergeJson(copy);
      expect(st.savings.length, 1); // sudah ada, tidak masuk dua kali
      st.txns.clear();
      st.savings.clear();
      st.goal = const SavingGoal();
      await st.mergeJson(copy);
      expect(st.goal.name, 'Mudik');
      await st.delTxn(st.txns.single.id);
      expect(st.savings, isEmpty);
    });

    test('rencana mingguan dan perkiraan', () {
      final now = DateTime(2026, 12, 26);
      expect(weeklyNeed(100000, DateTime(2027, 1, 9), now), 50000);
      expect(weeklyNeed(100000, DateTime(2026, 12, 26), now), 100000);
      expect(weeklyNeed(100000, DateTime(2026, 12, 25), now), isNull);
      final log = [
        const SavingEntry(1, 50000, '6-12-2026'),
        const SavingEntry(2, 50000, '20-12-2026'),
      ];
      expect(savingEta(log, 100000, now), DateTime(2027, 1, 15));
      expect(savingEta(log.sublist(1), 100000, now), isNull);
      expect(quickSavings(1500000), [20000, 50000, 100000]);
      expect(quickSavings(0), [10000, 20000, 50000]);
      expect(quickSavings(10000), [5000, 10000, 20000]);
      expect(quickSavings(1000000000), [1000000, 2000000, 5000000]);
      expect(rpShort(1125000), '1,13 jt');
      expect(rpShort(750000), '750 rb');
      expect(rpShort(100000), '100 rb');
    });
  });

  Widget app(Widget page, Size size, double scale) => MaterialApp(
    theme: buildTheme(),
    home: MediaQuery(
      data: MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
      child: Scaffold(body: page),
    ),
  );

  for (final (w, scale) in const [
    (320.0, 1.0),
    (320.0, 2.0),
    (360.0, 1.3),
    (412.0, 1.0),
  ]) {
    testWidgets('alur penuh di ${w.toInt()}px teks $scale', (tester) async {
      final size = Size(w, 1800);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app(const TabunganPage(), size, scale));

      Future<void> tap(Finder f) async {
        // Babinya terus bergerak, jadi tidak menunggu sampai diam.
        if (f.evaluate().isEmpty) {
          final list = tester.state<ScrollableState>(
            find.byType(Scrollable).first,
          );
          list.position.jumpTo(0);
          await tester.pump();
          await tester.scrollUntilVisible(
            f,
            250,
            scrollable: find.byType(Scrollable).first,
          );
        }
        await tester.ensureVisible(f);
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tap(f);
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      await tap(find.byKey(const Key('target-ubah')));
      await tap(find.byKey(const Key('target-simpan')));
      expect(find.textContaining('paling kecil'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('target-nama')), 'Sepeda');
      await tester.enterText(find.byKey(const Key('target-jumlah')), '80000');
      await tap(find.byKey(const Key('target-simpan')));
      expect(st.goal.target, 80000);

      await tap(find.byKey(const Key('setor-2'))); // 20 rb
      expect(st.savingTotal, 20000);
      expect(find.text('Sudah 25% dari target'), findsOneWidget);
      await tap(find.text('Urungkan'));
      expect(st.savingTotal, 0);
      for (var i = 0; i < 4; i++) {
        await tap(find.byKey(const Key('setor-2')));
      }
      expect(st.savingReached, isTrue);

      await tap(find.byKey(const Key('celengan-pecah')));
      await tap(find.byKey(const Key('ambil-simpan')));
      expect(st.savingTotal, 0);
      expect(st.goal.isSet, isFalse);
      expect(st.goalsDone, 1);
      await tap(find.text('Urungkan'));
      expect(st.savingTotal, 80000);
      expect(st.goal.name, 'Sepeda');

      // Melebihi uang pegangan: ditanya dulu, tidak langsung tercatat.
      st.income = 1000;
      await st.setGoal(const SavingGoal(target: 5000000));
      await tester.pumpAndSettle();
      await tap(find.byKey(const Key('setor-1')));
      expect(find.text('Uang pegangan tidak cukup'), findsOneWidget);
      await tap(find.text('Batal'));
      expect(st.savingTotal, 80000);
      await tap(find.byKey(const Key('tabung-pegangan')));
      expect(find.textContaining('saldo utama di halaman Uang'), findsWidgets);
      expect(tester.takeException(), isNull);
      st.income = 900000;
    });
  }

  testWidgets('banner dari galeri tampil di Profil dan Tabungan', (
    tester,
  ) async {
    const size = Size(390, 1600);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final old = pickImageBytes;
    addTearDown(() => pickImageBytes = old);
    // Foto potret, jauh dari perbandingan banner.
    pickImageBytes = () async => Uint8List.fromList(
      codec.encodePng(
        codec.fill(
          codec.Image(width: 300, height: 700),
          color: codec.ColorRgb8(200, 40, 40),
        ),
      ),
    );
    Future<void> settle() async {
      for (var i = 0; i < 12; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 80)),
        );
        await tester.pump(const Duration(milliseconds: 120));
      }
    }

    await tester.pumpWidget(app(ProfilePage(onNavigate: (_) {}), size, 1));
    await tester.tap(find.byKey(const Key('banner')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('banner-galeri')));
    await settle();
    await tester.tap(find.byKey(const Key('potong-simpan')));
    await settle();

    final img = codec.decodeJpg(st.cover!)!;
    expect(img.width, 1200);
    expect(img.width / img.height, closeTo(SvCover.aspect, .01));
    final px = img.getPixel(600, 270);
    expect(px.r, greaterThan(170));
    expect(px.b, lessThan(80));
    expect(st.exportJson(), contains('"cover"'));

    await tester.pumpWidget(app(const TabunganPage(), size, 1));
    await tester.pump();
    expect(
      find.descendant(of: find.byType(SvCover), matching: find.byType(Image)),
      findsOneWidget,
    );
    // Bisa dimuat ulang dari penyimpanan, dan dikembalikan ke bawaan.
    await tester.runAsync(st.load);
    expect(st.cover, isNotNull);
    await tester.runAsync(() => st.setCover(null));
    await tester.runAsync(st.load);
    expect(st.cover, isNull);
  });
}
