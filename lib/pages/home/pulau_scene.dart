// Pemandangan Pulau Menyala: lima benda 3D di atas bukit. Tiap benda punya
// dua pencahayaan: cahaya bulan yang sejuk, dan cahaya lampu hangat saat
// target pilarnya tercapai. Rancangannya selebar 390, mengikuti lebar layar.

import 'dart:math' as math;

import 'package:flutter/material.dart';

abstract final class Pulau {
  static const ink = Color(0xFF101B31);
  static const night = Color(0xFF13223F);
  static const sky = Color(0xFF1D3B56);
  static const petrol = Color(0xFF1F5560);
  static const teal = Color(0xFF0B7472);
  static const flag = Color(0xFF0E8A88);
  static const gold = Color(0xFFE8B548);
  static const brick = Color(0xFFDE6A4A);
  static const deepBrick = Color(0xFF96290F);
  static const grass = Color(0xFF66B07A);
  static const grassLit = Color(0xFFB4DCB8);
  static const soil = Color(0xFF6B3D22);
  static const soilDark = Color(0xFF4A2814);
  static const water = Color(0xFF2F7F95);
  static const waterLit = Color(0xFF3F94A8);
  static const pale = Color(0xFFDCE8E8);

  static const room = {
    'jadwal': Colors.white,
    'air': Color(0xFFC4DEE0),
    'latihan': Color(0xFFCFE3DC),
    'fokus': Color(0xFFF0C9B8),
    'uang': Color(0xFFF0D79A),
  };

  /// Urutan benda di pulau dari kiri ke kanan.
  static const order = ['jadwal', 'air', 'latihan', 'fokus', 'uang'];
  static const names = {
    'jadwal': 'Jadwal',
    'air': 'Air',
    'latihan': 'Latihan',
    'fokus': 'Fokus',
    'uang': 'Uang',
  };
}

/// Huruf Pulau: Fredoka, bulat seperti benda-benda di pulaunya.
TextStyle fr(
  double size, {
  int w = 500,
  Color c = Pulau.ink,
  double h = 1.25,
}) => TextStyle(
  fontFamily: 'Fredoka',
  fontSize: size,
  fontWeight: FontWeight.values[w ~/ 100 - 1],
  fontVariations: [FontVariation('wght', w.toDouble())],
  color: c,
  height: h,
);

class PulauScene extends StatefulWidget {
  final String selected;
  final Map<String, bool> lit;

  /// Isi gelas, 0 sampai 1.
  final double water;

  /// Baris kalender yang terisi, 0 sampai 3.
  final int checks;

  /// Detak jam fokus; setiap perubahan menggoyang stopwatch.
  final int beat;
  final ValueChanged<String> onPick;
  const PulauScene({
    super.key,
    required this.selected,
    required this.lit,
    required this.water,
    required this.checks,
    required this.beat,
    required this.onPick,
  });

  @override
  State<PulauScene> createState() => _PulauSceneState();
}

class _PulauSceneState extends State<PulauScene> with TickerProviderStateMixin {
  // Gerak hidup berhenti sendiri setelah beberapa detik: hemat baterai.
  late final _live = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
    value: 1,
  );
  late final _glow = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 550),
    value: 1,
  );
  late final _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
    value: 1,
  );
  late List<double> _from = _target(), _to = _from;

  List<double> _target() => [
    for (final id in Pulau.order) widget.lit[id]! ? 1 : 0,
    widget.water.clamp(0.0, 1.0),
  ];

  bool get _still => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_live.value == 1 && !_still) _live.forward(from: 0);
  }

  @override
  void didUpdateWidget(covariant PulauScene old) {
    super.didUpdateWidget(old);
    final next = _target();
    var changed = false;
    for (var i = 0; i < next.length; i++) {
      changed |= (next[i] - _to[i]).abs() > .001;
    }
    if (changed) {
      _from = _now();
      _to = next;
      _still ? _glow.value = 1 : _glow.forward(from: 0);
    }
    if ((changed || old.selected != widget.selected) && !_still) {
      _live.forward(from: 0);
    }
    if (old.beat != widget.beat && !_still) _shake.forward(from: 0);
  }

  List<double> _now() {
    final t = Curves.easeOut.transform(_glow.value);
    return [
      for (var i = 0; i < _to.length; i++) _from[i] + (_to[i] - _from[i]) * t,
    ];
  }

  @override
  void dispose() {
    _live.dispose();
    _glow.dispose();
    _shake.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final k = box.maxWidth / 390;
      return SizedBox(
        height: 264 * k,
        child: Stack(
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(painter: _SkyPainter(_live)),
              ),
            ),
            for (final (x, y, w, drift, alpha) in const [
              (14.0, 8.0, 104.0, 9.0, .92),
              (276.0, 26.0, 78.0, -7.0, .8),
            ])
              AnimatedBuilder(
                animation: _live,
                builder: (_, child) => Positioned(
                  left:
                      (x + drift * Curves.easeInOut.transform(_live.value)) * k,
                  top: y * k,
                  width: w * k,
                  child: child!,
                ),
                child: Opacity(opacity: alpha, child: _art('awan')),
              ),
            Positioned.fill(
              child: ClipPath(clipper: const _HillClip(), child: _art('bukit')),
            ),
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(painter: _LightPainter(this)),
              ),
            ),
            for (var i = 0; i < 5; i++) _thing(i, k),
            for (var i = 0; i < 5; i++)
              Positioned(
                left: (18 + 71 * i) * k,
                width: 71 * k,
                top: 0,
                bottom: 0,
                child: _tab(Pulau.order[i], math.max(40, 46 * k)),
              ),
          ],
        ),
      );
    },
  );

  static Widget _art(String name) => Image.asset(
    'assets/pulau/$name.webp',
    fit: BoxFit.fill,
    gaplessPlayback: true,
    excludeFromSemantics: true,
    filterQuality: FilterQuality.medium,
  );

  /// Lapisan gambar satu benda: keadaan sejuk di bawah, keadaan menyala di
  /// atasnya. [v] isi _now().
  List<(String, double)> _layers(int i, List<double> v) {
    final on = v[i];
    switch (Pulau.order[i]) {
      case 'jadwal':
        final n = widget.checks.clamp(0, 3);
        return [('jadwal_$n', 1), ('jadwal_3_on', on)];
      case 'air':
        // Dua ketinggian air yang berdekatan dicampur, jadi naiknya mulus.
        final f = v[5] * 10, lo = f.floor().clamp(0, 9);
        return [('air_$lo', 1), ('air_${lo + 1}', f - lo), ('air_10_on', on)];
      case final id:
        return [(id, 1), ('${id}_on', on)];
    }
  }

  static const _size = 114.0;

  /// Titik tengah alas tiap benda pada rancangan 390 x 264.
  static const _foot = [
    Offset(52, 190),
    Offset(124, 164),
    Offset(196, 154),
    Offset(268, 166),
    Offset(338, 190),
  ];

  Widget _thing(int i, double k) => Positioned(
    left: (_foot[i].dx - _size / 2) * k,
    top: (_foot[i].dy - _size * .87) * k,
    width: _size * k,
    height: _size * k,
    child: IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: Listenable.merge([_live, _glow, _shake]),
          builder: (_, _) {
            final t = _live.value * 6;
            // Lompatan kecil untuk benda yang baru dipilih.
            final up = widget.selected == Pulau.order[i] && t < .5
                ? math.sin(t / .5 * math.pi)
                : 0.0;
            // Membesar sekejap saat baru menyala.
            final pop = _to[i] > _from[i] && _glow.value < 1
                ? math.sin(_glow.value * math.pi) * .10
                : 0.0;
            final turn = Pulau.order[i] == 'fokus'
                ? math.sin(_shake.value * math.pi * 4) * .06
                : 0.0;
            return Transform(
              alignment: const Alignment(0, .74),
              transform: Matrix4.translationValues(0, -8 * up * k, 0)
                ..rotateZ(turn)
                ..scaleByDouble(1 - up * .03 + pop, 1 + up * .05 + pop, 1, 1),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  for (final (name, a) in _layers(i, _now()))
                    if (a > .01)
                      a >= .99
                          ? _art(name)
                          : Opacity(opacity: a, child: _art(name)),
                ],
              ),
            );
          },
        ),
      ),
    ),
  );

  Widget _tab(String id, double height) {
    final on = widget.selected == id;
    return Semantics(
      button: true,
      selected: on,
      label:
          '${Pulau.names[id]}, ${widget.lit[id]! ? 'menyala' : 'belum menyala'}',
      excludeSemantics: true,
      onTap: () => widget.onPick(id),
      child: GestureDetector(
        key: Key('pilar-$id'),
        behavior: HitTestBehavior.opaque,
        onTap: () => widget.onPick(id),
        child: Align(
          alignment: Alignment.bottomCenter,
          child: AnimatedContainer(
            duration: Duration(milliseconds: _still ? 0 : 220),
            width: double.infinity,
            height: height,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(
              color: on ? Pulau.room[id] : Pulau.room[id]!.withAlpha(0),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(18),
              ),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                Pulau.names[id]!,
                // Kelima nama selalu sama besar, juga saat teks HP diperbesar.
                textScaler: TextScaler.linear(
                  math.min(MediaQuery.textScalerOf(context).scale(1), 1.1) *
                      math.min(1, MediaQuery.sizeOf(context).width / 390),
                ),
                style: fr(15.5, w: on ? 700 : 600),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Di bawah tab, bukitnya dipotong lurus supaya menyatu dengan ruang.
class _HillClip extends CustomClipper<Path> {
  const _HillClip();
  @override
  Path getClip(Size s) {
    final k = s.width / 390;
    return Path()
      ..addRect(Rect.fromLTWH(0, 0, s.width, 214 * k))
      ..addRect(Rect.fromLTRB(9 * k, 213 * k, 382 * k, s.height));
  }

  @override
  bool shouldReclip(_HillClip old) => false;
}

/// Langit: bukit jauh, cahaya di cakrawala, dan bintang.
class _SkyPainter extends CustomPainter {
  final Animation<double> live;
  _SkyPainter(this.live) : super(repaint: live);

  @override
  void paint(Canvas c, Size size) {
    c
      ..clipRect(Offset.zero & size)
      ..scale(size.width / 390);
    c.drawPath(
      Path()
        ..moveTo(0, 10)
        ..quadraticBezierTo(100, -6, 195, 14)
        ..quadraticBezierTo(290, 38, 390, 4)
        ..lineTo(390, 270)
        ..lineTo(0, 270)
        ..close(),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Pulau.sky, Pulau.petrol],
        ).createShader(const Rect.fromLTWH(0, 0, 390, 200)),
    );
    c.drawPath(
      Path()
        ..moveTo(0, 150)
        ..quadraticBezierTo(70, 96, 150, 128)
        ..quadraticBezierTo(270, 170, 390, 104)
        ..lineTo(390, 270)
        ..lineTo(0, 270)
        ..close(),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF2B6A74), Pulau.petrol],
        ).createShader(const Rect.fromLTWH(0, 96, 390, 110)),
    );
    final t = live.value * 6;
    for (final (x, y, r, p) in const [
      (140.0, 30.0, 1.8, .0),
      (176.0, 58.0, 1.4, 1.4),
      (226.0, 26.0, 2.2, 2.2),
      (252.0, 62.0, 1.4, 3.1),
      (366.0, 18.0, 1.8, 4.0),
      (16.0, 74.0, 1.5, 5.2),
    ]) {
      final a = live.value < 1 ? .72 + .28 * math.sin(t * 2.2 + p) : 1.0;
      c.drawCircle(
        Offset(x, y),
        r,
        Paint()..color = Colors.white.withValues(alpha: a),
      );
    }
  }

  @override
  bool shouldRepaint(_SkyPainter o) => false;
}

/// Cahaya hangat di belakang dan di bawah benda yang menyala, plus rumput
/// rata di belakang nama tab.
class _LightPainter extends CustomPainter {
  final _PulauSceneState s;
  _LightPainter(this.s) : super(repaint: Listenable.merge([s._live, s._glow]));

  @override
  void paint(Canvas c, Size size) {
    c.scale(size.width / 390);
    final v = s._now();
    for (var i = 0; i < 5; i++) {
      if (v[i] <= 0) continue;
      final foot = _PulauSceneState._foot[i];
      void glow(Rect r, double a) {
        c
          ..save()
          ..translate(r.center.dx, r.center.dy)
          ..scale(1, r.height / r.width)
          ..drawCircle(
            Offset.zero,
            r.width / 2,
            Paint()
              ..shader =
                  RadialGradient(
                    colors: [
                      Pulau.gold.withValues(alpha: a * v[i]),
                      Pulau.gold.withValues(alpha: 0),
                    ],
                  ).createShader(
                    Rect.fromCircle(center: Offset.zero, radius: r.width / 2),
                  ),
          )
          ..restore();
      }

      glow(Rect.fromCircle(center: foot.translate(0, -36), radius: 66), .8);
      glow(
        Rect.fromCenter(center: foot.translate(0, 1), width: 104, height: 34),
        .95,
      );
    }
    // Rumput melebur jadi bidang rata: nama tab selalu terbaca.
    c.drawRect(
      const Rect.fromLTRB(9, 200, 382, 264),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0, .3, 1],
          colors: [Pulau.grass.withValues(alpha: 0), Pulau.grass, Pulau.grass],
        ).createShader(const Rect.fromLTRB(9, 200, 382, 264)),
    );

    // Kunang-kunang keluar hanya saat kelimanya menyala.
    if (v.take(5).every((x) => x > .99)) {
      final live = s._live.value < 1, t = s._live.value * 6;
      for (final (x, y, r, sp) in const [
        (24.0, 92.0, 4.0, 2.1),
        (92.0, 58.0, 3.0, 2.7),
        (160.0, 48.0, 4.0, 1.9),
        (234.0, 50.0, 3.0, 2.4),
        (300.0, 78.0, 4.0, 2.9),
        (370.0, 96.0, 3.0, 2.2),
      ]) {
        final a = live ? (1 - math.cos(t / sp * 2 * math.pi)) / 2 : 0.0;
        final o = Offset(x, y - 18 * a);
        c
          ..drawCircle(
            o,
            r * 2.6,
            Paint()
              ..color = const Color(0xFFF0D79A).withValues(alpha: .35)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
          )
          ..drawCircle(o, r, Paint()..color = const Color(0xFFFBEFC8));
      }
    }
  }

  @override
  bool shouldRepaint(_LightPainter o) => true;
}

/// Batu di bawah ruang, supaya pulaunya terasa melayang.
class RockPainter extends CustomPainter {
  const RockPainter();
  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / 390, s.height / 96);
    void p(List<Offset> o, Color color) => c.drawPath(
      Path()..addPolygon(o, true),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color, Color.lerp(color, Pulau.ink, .55)!],
        ).createShader(const Rect.fromLTWH(0, 10, 390, 86)),
    );
    p(const [
      Offset(50, 0),
      Offset(104, 66),
      Offset(146, 34),
      Offset(196, 96),
      Offset(250, 34),
      Offset(292, 62),
      Offset(342, 0),
    ], Pulau.soil);
    p(const [
      Offset(196, 96),
      Offset(216, 20),
      Offset(262, 20),
      Offset(250, 34),
    ], Pulau.soilDark);
    p(const [
      Offset(104, 66),
      Offset(118, 20),
      Offset(150, 20),
      Offset(146, 34),
    ], Pulau.soilDark);
    p(const [
      Offset(292, 62),
      Offset(300, 16),
      Offset(336, 16),
    ], Pulau.soilDark);
  }

  @override
  bool shouldRepaint(RockPainter o) => false;
}

/// Lampu satu hari: terang bila hari itu punya catatan.
class DayBulb extends StatelessWidget {
  final double size;
  final bool on, today, light;
  const DayBulb({
    super.key,
    required this.size,
    required this.on,
    this.today = false,
    this.light = false,
  });

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size(size, size * 1.14),
    painter: _BulbPainter(on, today, light),
  );
}

class _BulbPainter extends CustomPainter {
  final bool on, today, light;
  const _BulbPainter(this.on, this.today, this.light);

  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / 42);
    final edge = light ? Pulau.ink : Colors.white;
    final cap = RRect.fromRectAndRadius(
      const Rect.fromLTWH(15, 1, 12, 12),
      const Radius.circular(3),
    );
    c
      ..drawRRect(cap, Paint()..color = Pulau.ink)
      ..drawRRect(
        cap,
        Paint()
          ..color = edge
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    const m = Offset(21, 29);
    c
      ..drawCircle(
        m,
        17,
        on
            ? (Paint()
                ..shader = const RadialGradient(
                  center: Alignment(-.35, -.45),
                  radius: .95,
                  colors: [Color(0xFFFFF0C2), Pulau.gold, Color(0xFFCB8E22)],
                  stops: [0, .5, 1],
                ).createShader(Rect.fromCircle(center: m, radius: 17)))
            : (Paint()..color = light ? Colors.white : Pulau.night),
      )
      ..drawCircle(
        m,
        17,
        Paint()
          ..color = today
              ? edge
              : on
              ? const Color(0xFFC99A2F)
              : const Color(0xFF7F92A8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = today ? 4 : 3,
      );
    if (on) {
      c.drawPath(
        Path()
          ..moveTo(13, 29)
          ..lineTo(19, 35)
          ..lineTo(30, 23),
        Paint()
          ..color = const Color(0xFF0B5A45)
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 5.5,
      );
    }
  }

  @override
  bool shouldRepaint(_BulbPainter o) =>
      o.on != on || o.today != today || o.light != light;
}
