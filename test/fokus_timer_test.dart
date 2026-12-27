import 'package:flutter_test/flutter_test.dart';
import 'package:self_volta/services/focus_timer.dart';
import 'package:self_volta/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final st = AppState.I, t = FocusTimer.I;

  Future<void> boot(List<String> saved) async {
    SharedPreferences.setMockInitialValues({'sv_fokus': saved});
    await st.load();
    st.studySubjects = [
      const StudySubject(id: 1, name: 'Piano', targetMin: 60),
      const StudySubject(id: 2, name: 'Fisika', targetMin: 60),
    ];
    st.studySessions = [];
    await t.load();
  }

  int at(int minutes) =>
      DateTime.now().add(Duration(minutes: minutes)).millisecondsSinceEpoch;

  test('jam tetap jalan saat aplikasi ditutup, menit penuh tercatat', () async {
    await boot(['25', '2', '${at(15)}', '1500']);
    expect(t.running, isTrue);
    expect(t.spent, inInclusiveRange(9, 10));
    expect(t.pick(1), isFalse); // pelajaran terkunci selama sesi
    final m = await t.stopAndLog();
    expect(st.studySessions.single.minutes, m);
    expect(st.studySessions.single.subjectId, 2);
    expect(t.started, isFalse);
  });

  test('sesi yang habis saat aplikasi tertutup dicatat sekali', () async {
    await boot(['25', '1', '${at(-3)}', '1500']);
    expect(st.studySessions.single.minutes, 25);
    expect(t.started, isFalse);
    await t.load();
    expect(st.studySessions.length, 1);
  });

  test(
    'jeda menahan sisa waktu, batal di bawah semenit tidak mencatat',
    () async {
      await boot(['25', '1', '0', '1500']);
      t.start();
      t.pause();
      expect(t.running, isFalse);
      expect(await t.stopAndLog(), 0);
      expect(st.studySessions, isEmpty);
      expect(t.left, 1500);
    },
  );
}
