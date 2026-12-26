// Aturan v1.5: uang satu sumber, dua nada sholat terpisah, catatan latihan,
// Choice Plan, foto profil, kalkulator.

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:self_volta/pages/money_calc.dart';
import 'package:self_volta/services/todo_notifications.dart';
import 'package:self_volta/store.dart';
import 'package:self_volta/workout/workout_data.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final st = AppState.I;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    st.txns.clear();
    st.savings.clear();
    st.workoutLogs.clear();
    final n = DateTime.now();
    st.calYear = n.year;
    st.calMonth = n.month;
  });

  MoneyMonth month({int spent = 0, int today = 0, int day = 11, int saved = 0}) =>
      MoneyMonth(
        year: 2026,
        month: 11,
        budget: 600000,
        income: 1000000,
        spent: spent,
        received: 0,
        saved: saved,
        spentToday: today,
        day: day,
        isCurrent: true,
        byCategory: const {},
        perDay: List.filled(30, 0),
      );

  group('Uang', () {
    test('jatah harian = sisa budget dibagi sisa hari, terkunci seharian', () {
      // Tanggal 11 dari 30: 20 hari tersisa, sisa budget 400 ribu.
      expect(month(spent: 200000).allowance, 20000);
      // Belanja hari ini mengurangi sisa, bukan menggeser jatahnya.
      final m = month(spent: 215000, today: 15000);
      expect(m.allowance, 20000);
      expect(m.leftToday, 5000);
      // Besok jatah naik karena hari ini hemat.
      expect(month(spent: 215000, day: 12).allowance, 20263);
    });

    test('budget jebol: jatah nol, bukan minus', () {
      final m = month(spent: 700000);
      expect(m.allowance, 0);
      expect(m.over, isTrue);
    });

    test('tabungan mengurangi pegangan tetapi bukan belanja', () async {
      final before = st.moneyNow;
      await st.depositSaving(50000);
      final after = st.moneyNow;
      expect(after.spent, before.spent);
      expect(after.allowance, before.allowance);
      expect(after.saved, before.saved + 50000);
      expect(after.onHand, before.onHand - 50000);
      // Menghapus catatannya ikut membatalkan setoran.
      await st.delTxn(st.txns.last.id);
      expect(st.savings, isEmpty);
      expect(st.moneyNow.saved, before.saved);
    });

    test('kalkulator', () {
      expect(evalMoney('2×3000+500'), 6500);
      expect(evalMoney('(10000-2500)÷2'), 3750);
      expect(evalMoney('5000+'), isNull);
      expect(evalMoney('10÷0'), isNull);
    });
  });

  group('Nada sholat', () {
    test('dua nada tidak saling menimpa', () async {
      await st.setPrayerSound('adzan_madinah', before: false);
      await st.setPrayerSound('ding', before: true);
      expect(st.prayerNotifSound, 'adzan_madinah');
      expect(st.prayerPreSound, 'ding');
      expect(TodoNotif.prayerAtTime.sound, 'adzan_madinah');
      expect(TodoNotif.prayerBefore.sound, 'ding');
    });

    test('10 menit sebelum tidak pernah menerima adzan', () async {
      await st.setPrayerSound('chime', before: true);
      for (final adzan in AppState.prayerSounds.where(
        (s) => s.startsWith('adzan'),
      )) {
        await st.setPrayerSound(adzan, before: true);
        expect(st.prayerPreSound, 'chime');
      }
    });

    test('data lama tanpa nada H-10 memakai nada pendek', () async {
      final json = jsonDecode(jsonEncode(st.toJson())) as Map<String, dynamic>
        ..removeWhere((k, _) => k.startsWith('prayerPre'));
      await st.importJson(json);
      expect(st.prayerPreSound.startsWith('adzan'), isFalse);
      expect(st.prayerPreOn, isTrue);
    });
  });

  group('Latihan', () {
    test('catatan sesi selamat dari simpan dan muat ulang', () async {
      await st.addWorkoutLog(
        WorkoutLog(
          id: 7,
          date: AppState.todayKey,
          plan: 'choice',
          title: 'Dada',
          sets: 9,
          totalSets: 9,
          seconds: 900,
          kcal: 90,
        ),
      );
      await st.flushNow();
      st.workoutLogs.clear();
      await st.load();
      expect(st.workoutLogs.single.sets, 9);
    });

    test('durasi Choice Plan dipatuhi, set tetap 1 sampai 3', () {
      for (final f in kChoiceFocus) {
        final base = [
          for (final m in kMoves
              .where((m) => f.group == null || m.group == f.group)
              .take(4))
            PlanItem.of(m.id),
        ];
        if (base.isEmpty) continue;
        for (final target in [10, 15, 20, 30]) {
          final out = fitToMinutes(base, target, f.id);
          expect(out, isNotEmpty);
          expect(
            planMinutes(out),
            lessThanOrEqualTo(target),
            reason: '${f.id} $target',
          );
          expect(
            out.every((e) => e.sets >= 1 && e.sets <= kMaxChoiceSets),
            isTrue,
          );
          expect(out.map((e) => e.move).toSet().length, out.length);
        }
      }
    });

    test('semua gerakan di program ada datanya', () {
      final ids = kMoves.map((m) => m.id).toSet();
      expect(ids.length, kMoves.length);
      for (final p in [...kProgram, ...kFocusPlans, ...kStretchPlans]) {
        for (final e in p.items) {
          expect(ids, contains(e.move), reason: p.id);
        }
      }
    });
  });

  test('foto profil ikut cadangan dan kembali saat dipulihkan', () async {
    final img = Uint8List.fromList(List.generate(64, (i) => i));
    await st.setAvatar(img);
    final backup = jsonDecode(st.exportJson());
    await st.setAvatar(null);
    expect(st.avatar, isNull);
    await st.importJson(backup as Map<String, dynamic>);
    expect(st.avatar, img);
    await st.setAvatar(null);
  });

  group('Rentetan hari aktif', () {
    String key(int ago) {
      final n = DateTime.now();
      final d = DateTime(n.year, n.month, n.day - ago);
      return d.toIso8601String().substring(0, 10);
    }

    void reset(List<int> ago) {
      st.todos = [];
      st.eatenM.clear();
      st.studySessions = [];
      st.activities = [];
      st.workoutDone.clear();
      st.activeDays = {};
      st.xpClaimed.clear();
      st.routineMarks = [
        for (final a in ago) RoutineMark(date: key(a), taskId: 0, title: 'x'),
      ];
      st.recalculateStreak();
    }

    test('hari ini kosong tidak memutus, kemarin kosong memutus', () {
      reset([1, 2, 3]);
      expect(st.streak, 3);
      expect(st.activeToday, isFalse);
      reset([2, 3, 4]);
      expect(st.streak, 0);
      expect(st.bestStreak, 3);
    });

    test('semua pilar terhitung, termasuk uang dan fokus', () async {
      reset([1]);
      await st.addTxn('Makan', 10000);
      expect(st.pillarsOn(key(0)), {'uang'});
      expect(st.streak, 2);
      final xp = st.xp;
      await st.logStudy(1, 50);
      await st.logStudy(1, 50);
      expect(st.pillarsOn(key(0)), {'uang', 'fokus'});
      expect(st.xp, xp + 25, reason: 'XP fokus sekali sehari');
    });

    test('membatalkan centang hari ini membatalkan harinya', () async {
      reset([1]);
      st.todos = [const SvTask(id: 5, title: 'a', cat: 'Umum')];
      await st.toggleTodo(5);
      expect(st.streak, 2);
      await st.toggleTodo(5);
      expect(st.streak, 1);
    });

    test('menghapus tugas lama tidak memutus rentetan', () {
      reset([]);
      st.todos = [
        SvTask(id: 6, title: 'b', cat: 'Umum', done: true, doneAt: key(1)),
      ];
      st.recalculateStreak();
      st.todos = [];
      expect(st.recalculateStreak(), 1);
    });
  });
}
