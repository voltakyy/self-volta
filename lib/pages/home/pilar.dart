// Pilar Harian: pulau dengan lima benda dan satu ruang di bawahnya.
// Ketuk benda atau namanya, ruangnya berganti. Semua catatan bisa dibuat di
// sini, lalu diubah atau dihapus lewat lembar catatannya.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../tour/tour.dart';
import '../../data.dart';
import '../../services/focus_timer.dart';
import '../../store.dart';
import '../../theme.dart';
import '../../ui_kit.dart';
import '../../widgets.dart';
import '../../workout/move_figure.dart';
import '../../workout/session_page.dart';
import '../../workout/workout_data.dart';
import '../money_sheets.dart';
import '../study_page.dart';
import '../task_editor.dart';
import 'pulau_lembar.dart';
import 'pulau_scene.dart';
import 'streak.dart';
import 'water_sheet.dart';

bool _still(BuildContext c) => MediaQuery.maybeDisableAnimationsOf(c) ?? false;

void _toast(BuildContext c, String text, [VoidCallback? undo]) => svToast(
  c,
  text,
  action: undo == null
      ? null
      : SnackBarAction(label: 'Urungkan', onPressed: undo),
);

class PilarHarian extends StatefulWidget {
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
  State<PilarHarian> createState() => _PilarHarianState();
}

class _PilarHarianState extends State<PilarHarian>
    with TickerProviderStateMixin {
  final _timer = FocusTimer.I;
  late int _seen = _timer.finished;
  late String _sel = _timer.started
      ? 'fokus'
      : _firstDark(pillarsLit(AppState.I)) ?? 'jadwal';
  late final _enter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 680),
  );
  late final _roomEnter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  Timer? _enterDelay;
  Timer? _roomDelay;
  bool _entered = false;

  static String? _firstDark(Map<String, bool> lit) {
    for (final id in Pulau.order) {
      if (!lit[id]!) return id;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _timer.addListener(_onTimer);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_entered) return;
    _entered = true;
    if (_still(context)) {
      _enter.value = 1;
      _roomEnter.value = 1;
      return;
    }
    // Tunggu 0,5 detik agar hero Sholat & Cuaca terlihat duluan, lalu
    // kartu Pilar Harian naik dari bawah seperti tikar dan sedikit terjedot.
    _enterDelay = Timer(const Duration(milliseconds: 500), () {
      if (mounted) _enter.forward(from: 0);
    });
    // Box isi (Jadwal/Air/...) & tulisannya muncul belakangan setelah 5 barang selesai.
    _roomDelay = Timer(const Duration(milliseconds: 1920), () {
      if (mounted) _roomEnter.forward(from: 0);
    });
  }

  @override
  void dispose() {
    _enterDelay?.cancel();
    _roomDelay?.cancel();
    _enter.dispose();
    _roomEnter.dispose();
    _timer.removeListener(_onTimer);
    super.dispose();
  }

  void _onTimer() {
    if (!mounted) return;
    if (_timer.finished != _seen) {
      _seen = _timer.finished;
      triumphBuzz();
      final last = AppState.I.studySessions.lastOrNull;
      _toast(
        context,
        'Sesi selesai, ${_timer.preset} menit tercatat',
        last == null ? null : () => AppState.I.deleteStudySession(last),
      );
    }
    setState(() {});
  }

  void _pick(String id) {
    if (id == _sel) return;
    iosTapBuzz();
    setState(() => _sel = id);
  }

  @override
  Widget build(BuildContext context) {
    final st = AppState.I;
    final lit = pillarsLit(st);
    final dark = _firstDark(lit);
    final total = widget.tasks.length;
    final done = widget.tasks.where((t) => t.done).length;
    // Tombol utama pilar yang sudah menyala mengantar ke pilar berikutnya.
    final (String, VoidCallback)? next = dark == null
        ? null
        : ('Ke ${Pulau.names[dark]}', () => _pick(dark));
    final room = switch (_sel) {
      'air' => _AirRoom(lit['air']!, next),
      'latihan' => _LatihanRoom(
        widget.now,
        lit['latihan']!,
        next,
        widget.onNavigate,
      ),
      'fokus' => _FokusRoom(lit['fokus']!, next, widget.onNavigate),
      'uang' => _UangRoom(widget.onNavigate),
      _ => _JadwalRoom(widget.now, widget.tasks, next, widget.onNavigate),
    };
    final sky = PulauSkyTheme.of(widget.now);
    return AnimatedBuilder(
      animation: _enter,
      builder: (context, child) {
        final v = _enter.value;
        // Naik dari bawah (+96px) -> lewat atas (-14px, efek kejeduk) -> balik pas (0px).
        final double dy;
        if (v < 0.72) {
          final u = Curves.easeOutCubic.transform(v / 0.72);
          dy = 96.0 - 110.0 * u; // 96 -> -14
        } else {
          final u = Curves.easeInOutCubic.transform((v - 0.72) / 0.28);
          dy = -14.0 + 14.0 * u; // -14 -> 0
        }
        final alpha = (v * 3.0).clamp(0.0, 1.0);
        return Opacity(
          opacity: alpha,
          child: Transform.translate(offset: Offset(0, dy), child: child),
        );
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(32),
        child: Material(
        color: sky.top,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            StreakStrip(now: widget.now),
            TourSpot(
              'tur-pulau',
              child: PulauScene(
                now: widget.now,
                selected: _sel,
                lit: lit,
                water: st.dailyWaterMl <= 0
                    ? 0
                    : st.waterMlToday / st.dailyWaterMl,
                checks: total == 0
                    ? 0
                    : done == total
                    ? 3
                    : math.min(2, (done * 3 / total).ceil()),
                beat: _timer.running ? _timer.left : -1,
                onPick: _pick,
              ),
            ),
            ColoredBox(
              color: sky.nearHill,
              child: LayoutBuilder(
                builder: (context, box) {
                  final k = box.maxWidth / 390;
                  return Stack(
                    children: [
                      // Tebing tanah & batu pulau menyatu (tanpa garis sambungan kaku)
                      // mengisi bagian tengah selama animasi masuk & membingkai bawah kartu.
                      Positioned(
                        left: 18 * k,
                        right: 17 * k,
                        top: 0,
                        bottom: 10,
                        child: RepaintBoundary(
                          child: CustomPaint(
                            painter: _IslandEarthPainter(cliffH: 52 * k),
                          ),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          18 * k,
                          0,
                          17 * k,
                          16 + 44 * k,
                        ),
                        // Naik satu piksel: tanpa celah tipis di sambungan tab.
                        child: AnimatedBuilder(
                          animation: _roomEnter,
                          builder: (_, child) {
                            final r = Curves.easeOutCubic.transform(
                              _roomEnter.value,
                            );
                            return Opacity(
                              opacity: r,
                              child: Transform.translate(
                                offset: Offset(0, (1.0 - r) * 18),
                                child: child,
                              ),
                            );
                          },
                          child: AnimatedContainer(
                          transform: Matrix4.translationValues(0, -1, 0),
                          duration: Duration(
                            milliseconds: _still(context) ? 0 : 220,
                          ),
                          clipBehavior: Clip.antiAlias,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Pulau.room[_sel] ?? const Color(0xFFEDF4FD),
                                Pulau.roomBottom[_sel] ??
                                    const Color(0xFFDCEAFF),
                              ],
                            ),
                            borderRadius: const BorderRadius.vertical(
                              bottom: Radius.circular(34),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Pulau.soilDark.withValues(alpha: 0.35),
                                offset: const Offset(0, 4),
                                blurRadius: 0,
                              ),
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.08),
                                offset: const Offset(0, 10),
                                blurRadius: 18,
                              ),
                            ],
                          ),
                          child: AnimatedSize(
                            duration: Duration(
                              milliseconds: _still(context) ? 1 : 240,
                            ),
                            curve: Curves.easeOutCubic,
                            alignment: Alignment.topCenter,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 280),
                              child: Padding(
                                key: ValueKey(_sel),
                                padding: const EdgeInsets.fromLTRB(
                                  20,
                                  16,
                                  20,
                                  24,
                                ),
                                child: room,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
    );
  }
}

// ------------------------------------------------------------------ tombol
class _Btn extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool main;
  final Color? fill;
  final IconData? icon;
  final double height;
  const _Btn(
    this.label,
    this.onTap, {
    super.key,
    this.main = false,
    this.fill,
    this.icon,
    this.height = 52,
  });

  @override
  Widget build(BuildContext context) {
    final c = main ? Colors.white : Pulau.ink;
    return Material(
      color: main ? Pulau.ink : fill ?? Colors.white,
      borderRadius: BorderRadius.circular(height / 2),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap == null
            ? null
            : () {
                iosTapBuzz();
                onTap!();
              },
        child: Container(
          constraints: BoxConstraints(minHeight: height),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 20, color: c),
                  const SizedBox(width: 5),
                ],
                Text(label, style: fr(main ? 17.5 : 16.5, w: 600, c: c)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Widget _pair(Widget a, Widget b, {int fa = 2, int fb = 1}) => Row(
  children: [
    Expanded(flex: fa, child: a),
    const SizedBox(width: 9),
    Expanded(flex: fb, child: b),
  ],
);

/// Animasi sekali jalan setiap [tick] berubah (tetes air, koin).
class _Once extends StatefulWidget {
  final Object tick;
  final Duration time;
  final Widget Function(double t) builder;
  const _Once({required this.tick, required this.time, required this.builder});
  @override
  State<_Once> createState() => _OnceState();
}

class _OnceState extends State<_Once> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: widget.time,
    value: 1,
  );
  @override
  void didUpdateWidget(covariant _Once old) {
    super.didUpdateWidget(old);
    if (old.tick != widget.tick && !_still(context)) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, _) => widget.builder(_c.value),
  );
}

// ------------------------------------------------------------------ jadwal
class _JadwalRoom extends StatelessWidget {
  final DateTime now;
  final List<SvTask> tasks;
  final (String, VoidCallback)? next;
  final ValueChanged<String> go;
  const _JadwalRoom(this.now, this.tasks, this.next, this.go);

  int get _min => now.hour * 60 + now.minute;

  String _when(SvTask t) {
    if (t.timeMin < 0) return 'Kapan saja hari ini';
    final d = t.timeMin - _min;
    if (d == 0) return 'Sekarang';
    final a = d.abs(), h = a ~/ 60, m = a % 60;
    final long = h == 0
        ? '$m menit'
        : m == 0
        ? '$h jam'
        : '$h jam $m menit';
    return d > 0 ? '$long lagi' : 'Terlewat $long';
  }

  void _toggle(BuildContext context, SvTask t) {
    final st = AppState.I;
    st.toggleTodo(t.id);
    if (t.done) {
      iosTapBuzz();
      _toast(context, '${t.title} belum selesai', () => st.toggleTodo(t.id));
      return;
    }
    triumphBuzz();
    _toast(
      context,
      t.xp > 0 ? '${t.title} selesai, +${t.xp} XP' : '${t.title} selesai',
      () => st.toggleTodo(t.id),
    );
  }

  Future<void> _pull(BuildContext context, List<SvTask> list) async {
    final st = AppState.I;
    for (final t in list) {
      await st.updateTodo(t.copyWith(date: AppState.todayKey));
    }
    if (!context.mounted) return;
    _toast(context, '${list.length} tugas dipindah ke hari ini', () {
      for (final t in list) {
        st.updateTodo(t);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final left = AppState.I.leftovers;
    int at(SvTask t) => t.timeMin < 0 ? 9999 : t.timeMin;
    // Yang terlewat tetap di depan: jangan tersembunyi di balik tugas nanti.
    final open = tasks.where((t) => !t.done).toList()
      ..sort((a, b) => at(a).compareTo(at(b)));
    final done = tasks.where((t) => t.done).toList()
      ..sort((a, b) => at(a).compareTo(at(b)));
    final shown = done.length > 2 ? done.sublist(done.length - 2) : done;
    final t = open.firstOrNull;
    final after = open.length > 1 ? open[1] : null;

    void add() => showTodoEditor(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (left.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _Btn(
              '${left.length} tugas tertinggal, pindah ke hari ini',
              () => _pull(context, left),
              key: const Key('pilar-tertinggal'),
              fill: Pulau.room['fokus'],
              height: 46,
            ),
          ),
        if (tasks.isEmpty) ...[
          const SizedBox(height: 26),
          Text(
            'Hari ini masih kosong',
            textAlign: TextAlign.center,
            style: fr(24, w: 700),
          ),
          const SizedBox(height: 6),
          Text(
            'Tulis satu hal yang ingin selesai hari ini.',
            textAlign: TextAlign.center,
            style: fr(15.5, w: 400),
          ),
          const SizedBox(height: 40),
        ] else ...[
          for (final x in shown)
            _Rail(
              time: x.timeMin < 0 ? '' : timeLabel(x.timeMin),
              filled: true,
              line: x != shown.last || t != null,
              node: _node(context, x, 24),
              child: Text(
                plainLetters(x.title),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: fr(16),
              ),
              onTap: () => showTodoEditor(context, existing: x),
            ),
          if (t != null)
            _Rail(
              time: t.timeMin < 0 ? 'Bebas' : timeLabel(t.timeMin),
              big: true,
              line: after != null,
              node: _node(context, t, 34),
              onTap: () => showTodoEditor(context, existing: t),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          plainLetters(t.title),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: fr(23, w: 700, h: 1.15),
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.only(left: 6),
                        child: Icon(
                          Icons.edit_outlined,
                          size: 20,
                          color: Pulau.ink,
                          semanticLabel: 'Ubah tugas',
                        ),
                      ),
                    ],
                  ),
                  Text(
                    _when(t),
                    style: fr(
                      15,
                      w: 600,
                      c: t.timeMin >= 0 && t.timeMin < _min
                          ? Pulau.deepBrick
                          : Pulau.teal,
                    ),
                  ),
                  if (t.note.trim().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: _Note(plainLetters(t.note.trim())),
                    ),
                ],
              ),
            )
          else ...[
            const SizedBox(height: 10),
            Text('Semua beres hari ini', style: fr(23, w: 700)),
            Text('${tasks.length} tugas selesai.', style: fr(15.5, w: 400)),
          ],
          if (after != null)
            _Rail(
              time: after.timeMin < 0 ? 'Bebas' : timeLabel(after.timeMin),
              line: false,
              node: _node(context, after, 24),
              onTap: () => showTodoEditor(context, existing: after),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      plainLetters(after.title),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: fr(16),
                    ),
                  ),
                  if (open.length > 2)
                    Container(
                      constraints: const BoxConstraints(maxWidth: 84),
                      padding: const EdgeInsets.only(left: 8),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '+${open.length - 2} lagi',
                          style: fr(15, w: 600, c: Pulau.teal),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 16),
        ],
        if (t != null)
          _Btn(
            'Tandai selesai',
            () => _toggle(context, t),
            key: const Key('jadwal-utama'),
            main: true,
          )
        else if (tasks.isNotEmpty && next != null)
          _Btn(next!.$1, next!.$2, key: const Key('jadwal-utama'), main: true),
        if (tasks.isNotEmpty && (t != null || next != null))
          const SizedBox(height: 9),
        _pair(
          _Btn(
            'Tambah tugas',
            add,
            key: const Key('pilar-tambah'),
            main: tasks.isEmpty || (t == null && next == null),
            fill: Pulau.pale,
            icon: Icons.add_rounded,
          ),
          _Btn(
            'Semua',
            () => go('jadwal'),
            key: const Key('jadwal-semua'),
            fill: Pulau.pale,
          ),
          fa: 5,
          fb: 3,
        ),
      ],
    );
  }

  Widget _node(BuildContext context, SvTask t, double size) => Semantics(
    button: true,
    checked: t.done,
    label: t.done ? 'Batalkan ${t.title}' : 'Tandai ${t.title} selesai',
    excludeSemantics: true,
    child: GestureDetector(
      key: Key('home-check-${t.id}'),
      behavior: HitTestBehavior.opaque,
      onTap: () => _toggle(context, t),
      child: SizedBox(
        width: 48,
        height: math.max(44, size + 10),
        child: Center(
          child: AnimatedContainer(
            duration: Duration(milliseconds: _still(context) ? 0 : 240),
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: t.done ? Pulau.teal : Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: Pulau.teal, width: size > 30 ? 5 : 3.5),
            ),
            child: t.done
                ? Icon(
                    Icons.check_rounded,
                    size: size * .62,
                    color: Colors.white,
                  )
                : null,
          ),
        ),
      ),
    ),
  );
}

/// Catatan dua baris, rata kiri-kanan bila celah antarkatanya tetap wajar.
class _Note extends StatelessWidget {
  final String text;
  const _Note(this.text);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final style = fr(14.5, w: 400, h: 1.35);
      final tp = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 2,
        ellipsis: '…',
      )..layout(maxWidth: box.maxWidth);
      final line = tp.getLineBoundary(const TextPosition(offset: 0));
      final gaps = ' '.allMatches(line.textInside(text).trim()).length;
      final slack = box.maxWidth - tp.computeLineMetrics().first.width;
      tp.dispose();
      return Text(
        text,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        textAlign: gaps > 0 && slack / gaps <= 5
            ? TextAlign.justify
            : TextAlign.left,
        style: style,
      );
    },
  );
}

/// Satu baris di rel waktu: jam, simpul, isi.
class _Rail extends StatelessWidget {
  final String time;
  final bool big, filled, line;
  final Widget node, child;
  final VoidCallback onTap;
  const _Rail({
    required this.time,
    required this.node,
    required this.child,
    required this.onTap,
    required this.line,
    this.big = false,
    this.filled = false,
  });

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      if (line)
        Positioned(
          left: 52 + 22,
          top: 22,
          bottom: -22,
          width: 4,
          child: ColoredBox(
            color: filled ? Pulau.teal : const Color(0xFFCFDEDE),
          ),
        ),
      Row(
        crossAxisAlignment: big
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 52,
            height: 44,
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(time, style: fr(big ? 19 : 16, w: big ? 700 : 500)),
              ),
            ),
          ),
          node,
          const SizedBox(width: 6),
          Expanded(
            child: InkWell(
              onTap: () {
                iosTapBuzz();
                onTap();
              },
              child: Container(
                constraints: const BoxConstraints(minHeight: 44),
                alignment: Alignment.centerLeft,
                padding: EdgeInsets.symmetric(vertical: big ? 7 : 2),
                child: child,
              ),
            ),
          ),
        ],
      ),
    ],
  );
}

// --------------------------------------------------------------------- air
class _AirRoom extends StatelessWidget {
  final bool lit;
  final (String, VoidCallback)? next;
  const _AirRoom(this.lit, this.next);

  Future<void> _drink(BuildContext context) async {
    final st = AppState.I;
    final before = st.waterMlToday;
    final e = await st.logWater(250);
    if (!context.mounted) return;
    if (e == null) {
      _toast(context, 'Sudah 6 liter, batas catatan sehari.');
      return;
    }
    final hit = before < st.dailyWaterMl && st.waterMlToday >= st.dailyWaterMl;
    if (hit) triumphBuzz();
    _toast(
      context,
      hit ? 'Target air tercapai, +25 XP' : '${e.ml} ml tercatat',
      () => st.deleteWater(e.id),
    );
  }

  @override
  Widget build(BuildContext context) {
    final st = AppState.I;
    final ml = st.waterMlToday, target = st.dailyWaterMl;
    final glasses = ((target - ml) / 250).ceil();
    final n = st.waterToday.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            SizedBox(
              width: 104,
              height: 170,
              child: _Once(
                tick: ml,
                time: const Duration(milliseconds: 900),
                builder: (t) => TweenAnimationBuilder<double>(
                  tween: Tween(end: target <= 0 ? 0 : math.min(1, ml / target)),
                  duration: Duration(milliseconds: _still(context) ? 0 : 700),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, _) =>
                      CustomPaint(painter: _GlassPainter(v, t)),
                ),
              ),
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${litres(ml)} L',
                      style: fr(44, w: 700, h: 1.1),
                    ),
                  ),
                  Text('dari ${litres(target)} L hari ini', style: fr(16)),
                  Text(
                    glasses > 0 ? 'Kurang $glasses gelas' : 'Target tercapai',
                    style: fr(16, w: 700),
                  ),
                  const SizedBox(height: 10),
                  _Btn(
                    ml == 0
                        ? 'Ukuran lain'
                        : n == 0
                        ? 'Catatan'
                        : 'Catatan ($n)',
                    () => showWaterSheet(context),
                    key: const Key('air-catatan'),
                    height: 46,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        if (lit && next != null)
          _pair(
            _Btn(next!.$1, next!.$2, key: const Key('air-lanjut'), main: true),
            _Btn(
              '1 gelas',
              () => _drink(context),
              key: const Key('air-minum'),
              icon: Icons.add_rounded,
            ),
            fa: 5,
            fb: 3,
          )
        else
          _Btn(
            'Minum 1 gelas (250 ml)',
            () => _drink(context),
            key: const Key('air-minum'),
            main: true,
          ),
      ],
    );
  }
}

class _GlassPainter extends CustomPainter {
  /// Isi gelas dan waktu tetes jatuh, keduanya 0 sampai 1.
  final double level, t;
  const _GlassPainter(this.level, this.t);

  @override
  void paint(Canvas c, Size s) {
    final glass = RRect.fromRectAndCorners(
      (Offset.zero & s).deflate(2.5),
      topLeft: const Radius.circular(10),
      topRight: const Radius.circular(10),
      bottomLeft: const Radius.circular(30),
      bottomRight: const Radius.circular(30),
    );
    c
      ..drawRRect(glass, Paint()..color = Colors.white)
      ..save()
      ..clipRRect(glass);
    final y = s.height - 3 - (s.height - 20) * level;
    if (level > 0) {
      final amp = 3 + (1 - t) * 5;
      final p = Path()..moveTo(0, s.height);
      for (var x = 0.0; x <= s.width + 4; x += 4) {
        p.lineTo(
          x,
          y + math.sin(x / s.width * 4 * math.pi + t * 3 * math.pi) * amp,
        );
      }
      c.drawPath(
        p
          ..lineTo(s.width, s.height)
          ..close(),
        Paint()..color = Pulau.water,
      );
    }
    if (t < .45) {
      final f = t / .45, x = s.width * .45, dy = -10 + (y - 6) * f * f;
      c.drawPath(
        Path()
          ..moveTo(x, dy - 16)
          ..cubicTo(x + 4, dy - 6, x + 11, dy - 2, x + 11, dy + 5)
          ..arcToPoint(
            Offset(x - 11, dy + 5),
            radius: const Radius.circular(11),
          )
          ..cubicTo(x - 11, dy - 2, x - 4, dy - 6, x, dy - 16)
          ..close(),
        Paint()..color = Pulau.water,
      );
    }
    for (var i = 1; i < 10; i++) {
      final gy = s.height * i / 10;
      c.drawLine(
        Offset(s.width - 17, gy),
        Offset(s.width - 3, gy),
        Paint()
          ..color = gy > y ? Colors.white : Pulau.ink
          ..strokeWidth = 3,
      );
    }
    c
      ..restore()
      ..drawRRect(
        glass,
        Paint()
          ..color = Pulau.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5,
      );
  }

  @override
  bool shouldRepaint(_GlassPainter o) => o.level != level || o.t != t;
}

// ----------------------------------------------------------------- latihan
class _LatihanRoom extends StatelessWidget {
  final DateTime now;
  final bool lit;
  final (String, VoidCallback)? next;
  final ValueChanged<String> go;
  const _LatihanRoom(this.now, this.lit, this.next, this.go);

  @override
  Widget build(BuildContext context) {
    final st = AppState.I;
    final program = programFor(now.weekday, st.workoutReminderDays);
    final plan = program ?? kStretchPlans.first;
    final logs = st.workoutLogsOn(AppState.todayKey);
    final last = logs.firstOrNull;
    final title = last?.title ?? (lit ? 'Aktivitas tercatat' : plan.title);
    final sub = last != null
        ? '${last.sets} dari ${last.totalSets} set, ${(last.seconds / 60).round().clamp(1, 999)} menit'
        : lit
        ? 'Rekamannya ada di halaman Latihan.'
        : program == null
        ? 'Hari pemulihan, ${plan.minutes} menit saja'
        : '${plan.items.length} gerakan, sekitar ${plan.minutes} menit';
    void start() => startWorkout(context, plan);
    final onward = lit && next != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: fr(24, w: 700, h: 1.15),
        ),
        const SizedBox(height: 2),
        Text(sub, style: fr(16)),
        SizedBox(
          height: 148,
          child: Center(
            child: AspectRatio(
              aspectRatio: 660 / 449,
              child: MoveFigure(
                plan.art,
                animate: true,
                reps: 4,
                body: Pulau.ink,
                accent: const Color(0xFFC94F2E),
                prop: const Color(0xFF8FB9BB),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        _Btn(
          onward
              ? next!.$1
              : lit
              ? 'Latihan lagi'
              : 'Mulai latihan',
          onward ? next!.$2 : start,
          key: const Key('latihan-utama'),
          main: true,
        ),
        const SizedBox(height: 9),
        if (logs.isEmpty)
          _Btn(
            'Program lain',
            () => go('workout'),
            key: const Key('latihan-semua'),
          )
        else
          _pair(
            _Btn(
              'Sesi hari ini (${logs.length})',
              () => showTrainedSheet(context),
              key: const Key('latihan-catatan'),
            ),
            _Btn('Semua', () => go('workout'), key: const Key('latihan-semua')),
            fa: 5,
            fb: 3,
          ),
      ],
    );
  }
}

// ------------------------------------------------------------------- fokus
class _FokusRoom extends StatelessWidget {
  final bool lit;
  final (String, VoidCallback)? next;
  final ValueChanged<String> go;
  const _FokusRoom(this.lit, this.next, this.go);

  Future<void> _log15(BuildContext context) async {
    final st = AppState.I, id = FocusTimer.I.subject;
    if (id == null) return;
    await st.logStudy(id, 15);
    if (!context.mounted) return;
    final x = st.studySessions.last;
    _toast(context, '15 menit tercatat', () => st.deleteStudySession(x));
  }

  Future<void> _stop(BuildContext context) async {
    final m = await FocusTimer.I.stopAndLog();
    if (!context.mounted || m == 0) return;
    final st = AppState.I, x = st.studySessions.last;
    _toast(context, '$m menit tercatat', () => st.deleteStudySession(x));
  }

  @override
  Widget build(BuildContext context) {
    final st = AppState.I, t = FocusTimer.I;
    const goal = AppState.studyDailyTarget;
    final min = st.studyMinutesOn(AppState.todayKey);
    final name = st.studySubjects
        .where((s) => s.id == t.subject)
        .firstOrNull
        ?.name;
    final ring = ((min + (t.started ? t.preset * t.progress : 0)) / goal).clamp(
      0.0,
      1.0,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            SizedBox.square(
              dimension: 156,
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: ring),
                duration: Duration(milliseconds: _still(context) ? 0 : 500),
                builder: (_, v, child) =>
                    CustomPaint(painter: _RingPainter(v), child: child),
                child: Padding(
                  padding: const EdgeInsets.all(33),
                  child: Center(
                    child: FittedBox(
                      child: Text(
                        t.label,
                        key: const Key('fokus-jam'),
                        style: fr(34, w: 700),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('$min', style: fr(44, w: 700, h: 1.1)),
                  ),
                  Text('dari $goal menit', style: fr(16)),
                  const SizedBox(height: 10),
                  _Btn(
                    name ?? 'Pelajaran',
                    () => showFocusSheet(context),
                    key: const Key('fokus-atur'),
                    icon: Icons.tune_rounded,
                    height: 46,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        if (t.subject == null)
          _Btn(
            'Tambah pelajaran',
            () => showStudySubjectSheet(context),
            key: const Key('fokus-utama'),
            main: true,
          )
        else if (t.started)
          _pair(
            _Btn(
              t.running ? 'Jeda' : 'Lanjutkan',
              t.running ? t.pause : t.start,
              key: const Key('fokus-utama'),
              main: true,
            ),
            _Btn(
              t.spent > 0 ? 'Akhiri, ${t.spent} mnt' : 'Batalkan',
              () => _stop(context),
              key: const Key('fokus-akhiri'),
            ),
            fa: 1,
          )
        else if (lit && next != null)
          _pair(
            _Btn(
              next!.$1,
              next!.$2,
              key: const Key('fokus-lanjut'),
              main: true,
            ),
            _Btn('Mulai lagi', t.start, key: const Key('fokus-utama')),
            fa: 1,
          )
        else
          _pair(
            _Btn(
              'Mulai ${t.preset} mnt',
              t.start,
              key: const Key('fokus-utama'),
              main: true,
            ),
            _Btn(
              'Catat 15 mnt',
              () => _log15(context),
              key: const Key('fokus-15'),
            ),
            fa: 1,
          ),
        const SizedBox(height: 9),
        _Btn(
          'Buka halaman Belajar',
          () => go('study'),
          key: const Key('fokus-semua'),
          height: 46,
        ),
      ],
    );
  }
}

class _RingPainter extends CustomPainter {
  final double v;
  const _RingPainter(this.v);
  @override
  void paint(Canvas c, Size s) {
    final m = s.center(Offset.zero), r = s.width / 2 - 16;
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 15;
    c
      ..drawCircle(m, s.width / 2 - 3, Paint()..color = Colors.white)
      ..drawCircle(m, r, pen..color = const Color(0xFFF3D3C8))
      ..drawArc(
        Rect.fromCircle(center: m, radius: r),
        -math.pi / 2,
        2 * math.pi * v,
        false,
        pen..color = const Color(0xFFB9452A),
      );
    final a = 2 * math.pi * v - math.pi / 2;
    final tip = m + Offset(math.cos(a), math.sin(a)) * r;
    c
      ..drawCircle(tip, 11, Paint()..color = Pulau.ink)
      ..drawCircle(tip, 4, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.v != v;
}

// -------------------------------------------------------------------- uang
class _UangRoom extends StatefulWidget {
  final ValueChanged<String> go;
  const _UangRoom(this.go);
  @override
  State<_UangRoom> createState() => _UangRoomState();
}

class _UangRoomState extends State<_UangRoom> {
  /// Kategori terakhir dipakai: kemungkinan besar sama lagi.
  late String _kat = moneyCatOf(
    AppState.I.txns.where((t) => t.isExpense).firstOrNull?.kat ?? 'makan',
  );

  Future<void> _quick(int amount) async {
    final st = AppState.I, n = DateTime.now();
    // Tanggal ditulis jelas: bulan yang sedang dibuka di halaman Uang
    // boleh jadi bukan bulan ini.
    final id = await st.addTxn(
      moneyCatLabel(_kat),
      amount,
      hari: n.day,
      bln: AppState.keyOf(n.year, n.month),
      kat: _kat,
    );
    st.claimXp('catat_uang', 15);
    if (!mounted) return;
    _toast(
      context,
      '${rp(amount)} ke ${moneyCatLabel(_kat)}',
      () => st.delTxn(id),
    );
  }

  @override
  Widget build(BuildContext context) {
    final st = AppState.I, m = st.moneyNow;
    final has = m.budget > 0;
    final left = m.leftToday, over = has && left < 0;
    final n = st.txnsToday.length;
    final value = has ? left.abs() : m.spentToday;
    final low = has && left < m.allowance * .2;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          !has
              ? 'Keluar hari ini'
              : over
              ? 'Lewat dari jatah ${rp(m.allowance)}'
              : 'Sisa dari jatah ${rp(m.allowance)}',
          style: fr(
            16,
            w: over ? 700 : 500,
            c: over ? Pulau.deepBrick : Pulau.ink,
          ),
        ),
        Row(
          children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: value.toDouble()),
                  duration: Duration(milliseconds: _still(context) ? 0 : 420),
                  builder: (_, v, _) => Text(
                    rp(v == value ? value : (v / 100).round() * 100),
                    style: fr(40, w: 700, h: 1.2),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            _Once(
              tick: st.txns.length,
              time: const Duration(milliseconds: 560),
              builder: (t) => Transform.translate(
                offset: Offset(0, -20 * math.sin(t * math.pi)),
                child: Transform.scale(
                  scaleX: math.cos(t * 2 * math.pi).abs().clamp(.08, 1),
                  child: Container(
                    width: 48,
                    height: 48,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(color: Pulau.ink, width: 4),
                    ),
                    child: ExcludeSemantics(
                      child: Text(
                        'Rp',
                        textScaler: TextScaler.noScaling,
                        style: fr(18, w: 700),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (has)
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 14,
              child: Stack(
                children: [
                  const Positioned.fill(child: ColoredBox(color: Colors.white)),
                  AnimatedFractionallySizedBox(
                    duration: Duration(milliseconds: _still(context) ? 0 : 420),
                    alignment: Alignment.centerLeft,
                    widthFactor: m.allowance <= 0
                        ? 0
                        : (left / m.allowance).clamp(0.0, 1.0),
                    heightFactor: 1,
                    child: ColoredBox(color: low ? Pulau.deepBrick : Pulau.ink),
                  ),
                ],
              ),
            ),
          )
        else
          Text(
            'Atur budget bulanan supaya jatah harianmu bisa dihitung.',
            style: fr(15, w: 400),
          ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: Text('Catat keluar ke', style: fr(16))),
            PopupMenuButton<String>(
              key: const Key('uang-kategori'),
              tooltip: 'Pilih kategori',
              initialValue: _kat,
              onSelected: (k) => setState(() => _kat = k),
              itemBuilder: (_) => [
                for (final (k, label) in kMoneyCats)
                  PopupMenuItem(
                    value: k,
                    child: Text(label, style: fr(17)),
                  ),
              ],
              child: Container(
                constraints: const BoxConstraints(minHeight: 46),
                padding: const EdgeInsets.symmetric(horizontal: 15),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(23),
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 132),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      children: [
                        Text(moneyCatLabel(_kat), style: fr(16.5, w: 600)),
                        const Icon(Icons.keyboard_arrow_down_rounded, size: 22),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 9),
        Row(
          children: [
            for (final a in const [5000, 10000, 20000]) ...[
              if (a != 5000) const SizedBox(width: 8),
              Expanded(
                child: _Btn(
                  rp(a),
                  () => _quick(a),
                  key: Key('uang-$a'),
                  main: true,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 9),
        _pair(
          _Btn(
            'Nominal lain',
            () => showMoneyEntry(context),
            key: const Key('uang-lain'),
          ),
          _Btn(
            'Catatan ($n)',
            () => showMoneyTodaySheet(context),
            key: const Key('uang-catatan'),
          ),
          fa: 1,
        ),
        const SizedBox(height: 9),
        _Btn(
          has ? 'Buka halaman Uang' : 'Atur budget',
          () => widget.go('keuangan'),
          key: const Key('uang-semua'),
          height: 46,
        ),
      ],
    );
  }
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

/// Tebing tanah berlapis yang menyatu mulus menjadi puncak batu bawah pulau.
class _IslandEarthPainter extends CustomPainter {
  final double cliffH;
  const _IslandEarthPainter({required this.cliffH});

  @override
  void paint(Canvas c, Size s) {
    final w = s.width;
    final h = s.height;
    final base = (h - cliffH).clamp(h * 0.55, h);

    // 1. Siluet tunggal menyatu: tebing samping menyempit alami ke puncak batu bawah.
    final silhouette = Path()
      ..moveTo(0, 0)
      ..lineTo(w, 0)
      ..lineTo(w * 0.98, base * 0.62)
      ..lineTo(w * 0.91, base + cliffH * 0.14)
      ..lineTo(w * 0.77, base + cliffH * 0.68)
      ..lineTo(w * 0.64, base + cliffH * 0.34)
      ..lineTo(w * 0.50, base + cliffH * 0.96)
      ..lineTo(w * 0.36, base + cliffH * 0.38)
      ..lineTo(w * 0.22, base + cliffH * 0.72)
      ..lineTo(w * 0.09, base + cliffH * 0.16)
      ..lineTo(w * 0.02, base * 0.62)
      ..close();

    c
      ..save()
      ..clipPath(silhouette)
      ..drawRect(
        Offset.zero & s,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: [0.0, 0.28, 0.66, 0.86, 1.0],
            colors: [
              Color(0xFF7D5333),
              Color(0xFF603E26),
              Color(0xFF472E1E),
              Color(0xFF392B26),
              Color(0xFF281F1D),
            ],
          ).createShader(Offset.zero & s),
      );

    // 2. Bibir bayangan tipis di bawah rumput (tanpa garis kotak kaku).
    c.drawPath(
      Path()
        ..moveTo(0, 0)
        ..lineTo(w, 0)
        ..lineTo(w, 12)
        ..quadraticBezierTo(w * 0.74, 22, w * 0.52, 14)
        ..quadraticBezierTo(w * 0.26, 7, 0, 16)
        ..close(),
      Paint()..color = const Color(0x452A1508),
    );

    // 3. Lapisan tanah sedimen bergelombang halus (strata bumi).
    c.drawPath(
      Path()
        ..moveTo(0, base * 0.34)
        ..quadraticBezierTo(w * 0.28, base * 0.26, w * 0.56, base * 0.36)
        ..quadraticBezierTo(w * 0.82, base * 0.44, w, base * 0.32)
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close(),
      Paint()..color = const Color(0x2E201109),
    );
    c.drawPath(
      Path()
        ..moveTo(0, base * 0.68)
        ..quadraticBezierTo(w * 0.34, base * 0.78, w * 0.68, base * 0.65)
        ..quadraticBezierTo(w * 0.86, base * 0.58, w, base * 0.68)
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close(),
      Paint()..color = const Color(0x3D170C07),
    );

    // 4. Faset tebing kiri-kanan & pahatan 3D puncak batu bawah (menyatu tanpa seam).
    void poly(List<Offset> pts, Color color) => c.drawPath(
      Path()..addPolygon(pts, true),
      Paint()..color = color,
    );

    // Bevel cahaya lembut di tepi kiri tebing & bayangan kanan
    poly(
      [Offset(0, 0), Offset(w * 0.13, base * 0.52), Offset(w * 0.09, base), Offset(0, base)],
      const Color(0x1EF5CCA6),
    );
    poly(
      [Offset(w, 0), Offset(w * 0.87, base * 0.52), Offset(w * 0.91, base), Offset(w, base)],
      const Color(0x2E140A05),
    );

    // Faset kanan tiap puncak batu bawah (kedalaman 3D low-poly yang selaras)
    poly(
      [
        Offset(w * 0.22, base + cliffH * 0.72),
        Offset(w * 0.25, base + cliffH * 0.16),
        Offset(w * 0.36, base + cliffH * 0.38),
      ],
      const Color(0x55181110),
    );
    poly(
      [
        Offset(w * 0.50, base + cliffH * 0.96),
        Offset(w * 0.53, base + cliffH * 0.18),
        Offset(w * 0.64, base + cliffH * 0.34),
      ],
      const Color(0x5C150F0E),
    );
    poly(
      [
        Offset(w * 0.77, base + cliffH * 0.68),
        Offset(w * 0.79, base + cliffH * 0.12),
        Offset(w * 0.91, base + cliffH * 0.14),
      ],
      const Color(0x55181110),
    );
    // Faset cahaya hangat di sisi kiri puncak utama
    poly(
      [
        Offset(w * 0.36, base + cliffH * 0.38),
        Offset(w * 0.50, base + cliffH * 0.96),
        Offset(w * 0.53, base + cliffH * 0.18),
      ],
      const Color(0x1CFFE0BD),
    );

    // 5. Kerikil alami & butir kuarsa di tengah tanah.
    for (final (fx, fy, rx, ry, col) in const [
      (0.18, 0.22, 10.0, 5.5, Color(0x52B08A6B)),
      (0.30, 0.43, 14.0, 7.5, Color(0x488E6A4E)),
      (0.49, 0.27, 8.0, 4.5, Color(0x4FB89375)),
      (0.66, 0.50, 15.0, 8.5, Color(0x4A7E5D42)),
      (0.81, 0.34, 11.0, 6.0, Color(0x509C795C)),
      (0.37, 0.72, 12.0, 7.0, Color(0x4E6E523E)),
      (0.71, 0.76, 11.0, 6.0, Color(0x4C785B45)),
      (0.55, 0.60, 5.5, 3.8, Color(0x64DDB664)),
      (0.24, 0.59, 4.8, 3.2, Color(0x58DDB664)),
    ]) {
      c.drawOval(
        Rect.fromCenter(
          center: Offset(w * fx, base * fy),
          width: rx * 2,
          height: ry * 2,
        ),
        Paint()..color = col,
      );
    }
    c.restore();

    // 6. Serpihan batu kecil melayang tepat di bawah tebing pulau.
    for (final (fx, fy, r, col) in const [
      (0.33, 0.84, 3.2, Color(0xCC4A362C)),
      (0.59, 0.88, 2.6, Color(0xCC3A2A22)),
      (0.72, 0.78, 2.4, Color(0xB84A362C)),
    ]) {
      c.drawCircle(
        Offset(w * fx, base + cliffH * fy),
        r,
        Paint()..color = col,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _IslandEarthPainter old) => old.cliffH != cliffH;
}
