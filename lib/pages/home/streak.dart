// Rentetan hari aktif dan level: ringkasan di Beranda + lembar penjelasannya.

import 'package:flutter/material.dart';

import '../../store.dart';
import '../../theme.dart';
import '../../ui_kit.dart';
import 'diamond.dart';

const kFlame = Color(0xFFFF8A1F);

const _dayShort = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];

String _key(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Kalimat status hari ini, dipakai di Beranda dan di lembar penjelasan.
String streakStatus(AppState st) {
  final n = st.pillarsOn(AppState.todayKey).length;
  if (n > 0) {
    return n == AppState.pillars.length
        ? 'Hari ini aman, semua pilar jalan.'
        : 'Hari ini aman, $n dari ${AppState.pillars.length} pilar jalan.';
  }
  return st.streak > 0
      ? 'Hari ini belum terhitung. Selesaikan satu pilar supaya tidak kembali ke 0.'
      : 'Selesaikan satu pilar hari ini untuk mulai.';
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

/// Angka rentetan dan tujuh hari terakhir sebagai rantai.
class StreakStrip extends StatelessWidget {
  final DateTime now;
  const StreakStrip({super.key, required this.now});

  @override
  Widget build(BuildContext context) {
    final st = AppState.I;
    final on = st.activeToday;
    return Semantics(
      button: true,
      label:
          '${st.streak} hari beruntun. ${streakStatus(st)} Ketuk untuk penjelasan.',
      child: ExcludeSemantics(
        child: InkWell(
          key: const Key('pilar-streak'),
          onTap: () => showStreakSheet(context),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Flame(size: 50, lit: on),
                    const SizedBox(width: 12),
                    Text(
                      '${st.streak}',
                      style: sv(
                        44,
                        w: FontWeight.w800,
                        c: Colors.white,
                        h: 1,
                        ls: -2,
                        tab: true,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'hari beruntun',
                        style: sv(15, w: FontWeight.w700, c: Colors.white),
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: Color(0xFFAAB3D6),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _chain(st),
                const SizedBox(height: 12),
                Text(
                  streakStatus(st),
                  style: sv(
                    13,
                    w: FontWeight.w600,
                    c: on ? const Color(0xFFC9D0EC) : const Color(0xFFFFC078),
                    h: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _chain(AppState st) {
    final days = [
      for (var i = 6; i >= 0; i--) DateTime(now.year, now.month, now.day - i),
    ];
    final hit = [for (final d in days) st.pillarsOn(_key(d)).isNotEmpty];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < 7; i++)
          Expanded(
            child: Column(
              children: [
                SizedBox(
                  height: 34,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Mata rantai hanya tersambung antar hari yang aktif.
                      Row(
                        children: [
                          Expanded(child: _link(i > 0 && hit[i] && hit[i - 1])),
                          Expanded(child: _link(i < 6 && hit[i] && hit[i + 1])),
                        ],
                      ),
                      DayDiamond(
                        r: i == 6 ? 17 : 14,
                        active: hit[i],
                        today: i == 6,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  child: Text(
                    i == 6 ? 'Hari ini' : _dayShort[days[i].weekday - 1],
                    style: sv(
                      12,
                      w: i == 6 ? FontWeight.w800 : FontWeight.w500,
                      c: i == 6 ? Colors.white : const Color(0xFFAAB3D6),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _link(bool on) =>
      Container(height: 4, color: on ? kFlame : Colors.transparent);
}

class DayDiamond extends StatelessWidget {
  final double r;
  final bool active, today, light;
  const DayDiamond({
    super.key,
    required this.r,
    required this.active,
    this.today = false,
    this.light = false,
  });

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: r * 2,
    child: CustomPaint(
      painter: _DayPainter(active, today, light),
      child: active
          ? Icon(Icons.check_rounded, size: r, color: const Color(0xFF3B1D00))
          : null,
    ),
  );
}

class _DayPainter extends CustomPainter {
  final bool active, today, light;
  const _DayPainter(this.active, this.today, this.light);
  @override
  void paint(Canvas canvas, Size s) {
    if (active || !today) {
      canvas.drawPath(
        diamondPath(s),
        Paint()
          ..color = active
              ? kFlame
              : light
              ? Star.fillStrong
              : const Color(0xFF2A3157),
      );
    }
    if (today && !active) {
      canvas.drawPath(
        diamondPath(s, inset: 1.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = kFlame,
      );
    }
  }

  @override
  bool shouldRepaint(_DayPainter o) => o.active != active || o.today != today;
}

const _pillarInfo = {
  'jadwal': ('Jadwal', 'Selesaikan satu tugas atau kebiasaan'),
  'latihan': ('Latihan', 'Selesaikan satu sesi atau rekam aktivitas'),
  'air': ('Air minum', 'Capai target minum'),
  'fokus': ('Fokus belajar', 'Selesaikan satu sesi fokus'),
  'uang': ('Uang', 'Catat satu pemasukan atau pengeluaran'),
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
          Text('Supaya hari terhitung', style: sv(15, w: FontWeight.w800)),
          Text(
            'Cukup satu dari lima pilar. Sehari penuh tanpa catatan, hitungannya kembali ke 0.',
            style: sv(13, c: Star.mut, h: 1.45),
          ),
          const SizedBox(height: 4),
          for (final id in AppState.pillars)
            _row(
              _pillarInfo[id]!.$1,
              _pillarInfo[id]!.$2,
              null,
              today.contains(id),
            ),
          const SizedBox(height: 18),
          Text(
            'Level ${st.level}, ${st.levelTitle}',
            style: sv(15, w: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          ProgressLine(st.levelProgress, color: const Color(0xFF4F46E5)),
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
        child: DayDiamond(
          r: 15,
          active: st.pillarsOn(_key(d)).isNotEmpty,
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
