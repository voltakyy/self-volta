// CAPAIAN — apa yang benar-benar dikerjakan tujuh hari terakhir, dan lencana
// yang terbuka dari catatan nyata.

import 'package:flutter/material.dart';

import '../../data.dart';
import '../../services/activity_math.dart';
import '../../store.dart';
import '../../theme.dart';
import '../../ui_kit.dart';
import '../../widgets.dart';
import '../task_editor.dart' show dKey, kTodoHari, kTodoHariPendek;

typedef Badge2 = ({
  IconData icon,
  String title,
  String how,
  int now,
  int goal,
  bool done,
  String progress,
});

/// Lencana dihitung dari catatan yang ada, tidak ada yang terbuka cuma-cuma.
List<Badge2> achievementsOf(AppState st) {
  int days(String prefix) => {
    for (final m in st.eatenM.values)
      for (final e in m.entries)
        if (e.value && e.key.startsWith(prefix)) e.key,
  }.length;
  final sesi = st.workoutLogs.where((l) => !l.isStretch).length;
  final half = st.goal.target ~/ 2;
  final ideal = st.bmi >= 18.5 && st.bmi < 23;
  Badge2 b(IconData i, String t, String how, int now, int goal, String unit) => (
    icon: i,
    title: t,
    how: how,
    now: now,
    goal: goal,
    done: now >= goal,
    progress: '${now.clamp(0, goal)} dari $goal $unit',
  );
  return [
    b(Icons.flag_rounded, 'Tiga hari pertama', 'Aktif 3 hari beruntun', st.bestStreak, 3, 'hari'),
    b(Icons.local_fire_department_rounded, 'Seminggu penuh', 'Aktif 7 hari beruntun', st.bestStreak, 7, 'hari'),
    b(Icons.fitness_center_rounded, 'Rajin latihan', 'Selesaikan 10 sesi latihan', sesi, 10, 'sesi'),
    b(Icons.soup_kitchen_rounded, 'Makan teratur', 'Catat makan teratur 7 hari', days('pola_'), 7, 'hari'),
    b(Icons.water_drop_rounded, 'Cukup minum', 'Capai target air 7 hari', days('water_'), 7, 'hari'),
    b(Icons.receipt_long_rounded, 'Melek uang', 'Catat 10 transaksi', st.txns.length, 10, 'catatan'),
    (
      icon: Icons.savings_rounded,
      title: 'Celengan separuh',
      how: half > 0 ? 'Tabung ${rp(half)}' : 'Isi separuh target tabungan',
      now: st.savingTotal,
      goal: half > 0 ? half : 1,
      // Yang sudah pernah menuntaskan target tetap memegang lencananya.
      done: st.goalsDone > 0 || (half > 0 && st.savingTotal >= half),
      progress: rp(st.savingTotal),
    ),
    (
      icon: Icons.monitor_weight_rounded,
      title: 'Berat ideal',
      how: 'BMI 18,5 sampai 22,9',
      now: ideal ? 1 : 0,
      goal: 1,
      done: ideal,
      progress: 'BMI ${st.bmi.toStringAsFixed(1).replaceAll('.', ',')}',
    ),
    b(Icons.workspace_premium_rounded, 'Level lima', 'Capai level 5', st.level, 5, 'level'),
  ];
}

/// Yang dikerjakan pada satu tanggal, dari semua pilar.
List<(IconData, String, String)> _dayLog(AppState st, String key) => [
  for (final t in st.todos)
    if (t.done && (t.doneAt.isEmpty ? st.dateOf(t) : t.doneAt) == key)
      (Icons.check_circle_outline_rounded, t.title, 'Tugas'),
  for (final l in st.workoutLogsOn(key))
    (
      Icons.fitness_center_rounded,
      l.title,
      '${l.sets} set, ${(l.seconds / 60).round().clamp(1, 999)} menit',
    ),
  for (final a in st.activities)
    if (a.date == key)
      (Icons.route_rounded, a.name, '${ActivityMath.km(a.distanceM)} km'),
  for (final s in st.studySessions)
    if (s.date == key) (Icons.school_rounded, 'Fokus belajar', '${s.minutes} menit'),
];

class CapaianPage extends StatefulWidget {
  const CapaianPage({super.key});

  @override
  State<CapaianPage> createState() => _CapaianPageState();
}

class _CapaianPageState extends State<CapaianPage> {
  int _sel = 6;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AppState.I,
    builder: (context, _) {
      final st = AppState.I;
      final now = DateTime.now();
      final days = [
        for (var i = 6; i >= 0; i--) DateTime(now.year, now.month, now.day - i),
      ];
      final logs = [for (final d in days) _dayLog(st, dKey(d))];
      final peak = logs.fold<int>(1, (a, l) => l.length > a ? l.length : a);
      final total = logs.fold<int>(0, (a, l) => a + l.length);
      final badges = achievementsOf(st)
        ..sort((a, b) {
          if (a.done != b.done) return a.done ? -1 : 1;
          return (b.now / b.goal).compareTo(a.now / a.goal);
        });
      final d = days[_sel];
      final list = logs[_sel];
      return SubPage(
        title: 'Capaian',
        children: [
          Panel(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  total == 0
                      ? 'Belum ada yang tercatat'
                      : '$total hal selesai dalam 7 hari',
                  style: sv(18, w: FontWeight.w800, ls: -.5, h: 1.25),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 98 + 38 * MediaQuery.textScalerOf(context).scale(1),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (var i = 0; i < 7; i++)
                        Expanded(
                          child: Semantics(
                            button: true,
                            selected: i == _sel,
                            label:
                                '${kTodoHari[days[i].weekday]}, ${logs[i].length} selesai',
                            child: ExcludeSemantics(
                              child: GestureDetector(
                                key: Key('capaian-hari-$i'),
                                behavior: HitTestBehavior.opaque,
                                onTap: () {
                                  iosTapBuzz();
                                  setState(() => _sel = i);
                                },
                                child: _bar(
                                  logs[i].length,
                                  peak,
                                  kTodoHariPendek[days[i].weekday],
                                  i == _sel,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const Divider(height: 26),
                Text(
                  '${kTodoHari[d.weekday]}, ${d.day} ${BULAN_ID[d.month]}',
                  style: sv(14, w: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                if (list.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text(
                      'Tidak ada yang tercatat hari itu.',
                      style: sv(13.5, c: Star.mut),
                    ),
                  ),
                for (final (icon, title, sub) in list)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Icon(icon, size: 18, color: Star.star),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            title,
                            style: sv(14, w: FontWeight.w600, h: 1.3),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(sub, style: sv(12.5, c: Star.mut)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SectionTitle(
            'Lencana',
            note:
                '${badges.where((b) => b.done).length} dari ${badges.length} terbuka',
          ),
          const SizedBox(height: 6),
          Panel(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < badges.length; i++)
                  _badge(badges[i], i == badges.length - 1),
              ],
            ),
          ),
        ],
      );
    },
  );

  Widget _bar(int n, int peak, String day, bool sel) => Column(
    mainAxisAlignment: MainAxisAlignment.end,
    children: [
      if (n > 0)
        Text(
          '$n',
          style: sv(12, w: FontWeight.w700, c: sel ? Star.ink : Star.mut, tab: true),
        ),
      const SizedBox(height: 4),
      Container(
        width: 26,
        height: n == 0 ? 4 : 10 + 72 * n / peak,
        decoration: BoxDecoration(
          color: sel
              ? Star.star
              : n == 0
              ? Star.fillStrong
              : const Color(0xFFA9CFCB),
          borderRadius: BorderRadius.circular(8),
        ),
      ),
      const SizedBox(height: 6),
      FittedBox(
        child: Text(
          day,
          style: sv(
            12,
            w: sel ? FontWeight.w800 : FontWeight.w500,
            c: sel ? Star.ink : Star.mut,
          ),
        ),
      ),
    ],
  );

  Widget _badge(Badge2 b, bool last) => Container(
    margin: const EdgeInsets.only(left: 16),
    padding: const EdgeInsets.fromLTRB(0, 12, 16, 12),
    decoration: BoxDecoration(
      border: last
          ? null
          : const Border(bottom: BorderSide(color: Star.lineSoft)),
    ),
    child: Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: b.done ? Star.ink : Star.fill,
            shape: BoxShape.circle,
          ),
          child: Icon(
            b.icon,
            size: 21,
            color: b.done ? Star.workoutBright : Star.faint,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(b.title, style: sv(15, w: FontWeight.w700, h: 1.3)),
              Text(b.how, style: sv(12.5, c: Star.mut, h: 1.35)),
              if (!b.done) ...[
                const SizedBox(height: 7),
                ProgressLine(b.now / b.goal, height: 5),
                const SizedBox(height: 3),
                Text(b.progress, style: sv(12, c: Star.mut, tab: true)),
              ],
            ],
          ),
        ),
        if (b.done)
          const Icon(Icons.check_rounded, size: 20, color: Star.star),
      ],
    ),
  );
}
