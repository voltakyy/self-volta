import 'package:flutter_test/flutter_test.dart';
import 'package:self_volta/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _k(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final now = DateTime.now();
  final today = _k(now);
  final yesterday = _k(DateTime(now.year, now.month, now.day - 1));
  final st = AppState.I;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await st.load();
    st.todos.clear();
    st.txns.clear();
    st.savings.clear();
    st.workoutLogs.clear();
    st.studySessions = [];
    st.studySubjects = [];
    st.eatenM.clear();
    st.activeDays.clear();
    st.routineMarks.clear();
    st.activities.clear();
    st.workoutDone.clear();
    st.waterMlByDate.clear();
    st.xpDay = AppState.todayKey;
    st.xpClaimed.clear();
    st.xp = 100;
    st.calYear = now.year;
    st.calMonth = now.month;
    st.recalculateStreak();
  });

  WorkoutLog log(int id) => WorkoutLog(
    id: id,
    date: today,
    plan: 'jumat',
    title: 'Full body',
    sets: 18,
    totalSets: 18,
    seconds: 1500,
    kcal: 90,
  );

  test('uang: hapus satu-satunya catatan mematikan pilar', () async {
    final id = await st.addTxn('Makan', 5000);
    expect(st.pillarsOn(today), contains('uang'));
    await st.delTxn(id);
    expect(st.pillarsOn(today), isNot(contains('uang')));
    expect(st.streak, 0);
  });

  test('uang: Urungkan hapus menyalakan pilar lagi', () async {
    final id = await st.addTxn('Makan', 5000);
    final t = st.txns.first;
    await st.delTxn(id);
    st.recalculateStreak();
    await st.restoreTxn(t);
    expect(st.pillarsOn(today), contains('uang'));
  });

  test('uang: dua catatan beruntun punya id berbeda', () async {
    final a = st.addTxn('A', 1000), b = st.addTxn('B', 2000);
    expect(await a, isNot(await b));
    await st.delTxn(await a);
    expect(st.txns, hasLength(1));
  });

  test('latihan: hapus sesi mengembalikan XP dan pilar', () async {
    await st.addWorkoutLog(log(1));
    expect(st.xp, 160);
    await st.deleteWorkoutLog(1);
    expect(st.pillarsOn(today), isNot(contains('latihan')));
    expect(st.xp, 100);
  });

  test('air: turun dari target mengembalikan XP', () async {
    await st.setWaterMlToday(st.dailyWaterMl);
    expect(st.xp, 125);
    await st.addWaterMlToday(-250);
    expect(st.pillarsOn(today), isNot(contains('air')));
    expect(st.xp, 100);
  });

  test('fokus: hapus pelajaran ikut memperbarui pilar', () async {
    await st.addStudySubject('Piano', 100);
    final s = st.studySubjects.first.id;
    await st.logStudy(s, 15);
    expect(st.pillarsOn(today), contains('fokus'));
    await st.deleteStudySubject(s);
    expect(st.pillarsOn(today), isNot(contains('fokus')));
  });

  test('jadwal: tugas yang selesai kemarin tidak ikut dihitung hari ini', () {
    // Editor menyimpan tanggal kosong untuk tugas "hari ini".
    st.todos.add(SvTask(id: 9, title: 'Lama', done: true, doneAt: yesterday));
    expect(st.todos.where((t) => st.dateOf(t) == today), isEmpty);
  });

  test(
    'jadwal: tugas kemarin yang belum selesai tetap bertanggal kemarin',
    () async {
      await st.addTodo(const SvTask(id: 10, title: 'Setor'));
      expect(st.todos.single.date, today);
    },
  );

  test(
    'jadwal: hapus tugas selesai menarik XP dan pilar, Urungkan balik',
    () async {
      await st.addTodo(SvTask(id: 71, title: 'Baca', date: today));
      await st.toggleTodo(71);
      final xp = st.xp;
      final t = st.todos.single;
      expect(st.pillarsOn(today), contains('jadwal'));
      await st.deleteTodo(71);
      expect(st.pillarsOn(today), isNot(contains('jadwal')));
      expect(st.xp, xp - t.xp);
      await st.restoreTodo(0, t);
      expect(st.pillarsOn(today), contains('jadwal'));
      expect(st.xp, xp);
    },
  );

  test('jadwal: tugas harian yang terlewat kemarin muncul hari ini', () async {
    for (final (rep, back) in [('harian', 1), ('harian', 4), ('mingguan', 7)]) {
      st.todos.clear();
      final d = DateTime(now.year, now.month, now.day - back);
      st.todos.add(SvTask(id: 81, title: 'Rutin', date: _k(d), repeat: rep));
      st.xpDay = '2000-01-01';
      expect(st.rolloverIfNewDay(), isTrue);
      final open = st.todos.where((t) => t.id != 81).toList();
      expect(open.map((t) => t.date), [today], reason: '$rep mundur $back');
      // Menyelesaikan yang kemarin tidak melahirkan salinan kedua.
      await st.toggleTodo(81);
      expect(st.todos.length, 2);
      // Membatalkannya tidak menghapus jadwal hari ini.
      await st.toggleTodo(81);
      expect(st.todos.length, 2);
    }
  });

  test('air: tambah, ubah, hapus satu catatan', () async {
    final a = (await st.logWater(250))!;
    final b = (await st.logWater(600))!;
    expect(st.waterMlToday, 850);
    await st.updateWater(b.id, 500);
    expect(st.waterMlToday, 750);
    await st.deleteWater(a.id);
    expect(st.waterMlToday, 500);
    expect(st.waterToday.single.id, b.id);
    await st.setWaterMlToday(200);
    expect(st.waterToday.single.ml, 200);
    await st.setWaterMlToday(5900);
    expect((await st.logWater(250))!.ml, 100);
    expect(await st.logWater(250), isNull);
  });

  test('fokus: ubah, hapus, urungkan sesi', () async {
    st.studySubjects = [
      const StudySubject(id: 1, name: 'Piano', targetMin: 60),
    ];
    await st.logStudy(1, 50);
    expect(st.isClaimed('fokus'), isTrue);
    await st.updateStudySession(st.studyToday.single, 45);
    expect(st.isClaimed('fokus'), isFalse);
    final x = st.studyToday.single;
    await st.deleteStudySession(x);
    expect(st.pillarsOn(today), isEmpty);
    await st.restoreStudySession(x);
    expect(st.studyMinutesOn(today), 45);
  });
}
