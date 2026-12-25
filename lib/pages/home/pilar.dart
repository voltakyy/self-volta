// Pilar Harian: panggung gelap berisi wajik beda ukuran, saling mengunci
// miring. Ukuran = seberapa sering dipakai, garis tepi = progres hari ini.
// Uang memakai bentuk karcis karena isinya angka dan dua tombol.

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
import 'diamond.dart';
import 'streak.dart';
import 'water_sheet.dart';

const _night = Color(0xFF12162E);
const _indigo = [Color(0xFF6A5CFF), Color(0xFF4338CA)];
const _amber = [Color(0xFFFFC94D), Color(0xFFFF9F1C)];
const _rose = [Color(0xFFE0457B), Color(0xFFB5215A)];
const _deep = [Color(0xFF123A5C), Color(0xFF0C2A45)];
const _dim = [Color(0xFF232A4D), Color(0xFF1B2140)];
const _soft = Color(0xE6FFFFFF);

/// Semua angka pilar hari ini, dihitung sekali untuk kedua susunan.
class _Today {
  final DateTime now;
  final List<SvTask> tasks;
  _Today(this.now, this.tasks);

  final st = AppState.I;
  int get nowMin => now.hour * 60 + now.minute;
  int get done => tasks.where((t) => t.done).length;

  /// Yang terdekat dulu; tugas terlewat menyusul, tanpa jam paling akhir.
  SvTask? get next {
    final open = tasks.where((t) => !t.done);
    return [
      ...open.where((t) => t.timeMin >= nowMin),
      ...open.where((t) => t.timeMin >= 0 && t.timeMin < nowMin),
      ...open.where((t) => t.timeMin < 0),
    ].firstOrNull;
  }

  bool get late => next != null && next!.timeMin >= 0 && next!.timeMin < nowMin;

  String get when {
    final t = next;
    if (t == null) return '';
    if (t.timeMin < 0) return 'kapan saja';
    if (late) return 'terlewat';
    final min = t.timeMin - nowMin;
    if (min < 1) return 'sekarang';
    final h = min ~/ 60, m = min % 60;
    if (h == 0) return '$m menit lagi';
    return m == 0 ? '$h jam lagi' : '$h jam $m mnt lagi';
  }

  String get idle => tasks.isEmpty ? 'Belum ada rencana' : 'Semua beres';

  WorkoutPlan? get plan => programFor(now.weekday, st.workoutReminderDays);
  bool get trained => st.pillarsOn(AppState.todayKey).contains('latihan');
  String get move => trained
      ? 'Selesai'
      : plan == null
      ? 'Peregangan'
      : plan!.title;
  String get moveSub => trained
      ? 'Bagus, istirahat cukup'
      : plan == null
      ? '${kStretchPlans.first.minutes} menit, hari pemulihan'
      : '${plan!.minutes} menit, ${st.workoutReminderTimeLabel}';

  int get study => st.studyMinutesOn(AppState.todayKey);
}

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
    final d = _Today(now, tasks);
    // Teks besar tidak muat di dalam wajik: pakai susunan baris.
    final big = MediaQuery.textScalerOf(context).scale(1) > 1.1;
    final n = d.st.pillarsOn(AppState.todayKey).length;
    return Material(
      color: _night,
      borderRadius: BorderRadius.circular(36),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StreakStrip(now: now),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Pilar harian',
                    style: sv(20, w: FontWeight.w800, c: Colors.white, ls: -.6),
                  ),
                ),
                Text(
                  '$n dari ${AppState.pillars.length}',
                  style: sv(14, w: FontWeight.w700, c: _soft, tab: true),
                ),
              ],
            ),
          ),
          if (big)
            _Rows(d, onNavigate)
          else
            LayoutBuilder(
              builder: (context, box) => _Cluster(d, onNavigate, box.maxWidth),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
            child: MoneyTicket(onOpen: () => onNavigate('keuangan')),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ susunan wajik
class _Cluster extends StatelessWidget {
  final _Today d;
  final ValueChanged<String> go;
  final double width;
  const _Cluster(this.d, this.go, this.width);

  @override
  Widget build(BuildContext context) {
    final k = width / 360;
    // Titik pusat dan setengah diagonal pada lebar 360. Dua wajik bersinggungan
    // saat |dx| + |dy| sama dengan jumlah setengah diagonalnya.
    Widget at(double x, double y, double r, Widget Function(double r) build) =>
        Positioned(left: (x - r) * k, top: (y - r) * k, child: build(r * k));
    final next = d.next;
    final mq = MediaQuery.of(context);
    // Tulisan ikut mengecil atau membesar bersama wajiknya.
    return MediaQuery(
      data: mq.copyWith(
        textScaler: TextScaler.linear(mq.textScaler.scale(1) * k),
      ),
      child: SizedBox(
        height: 416 * k,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(child: CustomPaint(painter: _GhostPainter(k))),
            at(128, 126, 120, _jadwal),
            at(284, 80, 74, _fokus),
            at(246, 250, 112, _latihan),
            at(92, 312, 88, (r) => _AirDiamond(r)),
            at(
              38,
              38,
              30,
              (r) => Tooltip(
                message: 'Tambah tugas',
                child: Diamond(
                  r: r,
                  fill: _dim,
                  label: 'Tambah tugas',
                  tapKey: const Key('pilar-tambah'),
                  onTap: () => showTodoEditor(context),
                  child: const Icon(Icons.add_rounded, color: Colors.white),
                ),
              ),
            ),
            if (next != null)
              at(
                42,
                204,
                30,
                (r) => Diamond(
                  r: r,
                  fill: const [Colors.white, Color(0xFFE4E6FF)],
                  label: 'Tandai ${next.title} selesai',
                  tapKey: Key('home-check-${next.id}'),
                  onTap: () {
                    triumphBuzz();
                    AppState.I.toggleTodo(next.id);
                  },
                  child: const Icon(
                    Icons.check_rounded,
                    color: Color(0xFF4338CA),
                  ),
                ),
              ),
            at(304, 362, 42, (r) => _level(context, r)),
          ],
        ),
      ),
    );
  }

  Widget _jadwal(double r) {
    final t = d.next;
    final total = d.tasks.length;
    return Diamond(
      r: r,
      fill: _indigo,
      progress: total == 0 ? 0 : d.done / total,
      tapKey: const Key('pilar-jadwal'),
      label:
          'Jadwal, ${d.done} dari $total selesai. '
          '${t == null ? d.idle : 'Berikutnya ${t.title}, ${d.when}'}',
      onTap: () => go('jadwal'),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'Jadwal',
            style: sv(13.5, w: FontWeight.w700, c: _soft),
          ),
          if (t == null)
            _fit(r, 1.2, Text(d.idle, style: _big(22)))
          else ...[
            _fit(
              r,
              1.2,
              Text(
                t.timeMin < 0 ? 'Bebas' : timeLabel(t.timeMin),
                style: _big(42),
              ),
            ),
            Text(
              d.when,
              style: sv(
                12.5,
                w: FontWeight.w700,
                c: d.late ? const Color(0xFFFFE08A) : _soft,
              ),
            ),
            const SizedBox(height: 4),
            SizedBox(
              width: r * 1.02,
              child: Text(
                t.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: sv(14, w: FontWeight.w800, c: Colors.white, h: 1.25),
              ),
            ),
          ],
          if (total > 0)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(
                '${d.done}/$total',
                style: sv(12.5, w: FontWeight.w700, c: _soft, tab: true),
              ),
            ),
        ],
      ),
    );
  }

  Widget _latihan(double r) => Diamond(
    r: r,
    fill: _amber,
    edge: _amber.first,
    progress: d.trained ? 1 : 0,
    tapKey: const Key('pilar-latihan'),
    label: 'Latihan, ${d.move}, ${d.moveSub}',
    onTap: () => go('workout'),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        SizedBox(
          width: r * 1.02,
          child: d.trained
              ? Icon(Icons.check_rounded, size: r * .6, color: Star.ink)
              : MoveFigure(
                  d.plan?.art ?? kStretchPlans.first.art,
                  animate: true,
                  reps: 4,
                  body: _night,
                  accent: Colors.white,
                  prop: const Color(0x55281A00),
                ),
        ),
        SizedBox(
          width: r * 1.3,
          child: Text(
            d.move,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: sv(17, w: FontWeight.w800, c: _night, h: 1.15, ls: -.4),
          ),
        ),
        const SizedBox(height: 3),
        SizedBox(
          width: r * .9,
          child: Text(
            d.moveSub,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: sv(12.5, w: FontWeight.w700, c: _night, h: 1.25),
          ),
        ),
        // Bagian bawah wajik menyempit: angkat isinya sedikit.
        SizedBox(height: r * .3),
      ],
    ),
  );

  Widget _fokus(double r) => Diamond(
    r: r,
    fill: _rose,
    edge: const Color(0xFFFF8DB4),
    progress: d.study / AppState.studyDailyTarget,
    tapKey: const Key('pilar-fokus'),
    label: 'Fokus belajar, ${d.study} dari ${AppState.studyDailyTarget} menit',
    onTap: () => go('study'),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'Fokus',
          style: sv(13.5, w: FontWeight.w700, c: _soft),
        ),
        _fit(r, 1, Text('${d.study} mnt', style: _big(26))),
        Text(
          'dari ${AppState.studyDailyTarget}',
          style: sv(12, w: FontWeight.w600, c: _soft, h: 1.3),
        ),
      ],
    ),
  );

  Widget _level(BuildContext context, double r) {
    final st = d.st;
    return Diamond(
      r: r,
      fill: _dim,
      stroke: 3,
      edge: const Color(0xFFB7A6FF),
      progress: st.levelProgress,
      tapKey: const Key('pilar-level'),
      label: 'Level ${st.level}, ${st.xpInLevel} dari ${st.targetXpInLevel} XP',
      onTap: () => showStreakSheet(context),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'Level',
            style: sv(12, w: FontWeight.w600, c: _soft, h: 1.1),
          ),
          Text('${st.level}', style: _big(20)),
        ],
      ),
    );
  }
}

TextStyle _big(double s) => sv(
  s,
  w: FontWeight.w800,
  c: Colors.white,
  h: 1.12,
  ls: -s * .04,
  tab: true,
);

Widget _fit(double r, double w, Widget child) => SizedBox(
  width: r * w,
  child: FittedBox(fit: BoxFit.scaleDown, child: child),
);

/// Wajik samar di belakang, membuat susunannya terasa berlapis.
class _GhostPainter extends CustomPainter {
  final double k;
  const _GhostPainter(this.k);
  @override
  void paint(Canvas canvas, Size size) {
    void g(double x, double y, double r, Color c) {
      canvas
        ..save()
        ..translate((x - r) * k, (y - r) * k)
        ..drawPath(diamondPath(Size.square(r * 2 * k)), Paint()..color = c)
        ..restore();
    }

    g(226, 20, 62, const Color(0x3D6A5CFF));
    g(176, 384, 70, const Color(0x331590C9));
    g(352, 372, 66, const Color(0x2EFF9F1C));
    g(4, 118, 74, const Color(0x246A5CFF));
  }

  @override
  bool shouldRepaint(_GhostPainter o) => o.k != k;
}

// --------------------------------------------------------------------- air
/// Wajiknya sendiri adalah wadahnya: air naik dari dasar sesuai jumlah minum.
class _AirDiamond extends StatefulWidget {
  final double r;
  const _AirDiamond(this.r);

  @override
  State<_AirDiamond> createState() => _AirDiamondState();
}

class _AirDiamondState extends State<_AirDiamond>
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
  void didUpdateWidget(covariant _AirDiamond old) {
    super.didUpdateWidget(old);
    final f = _frac;
    if ((f - _to).abs() > .001) {
      _from = _level;
      _to = f;
      if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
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
    return Diamond(
      r: widget.r,
      fill: _deep,
      edge: const Color(0xFF5CC8F2),
      progress: ml / target,
      tapKey: const Key('pilar-air'),
      label:
          'Air minum ${litres(ml)} dari ${litres(target)} liter. Ketuk untuk mencatat.',
      onTap: () => showWaterSheet(context),
      child: CustomPaint(
        painter: _WaterPainter(_c, () => _level),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Air minum',
              style: sv(13, w: FontWeight.w700, c: _soft),
            ),
            _fit(widget.r, 1.2, Text('${litres(ml)} L', style: _big(30))),
            Text(
              ml >= target ? 'tercapai' : 'dari ${litres(target)} L',
              style: sv(12.5, w: FontWeight.w600, c: _soft, h: 1.3),
            ),
            const SizedBox(height: 2),
            const Icon(Icons.add_rounded, size: 22, color: Colors.white),
          ],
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
    wave(ph + 1.8, 4, const Color(0xFF2C9FCF));
    wave(ph, 0, const Color(0xFF0E76A8));
  }

  @override
  bool shouldRepaint(covariant _WaterPainter old) => true;
}

// ------------------------------------------------------- susunan teks besar
class _Rows extends StatelessWidget {
  final _Today d;
  final ValueChanged<String> go;
  const _Rows(this.d, this.go);

  @override
  Widget build(BuildContext context) {
    final st = d.st, t = d.next, total = d.tasks.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
      child: Column(
        children: [
          _row(
            'pilar-jadwal',
            _indigo,
            Icons.event_note_rounded,
            total == 0 ? 0 : d.done / total,
            t == null ? 'Jadwal' : t.title,
            t == null
                ? d.idle
                : '${t.timeMin < 0 ? '' : '${timeLabel(t.timeMin)}, '}${d.when}',
            () => go('jadwal'),
            trailing: t == null
                ? null
                : IconButton(
                    key: Key('home-check-${t.id}'),
                    tooltip: 'Tandai ${t.title} selesai',
                    onPressed: () {
                      triumphBuzz();
                      AppState.I.toggleTodo(t.id);
                    },
                    icon: const Icon(
                      Icons.circle_outlined,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
          ),
          _row(
            'pilar-tambah',
            _dim,
            Icons.add_rounded,
            null,
            'Tambah tugas',
            null,
            () => showTodoEditor(context),
          ),
          _row(
            'pilar-latihan',
            _amber,
            Icons.fitness_center_rounded,
            d.trained ? 1 : 0,
            d.trained ? 'Latihan selesai' : d.move,
            d.moveSub,
            () => go('workout'),
            ink: _night,
          ),
          _row(
            'pilar-air',
            _deep,
            Icons.water_drop_rounded,
            st.waterMlToday / st.dailyWaterMl,
            'Air minum',
            '${litres(st.waterMlToday)} L dari ${litres(st.dailyWaterMl)} L',
            () => showWaterSheet(context),
          ),
          _row(
            'pilar-fokus',
            _rose,
            Icons.school_rounded,
            d.study / AppState.studyDailyTarget,
            'Fokus belajar',
            '${d.study} dari ${AppState.studyDailyTarget} menit',
            () => go('study'),
          ),
          _row(
            'pilar-level',
            _dim,
            Icons.star_rounded,
            st.levelProgress,
            'Level ${st.level}',
            '${st.targetXpInLevel - st.xpInLevel} XP lagi',
            () => showStreakSheet(context),
          ),
        ],
      ),
    );
  }

  Widget _row(
    String key,
    List<Color> fill,
    IconData icon,
    double? progress,
    String title,
    String? sub,
    VoidCallback onTap, {
    Color ink = Colors.white,
    Widget? trailing,
  }) => Row(
    children: [
      Expanded(
        child: InkWell(
          key: Key(key),
          onTap: () {
            iosTapBuzz();
            onTap();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                ExcludeSemantics(
                  child: Diamond(
                    r: 32,
                    stroke: 3,
                    fill: fill,
                    progress: progress,
                    label: '',
                    child: Icon(icon, size: 22, color: ink),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: sv(16, w: FontWeight.w800, c: Colors.white),
                      ),
                      if (sub != null)
                        Text(sub, style: sv(13, c: _soft, h: 1.35)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      ?trailing,
    ],
  );
}

// -------------------------------------------------------------------- uang
/// Karcis: jatah hari ini di atas sobekan, dua tombol catat di bawahnya.
class MoneyTicket extends StatelessWidget {
  final VoidCallback onOpen;
  const MoneyTicket({super.key, required this.onOpen});

  static const _paper = Color(0xFFCFF7E1);

  @override
  Widget build(BuildContext context) {
    final m = AppState.I.moneyNow;
    final over = m.leftToday < 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipPath(
          clipper: const _TicketClip(top: true),
          child: Material(
            color: _paper,
            child: InkWell(
              key: const Key('pilar-uang'),
              onTap: () {
                iosTapBuzz();
                onOpen();
              },
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      over ? 'Lewat jatah hari ini' : 'Sisa jatah hari ini',
                      style: sv(14, w: FontWeight.w700),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        rp(m.leftToday.abs()),
                        style: sv(
                          38,
                          w: FontWeight.w800,
                          c: over ? Paper.coralInk : _night,
                          h: 1.2,
                          ls: -1.7,
                          tab: true,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    MoneyPace(m, track: const Color(0xFFA3DFC0)),
                  ],
                ),
              ),
            ),
          ),
        ),
        ClipPath(
          clipper: const _TicketClip(top: false),
          child: Material(
            color: _paper,
            child: CustomPaint(
              painter: const _TearPainter(),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _act(
                      context,
                      'pilar-keluar',
                      Icons.north_east_rounded,
                      'Catat keluar',
                      MoneyKind.keluar,
                    ),
                    const VerticalDivider(
                      width: 1,
                      indent: 16,
                      endIndent: 14,
                      color: Color(0xFF8FCDAE),
                    ),
                    _act(
                      context,
                      'pilar-masuk',
                      Icons.south_west_rounded,
                      'Catat masuk',
                      MoneyKind.masuk,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _act(
    BuildContext context,
    String key,
    IconData icon,
    String label,
    MoneyKind kind,
  ) => Expanded(
    child: InkWell(
      key: Key(key),
      onTap: () {
        iosTapBuzz();
        showMoneyEntry(context, kind: kind);
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 18, 14, 16),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            children: [
              Icon(icon, size: 19, color: _night),
              const SizedBox(width: 6),
              Text(
                label,
                style: sv(15, w: FontWeight.w800, c: _night),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _TicketClip extends CustomClipper<Path> {
  final bool top;
  const _TicketClip({required this.top});
  @override
  Path getClip(Size s) {
    const r = Radius.circular(24);
    final y = top ? s.height : 0.0;
    final body = Path()
      ..addRRect(
        RRect.fromRectAndCorners(
          Offset.zero & s,
          topLeft: top ? r : Radius.zero,
          topRight: top ? r : Radius.zero,
          bottomLeft: top ? Radius.zero : r,
          bottomRight: top ? Radius.zero : r,
        ),
      );
    final holes = Path()
      ..addOval(Rect.fromCircle(center: Offset(0, y), radius: 11))
      ..addOval(Rect.fromCircle(center: Offset(s.width, y), radius: 11));
    return Path.combine(PathOperation.difference, body, holes);
  }

  @override
  bool shouldReclip(_TicketClip o) => o.top != top;
}

class _TearPainter extends CustomPainter {
  const _TearPainter();
  @override
  void paint(Canvas canvas, Size s) {
    final pen = Paint()
      ..color = _night
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    for (var x = 20.0; x < s.width - 16; x += 8) {
      canvas.drawLine(Offset(x, 1.2), Offset(x + .1, 1.2), pen);
    }
  }

  @override
  bool shouldRepaint(_TearPainter o) => false;
}

/// Belanja dibanding perjalanan bulan: isi bilah = budget terpakai, garis
/// tegak = hari ini. Isi di belakang garis berarti ritmenya aman.
class MoneyPace extends StatelessWidget {
  final MoneyMonth m;
  final Color track;
  const MoneyPace(this.m, {super.key, this.track = Star.fillStrong});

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
          track: track,
          height: 9,
        ),
        const SizedBox(height: 6),
        Text(text, style: sv(12.5, c: Star.mut, h: 1.35, tab: true)),
      ],
    );
  }
}
