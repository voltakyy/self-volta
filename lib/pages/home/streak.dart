// Rentetan hari aktif dan level: ringkasan di Beranda + lembar penjelasannya.

import 'package:flutter/material.dart';

import '../../store.dart';
import '../../theme.dart';
import '../../ui_kit.dart';
import 'pulau_scene.dart';

const kFlame = Color(0xFFFF8A1F);

const _dayShort = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];

String _key(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Pilar yang targetnya tercapai hari ini: bendanya di pulau menyala.
/// Lebih ketat daripada hitungan rentetan, yang cukup satu catatan apa saja.
Map<String, bool> pillarsLit(AppState st) {
  final on = st.pillarsOn(AppState.todayKey);
  final tasks = st.todos.where((t) => st.dateOf(t) == AppState.todayKey);
  return {
    'jadwal': tasks.isEmpty
        ? on.contains('jadwal')
        : tasks.every((t) => t.done),
    'air': on.contains('air'),
    'latihan': on.contains('latihan'),
    'fokus': st.studyMinutesOn(AppState.todayKey) >= AppState.studyDailyTarget,
    'uang': on.contains('uang'),
  };
}

/// Kalimat status hari ini, dipakai di Beranda dan di lembar penjelasan.
String streakStatus(AppState st) {
  final n = pillarsLit(st).values.where((x) => x).length;
  if (n == 5) return 'Pulau menyala penuh!';
  if (st.activeToday) return 'Hari ini aman, $n dari 5 menyala';
  return st.streak > 0
      ? 'Satu catatan hari ini menjaga rentetanmu'
      : 'Mulai dengan satu catatan hari ini';
}

class Flame extends StatelessWidget {
  final double size;
  final bool lit;
  const Flame({super.key, required this.size, required this.lit});
  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size(size * .8, size), painter: _FlamePainter(lit));
}

class _FlamePainter extends CustomPainter {
  final bool lit;
  const _FlamePainter(this.lit);

  @override
  void paint(Canvas canvas, Size s) {
    Path flame(double k) {
      final w = s.width, h = s.height;
      Offset o(double x, double y) =>
          Offset(w * (.5 + (x - .5) * k), h * (1 - (1 - y) * k));
      void c(Path p, Offset a, Offset b, Offset d) =>
          p.cubicTo(a.dx, a.dy, b.dx, b.dy, d.dx, d.dy);
      final p = Path()..moveTo(o(.56, 0).dx, o(.56, 0).dy);
      c(p, o(.62, .22), o(1, .36), o(1, .66));
      c(p, o(1, .88), o(.78, 1), o(.5, 1));
      c(p, o(.22, 1), o(0, .88), o(0, .64));
      c(p, o(0, .46), o(.12, .36), o(.2, .26));
      c(p, o(.24, .38), o(.3, .42), o(.36, .42));
      c(p, o(.46, .32), o(.4, .12), o(.56, 0));
      return p..close();
    }

    canvas
      ..drawPath(
        flame(1),
        Paint()..color = lit ? kFlame : const Color(0xFF5A6284),
      )
      ..drawPath(
        flame(.52),
        Paint()
          ..color = lit ? const Color(0xFFFFE08A) : const Color(0xFF7D86AB),
      );
  }

  @override
  bool shouldRepaint(_FlamePainter o) => o.lit != lit;
}

/// Kepala pulau: rentetan, level, dan tujuh lampu hari yang digantung.
class StreakStrip extends StatelessWidget {
  final DateTime now;
  const StreakStrip({super.key, required this.now});

  @override
  Widget build(BuildContext context) {
    final st = AppState.I;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 14, 6),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  button: true,
                  label:
                      '${st.streak} hari beruntun. ${streakStatus(st)}. Ketuk untuk penjelasan.',
                  excludeSemantics: true,
                  child: InkWell(
                    key: const Key('pilar-streak'),
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => showStreakSheet(context),
                    child: Row(
                      children: [
                        Flame(size: 52, lit: st.activeToday),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  '${st.streak} hari beruntun',
                                  style: fr(26, w: 700, c: Colors.white),
                                ),
                              ),
                              Text(
                                streakStatus(st),
                                style: fr(15, c: Colors.white),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              _level(context, st),
            ],
          ),
        ),
        _lamps(st),
      ],
    );
  }

  Widget _level(BuildContext context, AppState st) => Semantics(
    button: true,
    label: 'Level ${st.level}, ${st.xpInLevel} dari ${st.targetXpInLevel} XP',
    excludeSemantics: true,
    child: InkResponse(
      key: const Key('pilar-level'),
      onTap: () => showStreakSheet(context),
      child: SizedBox.square(
        dimension: 62,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
            ),
            CircularProgressIndicator(
              value: st.levelProgress,
              strokeWidth: 5,
              strokeAlign: BorderSide.strokeAlignInside,
              color: Pulau.gold,
              backgroundColor: Colors.white,
            ),
            Padding(
              padding: const EdgeInsets.all(11),
              child: FittedBox(
                child: Column(
                  children: [
                    Text('Level', style: fr(13, h: 1.05)),
                    Text('${st.level}', style: fr(23, w: 700, h: 1.05)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _lamps(AppState st) {
    const dip = 22.0;
    return CustomPaint(
      painter: const _WirePainter(dip),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(9, 0, 9, 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: Builder(
                  builder: (_) {
                    final d = DateTime(now.year, now.month, now.day - 6 + i);
                    final x = (i + .5) / 7;
                    final on = st.pillarsOn(_key(d)).isNotEmpty;
                    return Padding(
                      padding: EdgeInsets.only(top: 4 * dip * x * (1 - x)),
                      child: Semantics(
                        label:
                            '${_dayShort[d.weekday - 1]}, ${on ? 'ada catatan' : 'kosong'}',
                        excludeSemantics: true,
                        child: Column(
                          children: [
                            DayBulb(size: 40, on: on, today: i == 6),
                            const SizedBox(height: 2),
                            FittedBox(
                              child: Text(
                                _dayShort[d.weekday - 1],
                                style: fr(
                                  14,
                                  w: i == 6 ? 700 : 500,
                                  c: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _WirePainter extends CustomPainter {
  final double dip;
  const _WirePainter(this.dip);
  @override
  void paint(Canvas c, Size s) => c.drawPath(
    Path()
      ..moveTo(0, 2)
      ..quadraticBezierTo(s.width / 2, 2 + dip * 2, s.width, 2),
    Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3,
  );
  @override
  bool shouldRepaint(_WirePainter o) => false;
}

const _pillarInfo = {
  'jadwal': 'Semua tugas hari ini selesai',
  'air': 'Capai target minum',
  'latihan': 'Selesaikan satu sesi atau rekam aktivitas',
  'fokus': 'Belajar ${AppState.studyDailyTarget} menit',
  'uang': 'Catat satu pemasukan atau pengeluaran',
};

Future<void> showStreakSheet(BuildContext context) =>
    showSvSheet(context, (_) => const _StreakSheet());

class _StreakSheet extends StatelessWidget {
  const _StreakSheet();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AppState.I,
    builder: (context, _) {
      final st = AppState.I;
      final now = DateTime.now();
      final today = st.pillarsOn(AppState.todayKey);
      final lit = pillarsLit(st);
      // Empat minggu, Senin sampai Minggu, berakhir di minggu ini.
      final first = DateTime(now.year, now.month, now.day - now.weekday - 20);
      final xp = <(String, String, bool)>[
        (
          'Tugas di Jadwal',
          'sesuai tugasnya',
          st.xpClaimed.keys.any((k) => k.startsWith('todo_')),
        ),
        (
          'Kebiasaan di Beranda',
          '25 XP',
          today.contains('jadwal') && _habit(st, now),
        ),
        (
          'Sesi latihan',
          '20 sampai 60 XP',
          const [
            'sesi_program',
            'choice_plan',
            'sesi_fokus',
            'stretch',
          ].any(st.isClaimed),
        ),
        ('Target air minum', '25 XP', st.isClaimed('air')),
        (
          'Fokus ${AppState.studyDailyTarget} menit',
          '25 XP',
          st.isClaimed('fokus'),
        ),
        ('Catat uang', '15 XP', st.isClaimed('catat_uang')),
        ('Menabung', '20 XP', st.isClaimed('tabung')),
      ];
      return SheetFrame(
        title: '${st.streak} hari beruntun',
        subtitle: streakStatus(st),
        children: [
          Row(
            children: [
              Expanded(child: _fact('Terpanjang', '${st.bestStreak} hari')),
              Expanded(
                child: _fact(
                  'Target berikutnya',
                  '${st.streakGoal} hari, ${st.streakGoal - st.streak} lagi',
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text('Empat minggu terakhir', style: sv(15, w: FontWeight.w800)),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final d in _dayShort)
                Expanded(
                  child: Center(
                    child: FittedBox(
                      child: Text(d, style: sv(12, c: Star.mut)),
                    ),
                  ),
                ),
            ],
          ),
          for (var w = 0; w < 4; w++)
            Row(
              children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: _cell(
                      st,
                      DateTime(first.year, first.month, first.day + w * 7 + i),
                      now,
                    ),
                  ),
              ],
            ),
          const SizedBox(height: 18),
          Text('Lampu hari', style: sv(15, w: FontWeight.w800)),
          Text(
            'Menyala dengan satu catatan apa saja: tugas selesai, target minum, latihan, sesi fokus, atau catatan uang. Sehari penuh kosong, rentetan kembali ke 0.',
            style: sv(13, c: Star.mut, h: 1.45),
          ),
          const SizedBox(height: 18),
          Text('Benda di pulau', style: sv(15, w: FontWeight.w800)),
          Text(
            'Menyala saat target pilarnya tercapai.',
            style: sv(13, c: Star.mut, h: 1.45),
          ),
          const SizedBox(height: 4),
          for (final id in Pulau.order)
            _row(Pulau.names[id]!, _pillarInfo[id]!, null, lit[id]!),
          const SizedBox(height: 18),
          Text(
            'Level ${st.level}, ${st.levelTitle}',
            style: sv(15, w: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          ProgressLine(st.levelProgress, color: Pulau.teal),
          const SizedBox(height: 6),
          Text(
            '${st.xpInLevel} dari ${st.targetXpInLevel} XP menuju level ${st.level + 1}',
            style: sv(13, c: Star.mut, tab: true),
          ),
          const SizedBox(height: 14),
          Text('XP hari ini', style: sv(15, w: FontWeight.w800)),
          for (final (t, amount, got) in xp) _row(t, null, amount, got),
        ],
      );
    },
  );

  static bool _habit(AppState st, DateTime n) {
    final d = '${n.year}_${n.month}_${n.day}';
    return (st.eatenNow['pola_$d'] ?? false) ||
        (st.eatenNow['boost_$d'] ?? false);
  }

  Widget _fact(String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: sv(13, c: Star.mut)),
      Text(value, style: sv(16, w: FontWeight.w800, h: 1.3, tab: true)),
    ],
  );

  Widget _cell(AppState st, DateTime d, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    if (d.isAfter(today)) return const SizedBox(height: 38);
    return SizedBox(
      height: 38,
      child: Center(
        child: DayBulb(
          size: 30,
          on: st.pillarsOn(_key(d)).isNotEmpty,
          today: d == today,
          light: true,
        ),
      ),
    );
  }

  Widget _row(String title, String? sub, String? value, bool done) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      children: [
        Icon(
          done ? Icons.check_circle_rounded : Icons.circle_outlined,
          size: 21,
          color: done ? Star.star : Star.overlay,
          semanticLabel: done ? 'Selesai hari ini' : 'Belum hari ini',
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: sv(14.5, w: FontWeight.w700)),
              if (sub != null) Text(sub, style: sv(12.5, c: Star.mut, h: 1.35)),
            ],
          ),
        ),
        if (value != null)
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 130),
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: sv(13, w: FontWeight.w600, c: Star.mut),
            ),
          ),
      ],
    ),
  );
}
