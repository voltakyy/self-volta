// Pilar Harian: jadwal, air, latihan, fokus, dan uang.
//
// Satu bahasa bentuk untuk semua: panel putih datar. Yang membedakan tiap
// pilar adalah isinya sendiri, bukan hiasan — jadwal memperlihatkan jam,
// air mengisi wadahnya, latihan memperagakan gerakan, fokus menutup cincin,
// uang membandingkan belanja dengan perjalanan bulan.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../store.dart';
import '../../theme.dart';
import '../../ui_kit.dart';
import '../../widgets.dart';
import '../../workout/move_figure.dart';
import '../../workout/workout_data.dart';
import '../money_sheets.dart';
import '../task_editor.dart';
import 'water_sheet.dart';

class PilarHarian extends StatelessWidget {
  final DateTime now;
  final List<SvTask> tasks;
  final ValueChanged<String> onNavigate;
  const PilarHarian({
    super.key,
    required this.now,
    required this.tasks,
    required this.onNavigate,
  });

  @override
  Widget build(BuildContext context) {
    // Teks sangat besar: petak sempit ditumpuk supaya tidak terpotong.
    final stack = MediaQuery.textScalerOf(context).scale(1) > 1.45;
    final air = WaterPilar(tall: !stack);
    final latihan = WorkoutPilar(now: now, onTap: () => onNavigate('workout'));
    final fokus = StudyPilar(now: now, onTap: () => onNavigate('study'));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SchedulePilar(now: now, tasks: tasks, onNavigate: onNavigate),
        const SizedBox(height: 10),
        if (stack) ...[
          air,
          const SizedBox(height: 10),
          latihan,
          const SizedBox(height: 10),
          fokus,
        ] else
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 9, child: air),
                const SizedBox(width: 10),
                Expanded(
                  flex: 11,
                  child: Column(
                    children: [
                      Expanded(child: latihan),
                      const SizedBox(height: 10),
                      Expanded(child: fokus),
                    ],
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 10),
        MoneyPilar(onOpen: () => onNavigate('keuangan')),
      ],
    );
  }
}

// ------------------------------------------------------------------ jadwal
class SchedulePilar extends StatelessWidget {
  final DateTime now;
  final List<SvTask> tasks;
  final ValueChanged<String> onNavigate;
  const SchedulePilar({
    super.key,
    required this.now,
    required this.tasks,
    required this.onNavigate,
  });

  static String until(int min) {
    if (min < 1) return 'Sekarang';
    final h = min ~/ 60, m = min % 60;
    if (h == 0) return '$m menit lagi';
    return m == 0 ? '$h jam lagi' : '$h jam $m mnt lagi';
  }

  @override
  Widget build(BuildContext context) {
    final nowMin = now.hour * 60 + now.minute;
    final open = tasks.where((t) => !t.done).toList();
    final done = tasks.length - open.length;
    // Yang terdekat dulu; tugas terlewat menyusul, tanpa jam paling akhir.
    final upcoming = open.where((t) => t.timeMin >= nowMin).toList();
    final late = open
        .where((t) => t.timeMin >= 0 && t.timeMin < nowMin)
        .toList();
    final queue = [...upcoming, ...late, ...open.where((t) => t.timeMin < 0)];
    final next = queue.isEmpty ? null : queue.first;
    final rest = queue.skip(1).take(2).toList();

    return Panel(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () {
              iosTapBuzz();
              onNavigate('jadwal');
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 12, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text('Jadwal', style: sv(14, w: FontWeight.w800)),
                  ),
                  Text(
                    tasks.isEmpty ? 'Buka' : '$done dari ${tasks.length} selesai',
                    style: sv(12.5, w: FontWeight.w600, c: Star.mut, tab: true),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 19,
                    color: Star.faint,
                  ),
                ],
              ),
            ),
          ),
          if (tasks.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: ProgressLine(done / tasks.length, height: 5),
            ),
          if (next == null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
              child: Text(
                tasks.isEmpty
                    ? 'Belum ada rencana untuk hari ini.'
                    : 'Semua tugas hari ini selesai.',
                style: sv(15, w: FontWeight.w700, h: 1.35),
              ),
            )
          else
            _nextRow(context, next, nowMin),
          for (final t in rest) _smallRow(context, t, nowMin),
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
              child: TextButton.icon(
                onPressed: () {
                  iosTapBuzz();
                  showTodoEditor(context);
                },
                icon: const Icon(Icons.add_rounded, size: 19),
                label: Text(
                  'Tambah tugas',
                  style: sv(13.5, w: FontWeight.w700, c: Star.star),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _nextRow(BuildContext context, SvTask t, int nowMin) {
    final hasTime = t.timeMin >= 0;
    final overdue = hasTime && t.timeMin < nowMin;
    final note = t.note
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .join(', ');
    return InkWell(
      onTap: () => showTodoEditor(context, existing: t),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (hasTime)
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: timeLabel(t.timeMin),
                            style: sv(
                              28,
                              w: FontWeight.w800,
                              c: overdue ? Paper.amberInk : Star.ink,
                              h: 1.1,
                              ls: -1,
                              tab: true,
                            ),
                          ),
                          TextSpan(
                            text: overdue
                                ? '  terlewat'
                                : '  ${until(t.timeMin - nowMin)}',
                            style: sv(
                              13,
                              w: FontWeight.w600,
                              c: overdue ? Paper.amberInk : Star.mut,
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 3),
                  Text(
                    t.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: sv(16, w: FontWeight.w700, h: 1.3, ls: -.2),
                  ),
                  if (note.isNotEmpty)
                    Text(
                      note,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: sv(13, c: Star.mut, h: 1.4),
                    ),
                ],
              ),
            ),
            _check(t, 28),
          ],
        ),
      ),
    );
  }

  Widget _smallRow(BuildContext context, SvTask t, int nowMin) {
    final overdue = t.timeMin >= 0 && t.timeMin < nowMin;
    return InkWell(
      onTap: () => showTodoEditor(context, existing: t),
      child: Container(
        margin: const EdgeInsets.only(left: 16),
        padding: const EdgeInsets.only(right: 8),
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: Star.lineSoft)),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 48 * MediaQuery.textScalerOf(context).scale(1),
              child: Text(
                t.timeMin < 0 ? 'Bebas' : timeLabel(t.timeMin),
                style: sv(
                  13,
                  w: FontWeight.w700,
                  c: overdue ? Paper.amberInk : Star.mut,
                  tab: true,
                ),
              ),
            ),
            Expanded(
              child: Text(
                t.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: sv(14, w: FontWeight.w600),
              ),
            ),
            _check(t, 22),
          ],
        ),
      ),
    );
  }

  Widget _check(SvTask t, double size) => IconButton(
    key: Key('home-check-${t.id}'),
    tooltip: 'Tandai ${t.title} selesai',
    onPressed: () {
      triumphBuzz();
      AppState.I.toggleTodo(t.id);
    },
    icon: Icon(
      t.done ? Icons.check_circle_rounded : Icons.circle_outlined,
      size: size,
      color: t.done ? Star.star : Star.overlay,
    ),
  );
}

// --------------------------------------------------------------------- air
/// Petaknya sendiri adalah wadahnya: air naik dari dasar sesuai jumlah minum.
class WaterPilar extends StatefulWidget {
  final bool tall;
  const WaterPilar({super.key, this.tall = true});

  @override
  State<WaterPilar> createState() => _WaterPilarState();
}

class _WaterPilarState extends State<WaterPilar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
    value: 1,
  );
  late double _from = _frac, _to = _frac;

  static double get _frac {
    final st = AppState.I;
    return st.dailyWaterMl <= 0
        ? 0
        : (st.waterMlToday / st.dailyWaterMl).clamp(0.0, 1.0);
  }

  @override
  void didUpdateWidget(covariant WaterPilar old) {
    super.didUpdateWidget(old);
    final f = _frac;
    if ((f - _to).abs() > .001) {
      _from = _level;
      _to = f;
      final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      if (still) {
        _c.value = 1;
      } else {
        _c.forward(from: 0);
      }
    }
  }

  double get _level =>
      _from + (_to - _from) * Curves.easeOutCubic.transform(_c.value);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = AppState.I;
    final ml = st.waterMlToday, target = st.dailyWaterMl;
    final done = ml >= target;
    return Semantics(
      label:
          'Air minum ${litres(ml)} dari ${litres(target)} liter. Ketuk untuk mencatat.',
      button: true,
      child: Panel(
        key: const Key('pilar-air'),
        padding: EdgeInsets.zero,
        onTap: () => showWaterSheet(context),
        child: CustomPaint(
          painter: _WaterPainter(_c, () => _level),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Air minum', style: sv(14, w: FontWeight.w800)),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '${litres(ml)} L',
                    style: sv(28, w: FontWeight.w800, h: 1.15, ls: -1, tab: true),
                  ),
                ),
                Text(
                  done ? 'Target tercapai' : 'dari ${litres(target)} L',
                  style: sv(12.5, w: FontWeight.w600, c: Star.mut),
                ),
                if (widget.tall) const Spacer(),
                const SizedBox(height: 18),
                Align(
                  alignment: Alignment.centerRight,
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: const BoxDecoration(
                      color: Star.ink,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.add_rounded,
                      size: 24,
                      color: Star.onAccent,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WaterPainter extends CustomPainter {
  final Animation<double> anim;
  final double Function() level;
  _WaterPainter(this.anim, this.level) : super(repaint: anim);

  @override
  void paint(Canvas canvas, Size s) {
    final v = level();
    // Dasar tipis selalu terlihat supaya petak terbaca sebagai wadah.
    final y = s.height * (1 - (.07 + v * .93));
    final settle = 1 - anim.value;
    final amp = v >= .995 ? 0.0 : 3 + settle * 7;
    void wave(double phase, double lift, Color c) {
      final p = Path()..moveTo(0, s.height);
      for (var x = 0.0; x <= s.width + 4; x += 4) {
        final a = x / s.width * 2 * math.pi;
        p.lineTo(x, y - lift + math.sin(a + phase) * amp);
      }
      p
        ..lineTo(s.width, s.height)
        ..close();
      canvas.drawPath(p, Paint()..color = c);
    }

    final ph = anim.value * math.pi * 3;
    wave(ph + 1.8, 4, const Color(0xFFCDEFF6));
    wave(ph, 0, const Color(0xFF9FDDEA));
  }

  @override
  bool shouldRepaint(covariant _WaterPainter old) => true;
}

// ----------------------------------------------------------------- latihan
class WorkoutPilar extends StatelessWidget {
  final DateTime now;
  final VoidCallback onTap;
  const WorkoutPilar({super.key, required this.now, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final st = AppState.I;
    final plan = programFor(now.weekday, st.workoutReminderDays);
    final done = st.workoutLogsOn(AppState.todayKey).any((l) => !l.isStretch);
    final title = done
        ? 'Latihan selesai'
        : plan == null
        ? 'Hari pemulihan'
        : plan.title;
    final sub = done
        ? 'Bagus, istirahat cukup'
        : plan == null
        ? 'Peregangan ${kStretchPlans.first.minutes} menit'
        : '${plan.minutes} menit, ${st.workoutReminderTimeLabel}';
    return HillPanel(
      padding: EdgeInsets.zero,
      radius: 20,
      horizon: .74,
      child: InkWell(
        key: const Key('pilar-latihan'),
        onTap: () {
          iosTapBuzz();
          onTap();
        },
        child: Stack(
          children: [
            Positioned(
              right: -4,
              bottom: 4,
              width: 92,
              child: MoveFigure(
                plan?.art ?? kStretchPlans.first.art,
                animate: !done,
                reps: 4,
                body: const Color(0xFFF1F7F7),
                prop: Colors.transparent,
              ),
            ),
            SizedBox(
              width: double.infinity,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 44),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: sv(14, w: FontWeight.w800, c: Colors.white, h: 1.25),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      sub,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: sv(12, c: const Color(0xD9FFFFFF), h: 1.3),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------- fokus
class StudyPilar extends StatelessWidget {
  final DateTime now;
  final VoidCallback onTap;
  const StudyPilar({super.key, required this.now, required this.onTap});

  static const target = 50;

  @override
  Widget build(BuildContext context) {
    final today = AppState.todayKey;
    final min = AppState.I.studySessions
        .where((s) => s.date == today)
        .fold<int>(0, (a, s) => a + s.minutes);
    return Panel(
      key: const Key('pilar-fokus'),
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Fokus belajar', style: sv(14, w: FontWeight.w800, h: 1.25)),
                const SizedBox(height: 2),
                Text(
                  min >= target ? '$min menit, tercapai' : '$min dari $target menit',
                  style: sv(12, c: Star.mut, h: 1.3, tab: true),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 46,
            height: 46,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox.expand(
                  child: CircularProgressIndicator(
                    value: (min / target).clamp(0.0, 1.0),
                    strokeWidth: 5,
                    strokeCap: StrokeCap.round,
                    backgroundColor: Star.fillStrong,
                    valueColor: const AlwaysStoppedAnimation(Star.star),
                  ),
                ),
                const Icon(Icons.play_arrow_rounded, size: 22, color: Star.ink),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// -------------------------------------------------------------------- uang
class MoneyPilar extends StatelessWidget {
  final VoidCallback onOpen;
  const MoneyPilar({super.key, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final m = AppState.I.moneyNow;
    final over = m.leftToday < 0;
    return Panel(
      key: const Key('pilar-uang'),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      onTap: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  over ? 'Lewat jatah hari ini' : 'Sisa jatah hari ini',
                  style: sv(14, w: FontWeight.w800),
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                size: 19,
                color: Star.faint,
              ),
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              rp(m.leftToday.abs()),
              style: sv(
                32,
                w: FontWeight.w800,
                c: over ? Paper.amberInk : Star.ink,
                h: 1.15,
                ls: -1.3,
                tab: true,
              ),
            ),
          ),
          const SizedBox(height: 10),
          MoneyPace(m),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  key: const Key('pilar-keluar'),
                  onPressed: () => showMoneyEntry(context),
                  style: FilledButton.styleFrom(
                    backgroundColor: Star.ink,
                    minimumSize: const Size(0, 46),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  child: const FittedBox(child: Text('Catat keluar')),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  key: const Key('pilar-masuk'),
                  onPressed: () =>
                      showMoneyEntry(context, kind: MoneyKind.masuk),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 46),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  child: const FittedBox(child: Text('Catat masuk')),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Belanja dibanding perjalanan bulan: isi bilah = budget terpakai, garis
/// tegak = hari ini. Isi di belakang garis berarti ritmenya aman.
class MoneyPace extends StatelessWidget {
  final MoneyMonth m;
  const MoneyPace(this.m, {super.key});

  @override
  Widget build(BuildContext context) {
    final color = m.over || m.tooFast ? Star.workout : Star.star;
    final text = m.budget <= 0
        ? 'Atur budget bulanan supaya jatah harian bisa dihitung.'
        : m.over
        ? 'Budget bulan ini lewat ${rp(-m.budgetLeft)}.'
        : 'Sisa budget ${rp(m.budgetLeft)} untuk ${m.daysLeft} hari'
              '${m.tooFast ? ', belanjanya terlalu cepat.' : '.'}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ProgressLine(
          m.usedFrac,
          mark: m.isCurrent ? m.timeFrac : null,
          color: color,
          height: 9,
        ),
        const SizedBox(height: 6),
        Text(text, style: sv(12.5, c: Star.mut, h: 1.35, tab: true)),
      ],
    );
  }
}
