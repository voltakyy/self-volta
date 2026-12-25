// Pemandangan Pulau Menyala: lima benda di atas bukit, masing-masing
// tersambung kabel ke lampunya. Benda menyala saat target pilarnya tercapai.
// Digambar pada kanvas selebar 390 lalu diperbesar mengikuti lebar layar.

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

  /// Isi botol, 0 sampai 1.
  final double water;

  /// Baris papan jadwal yang tercentang, 0 sampai 3.
  final int checks;

  /// Detak jam fokus; setiap perubahan menggoyang weker.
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
                child: CustomPaint(
                  painter: _ScenePainter(
                    this,
                    Pulau.order.indexOf(widget.selected),
                    widget.checks,
                  ),
                ),
              ),
            ),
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

class _ScenePainter extends CustomPainter {
  final _PulauSceneState s;
  final int sel, checks;
  _ScenePainter(this.s, this.sel, this.checks)
    : super(repaint: Listenable.merge([s._live, s._glow, s._shake]));

  static const _halo = [
    (53.0, 322.0, 84.0),
    (124.0, 300.0, 84.0),
    (204.0, 262.0, 66.0),
    (266.0, 312.0, 84.0),
    (337.0, 336.0, 88.0),
  ];
  static const _foot = [
    Offset(53, 386),
    Offset(124, 350),
    Offset(200, 346),
    Offset(266, 346),
    Offset(337, 386),
  ];
  static const _node = [53.0, 124.0, 195.0, 266.0, 337.0];

  final _fill = Paint();
  final _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  @override
  void paint(Canvas c, Size size) {
    final k = size.width / 390;
    c
      ..clipRect(Offset.zero & size)
      ..scale(k)
      ..translate(0, -200);
    final v = s._now();
    final t = s._live.value * 6; // detik
    final live = s._live.value < 1;
    final full = v.take(5).every((x) => x > .99);

    void solid(Path p, Color color) => c.drawPath(p, _fill..color = color);

    // Langit dan bukit jauh.
    solid(
      Path()
        ..moveTo(0, 210)
        ..quadraticBezierTo(100, 194, 195, 214)
        ..quadraticBezierTo(290, 238, 390, 204)
        ..lineTo(390, 470)
        ..lineTo(0, 470)
        ..close(),
      Pulau.sky,
    );
    solid(
      Path()
        ..moveTo(0, 300)
        ..quadraticBezierTo(90, 262, 195, 296)
        ..quadraticBezierTo(300, 330, 390, 280)
        ..lineTo(390, 470)
        ..lineTo(0, 470)
        ..close(),
      Pulau.petrol,
    );
    for (final (x, y, r) in const [
      (30.0, 232.0, 2.0),
      (82.0, 216.0, 1.5),
      (150.0, 238.0, 2.0),
      (286.0, 226.0, 2.0),
      (352.0, 246.0, 2.5),
    ]) {
      c.drawCircle(Offset(x, y), r, _fill..color = Colors.white);
    }

    for (var i = 0; i < 5; i++) {
      if (v[i] <= 0) continue;
      final (x, y, r) = _halo[i];
      final rect = Rect.fromCircle(center: Offset(x, y), radius: r);
      c.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(
            colors: [
              Pulau.gold.withValues(alpha: v[i]),
              Pulau.gold.withValues(alpha: 0),
            ],
          ).createShader(rect),
      );
    }

    // Rumput.
    final hill = Path()
      ..moveTo(12, 414)
      ..cubicTo(70, 346, 125, 322, 195, 320)
      ..cubicTo(265, 322, 320, 346, 378, 414);
    solid(
      Path.from(hill)
        ..lineTo(378, 470)
        ..lineTo(12, 470)
        ..close(),
      Pulau.grass,
    );
    c.drawPath(
      hill,
      _line
        ..color = Pulau.grassLit
        ..strokeWidth = 5,
    );

    // Kabel dan lampu tiap benda.
    final cables = [
      Path()
        ..moveTo(53, 356)
        ..lineTo(53, 404),
      Path()
        ..moveTo(124, 348)
        ..lineTo(124, 404),
      Path()
        ..moveTo(187, 334)
        ..quadraticBezierTo(187, 370, 195, 404),
      Path()
        ..moveTo(266, 344)
        ..lineTo(266, 404),
      Path()
        ..moveTo(337, 386)
        ..lineTo(337, 404),
    ];
    for (var i = 0; i < 5; i++) {
      final color = Color.lerp(Pulau.ink, Pulau.gold, v[i])!;
      c
        ..drawPath(
          cables[i],
          _line
            ..color = color
            ..strokeWidth = 5,
        )
        ..drawCircle(Offset(_node[i], 406), 8, _fill..color = color)
        ..drawCircle(
          Offset(_node[i], 406),
          8,
          _line
            ..color = Pulau.ink
            ..strokeWidth = 3,
        );
    }

    // Benda yang baru dipilih melompat kecil.
    void thing(int i, VoidCallback draw) {
      c.save();
      if (i == sel && live && t < .45) {
        final up = math.sin(t / .45 * math.pi);
        final f = _foot[i];
        c
          ..translate(f.dx, f.dy - up * 7)
          ..scale(1 - up * .03, 1 + up * .07)
          ..translate(-f.dx, -f.dy);
      }
      draw();
      c.restore();
    }

    thing(0, () => _board(c));
    thing(1, () => _bottle(c, v[5], live ? t : 0));
    thing(2, () => _flag(c, live ? t : 0));
    thing(3, () => _clock(c));
    thing(4, () => _stall(c));

    // Kunang-kunang keluar hanya saat kelimanya menyala.
    if (full) {
      for (final (x, y, r, sp) in const [
        (26.0, 270.0, 4.0, 2.1),
        (90.0, 244.0, 3.0, 2.7),
        (156.0, 286.0, 4.0, 1.9),
        (232.0, 292.0, 3.0, 2.4),
        (300.0, 262.0, 4.0, 2.9),
        (364.0, 276.0, 3.0, 2.2),
      ]) {
        final a = live ? (1 - math.cos(t / sp * 2 * math.pi)) / 2 : 0.0;
        c.drawCircle(
          Offset(x, y - 22 * a),
          r,
          _fill..color = const Color(0xFFF0D79A).withValues(alpha: 1 - .6 * a),
        );
      }
    }
  }

  Paint _ink([double w = 3]) => _line
    ..color = Pulau.ink
    ..strokeWidth = w;

  void _rr(
    Canvas c,
    double x,
    double y,
    double w,
    double h,
    double r,
    Color f,
  ) {
    final box = RRect.fromRectAndRadius(
      Rect.fromLTWH(x, y, w, h),
      Radius.circular(r),
    );
    c
      ..drawRRect(box, _fill..color = f)
      ..drawRRect(box, _ink());
  }

  void _shape(Canvas c, Path p, Color f) => c
    ..drawPath(p, _fill..color = f)
    ..drawPath(p, _ink());

  void _board(Canvas c) {
    c
      ..drawLine(const Offset(30, 350), const Offset(30, 386), _ink(8))
      ..drawLine(const Offset(76, 350), const Offset(76, 386), _ink(8));
    _rr(c, 17, 290, 72, 64, 10, Colors.white);
    const ends = [78.0, 70.0, 76.0];
    for (var i = 0; i < 3; i++) {
      final y = 306.0 + 17 * i;
      c.drawLine(Offset(46, y), Offset(ends[i], y), _ink(4));
      if (i < checks) {
        c.drawPath(
          Path()
            ..moveTo(27, y)
            ..relativeLineTo(4, 4)
            ..relativeLineTo(7, -8),
          _line
            ..color = Pulau.teal
            ..strokeWidth = 4,
        );
      } else {
        c.drawCircle(Offset(32, y), 3, _fill..color = const Color(0xFFB9C7CC));
      }
    }
  }

  void _bottle(Canvas c, double level, double t) {
    _rr(c, 112, 250, 24, 16, 4, Pulau.brick);
    final body = RRect.fromRectAndRadius(
      const Rect.fromLTWH(102, 266, 44, 84),
      const Radius.circular(14),
    );
    c.drawRRect(body, _fill..color = Colors.white);
    if (level > 0) {
      c
        ..save()
        ..clipRRect(body.deflate(3.5));
      final y = 346.5 - 77 * level;
      final p = Path()..moveTo(100, 350);
      final amp = level > .99 ? 0.0 : 2.0;
      for (var x = 100.0; x <= 148; x += 4) {
        p.lineTo(x, y + math.sin(x / 48 * 2 * math.pi + t * 3) * amp);
      }
      c
        ..drawPath(
          p
            ..lineTo(148, 350)
            ..close(),
          _fill..color = Pulau.waterLit,
        )
        ..restore();
    }
    c.drawRRect(body, _ink());
  }

  void _flag(Canvas c, double t) {
    c.drawLine(const Offset(170, 336), const Offset(222, 336), _ink(5));
    _rr(c, 164, 324, 10, 24, 4, Pulau.brick);
    _rr(c, 214, 324, 10, 24, 4, Pulau.brick);
    c.drawLine(
      const Offset(187, 334),
      const Offset(187, 218),
      _line
        ..color = Colors.white
        ..strokeWidth = 6,
    );
    c
      ..drawCircle(const Offset(187, 214), 6, _fill..color = Pulau.gold)
      ..drawCircle(const Offset(187, 214), 6, _ink());
    final w = math.sin(t * 2.6) * 5;
    _shape(
      c,
      Path()
        ..moveTo(190, 222)
        ..quadraticBezierTo(206, 214 + w, 222, 222 + w * .6)
        ..quadraticBezierTo(238, 230 + w, 252, 222 + w)
        ..lineTo(244, 241 + w)
        ..lineTo(252, 260 + w)
        ..quadraticBezierTo(238, 268 + w, 222, 260 + w * .6)
        ..quadraticBezierTo(206, 252 + w, 190, 260)
        ..close(),
      Pulau.flag,
    );
  }

  void _clock(Canvas c) {
    c
      ..save()
      ..translate(266, 346)
      ..rotate(math.sin(s._shake.value * math.pi * 4) * .07)
      ..translate(-266, -346)
      ..drawLine(const Offset(250, 336), const Offset(244, 348), _ink(7))
      ..drawLine(const Offset(282, 336), const Offset(288, 348), _ink(7));
    const r = Radius.circular(13);
    _shape(
      c,
      Path()
        ..moveTo(239, 296)
        ..relativeArcToPoint(const Offset(18, -16), radius: r)
        ..close(),
      Pulau.gold,
    );
    _shape(
      c,
      Path()
        ..moveTo(293, 296)
        ..relativeArcToPoint(
          const Offset(-18, -16),
          radius: r,
          clockwise: false,
        )
        ..close(),
      Pulau.gold,
    );
    const m = Offset(266, 313);
    c
      ..drawCircle(m, 28, _fill..color = Pulau.brick)
      ..drawCircle(m, 28, _ink())
      ..drawCircle(m, 19, _fill..color = Colors.white)
      ..drawCircle(m, 19, _ink())
      ..drawLine(m, const Offset(266, 301), _ink(4))
      ..drawLine(m, const Offset(274, 313), _ink(4))
      ..restore();
  }

  void _stall(Canvas c) {
    c
      ..drawRect(
        const Rect.fromLTWH(306, 322, 62, 64),
        _fill..color = Colors.white,
      )
      ..drawRect(const Rect.fromLTWH(306, 322, 62, 64), _ink());
    _rr(c, 314, 338, 46, 24, 4, Pulau.gold);
    _shape(
      c,
      Path()..addPolygon(const [
        Offset(310, 298),
        Offset(364, 298),
        Offset(376, 322),
        Offset(298, 322),
      ], true),
      Pulau.brick,
    );
    _shape(
      c,
      Path()..addPolygon(const [
        Offset(328, 298),
        Offset(346, 298),
        Offset(350, 322),
        Offset(324, 322),
      ], true),
      Colors.white,
    );
    for (var i = 0; i < 3; i++) {
      _shape(
        c,
        Path()
          ..moveTo(298.0 + 26 * i, 322)
          ..relativeArcToPoint(
            const Offset(26, 0),
            radius: const Radius.elliptical(13, 11),
            clockwise: false,
          )
          ..close(),
        i.isEven ? Colors.white : Pulau.brick,
      );
    }
  }

  @override
  bool shouldRepaint(_ScenePainter o) => true;
}

/// Batu di bawah ruang, supaya pulaunya terasa melayang.
class RockPainter extends CustomPainter {
  const RockPainter();
  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / 390, s.height / 96);
    void p(List<Offset> o, Color color) =>
        c.drawPath(Path()..addPolygon(o, true), Paint()..color = color);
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
        Paint()
          ..color = on
              ? Pulau.gold
              : light
              ? Colors.white
              : Pulau.night,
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
