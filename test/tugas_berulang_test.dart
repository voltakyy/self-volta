import 'package:flutter_test/flutter_test.dart';
import 'package:self_volta/pages/profile/capaian_page.dart';
import 'package:self_volta/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _k(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final now = DateTime.now();
  final today = _k(now);
  final yesterday = _k(DateTime(now.year, now.month, now.day - 1));
  final tomorrow = _k(DateTime(now.year, now.month, now.day + 1));
  late AppState st;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    st = AppState.I;
    await st.load();
    st.todos.clear();
    st.xp = 100;
    st.xpClaimed.clear();
  });

  test('A. hapus satu kemunculan tidak mematikan seri', () async {
    await st.addTodo(SvTask(id: 50, title: 'Lari', repeat: 'harian', date: today, timeMin: 360));
    final next = await st.skipTodo(50);
    expect(next, isNot(0));
    expect(st.todos.where((t) => t.title == 'Lari' && t.date == tomorrow), hasLength(1));
  });

  test('B. batal centang tugas kemarin tidak bisa dipakai menggandakan XP', () async {
    await st.addTodo(SvTask(id: 51, title: 'Baca', date: yesterday, done: true, doneAt: yesterday));
    st.xp = 100; // termasuk 10 XP dari tugas ini
    await st.toggleTodo(51);
    await st.toggleTodo(51);
    expect(st.xp, 100);
  });

  test('C. tugas bulanan tanggal 31 kembali ke 31', () async {
    // Jatuh tempo bulan pendek, lahir dari tugas tanggal 31.
    await st.addTodo(SvTask(id: 52, title: 'Kos', repeat: 'bulanan', date: '${now.year + 1}-01-31'));
    await st.toggleTodo(52);
    final feb = st.todos.firstWhere((t) => !t.done && t.title == 'Kos');
    await st.toggleTodo(feb.id);
    final mar = st.todos.firstWhere((t) => !t.done && t.title == 'Kos');
    expect(mar.date, '${now.year + 1}-03-31');
  });

  test('D. ubah satu tanggal: seri lanjut dengan isi lama', () async {
    final t = SvTask(id: 53, title: 'Lari', repeat: 'harian', date: today, timeMin: 360);
    await st.addTodo(t);
    await st.updateTodoOnce(t.copyWith(timeMin: 420));
    final hariIni = st.todos.firstWhere((x) => x.id == 53);
    final besok = st.todos.firstWhere((x) => x.date == tomorrow);
    expect((hariIni.timeMin, hariIni.repeat), (420, ''));
    expect((besok.timeMin, besok.repeat), (360, 'harian'));
    // Centang lalu batal tidak boleh menyeret seri asalnya.
    await st.toggleTodo(53);
    await st.toggleTodo(53);
    expect(st.todos.where((x) => x.date == tomorrow), hasLength(1));
  });

  test('E. hapus seterusnya menghentikan seri', () async {
    await st.addTodo(SvTask(id: 54, title: 'Lari', repeat: 'harian', date: today));
    await st.deleteTodo(54);
    expect(st.todos, isEmpty);
  });

  test('F. tanggal asli bulanan selamat lewat simpan dan muat', () {
    const t = SvTask(id: 1, title: 'Kos', repeat: 'bulanan', monthDay: 31);
    expect(SvTask.fromJson(t.toJson()).monthDay, 31);
    expect(SvTask.fromJson({'id': 1, 't': 'Lama'}).monthDay, 0);
  });

  test('G. lencana rentetan tetap dimiliki walau rentetan putus', () {
    st.activeDays.clear();
    for (var i = 20; i > 12; i--) {
      st.activeDays[_k(DateTime(now.year, now.month, now.day - i))] = {'uang'};
    }
    st.streak = 0;
    final b = achievementsOf(st);
    expect(b.firstWhere((x) => x.title == 'Seminggu penuh').done, isTrue);
  });
}
