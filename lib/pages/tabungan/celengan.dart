// Celengan babi. Perutnya tembus pandang: tumpukan koin naik sesuai
// persentase tabungan. Kepala, telinga, ekor, dan kaki digambar terpisah
// supaya babinya bisa bernapas, menoleh, berkedip, dan melompat.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../widgets.dart' show iosTapBuzz;
import '../home/pulau_scene.dart' show Pulau;

/// Sikap babi pada satu saat. Semua nol = berdiri diam.
class PigPose {
  /// Detik berjalan untuk gerak santai, dan kuatnya (0 sampai 1).
  final double time, life;

  /// Koin jatuh dan goyangan, 0 sampai 1. Nilai 1 = tidak sedang bergerak.
  final double drop, shake;
  const PigPose({this.time = 0, this.life = 0, this.drop = 1, this.shake = 1});
}

class PigFigure extends StatelessWidget {
  /// Isi 0 sampai 1.
  final double level;
  final double width;
  final PigPose pose;
  const PigFigure({
    super.key,
    required this.level,
    required this.width,
    this.pose = const PigPose(),
  });

  static const ratio = 240 / 200;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    height: width / ratio,
    child: CustomPaint(painter: _PigPainter(level.clamp(0.0, 1.0), pose)),
  );
}

/// Celengan di halaman Tabungan. [coins] yang bertambah memutar koin masuk;
/// diketuk, babinya bergoyang seperti celengan yang dikocok.
class PigBank extends StatefulWidget {
  final double level, width;
  final int coins;
  const PigBank({
    super.key,
    required this.level,
    required this.width,
    required this.coins,
  });

  @override
  State<PigBank> createState() => _PigBankState();
}

class _PigBankState extends State<PigBank> with TickerProviderStateMixin {
  static const _span = 14.0;
  // Gerak santai berhenti sendiri supaya layar yang didiamkan tidak
  // menghabiskan baterai; setiap sentuhan atau setoran memulainya lagi.
  late final _life = AnimationController(
    vsync: this,
    duration: Duration(seconds: _span.toInt()),
    value: 1,
  );
  late final _drop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1150),
    value: 1,
  );
  late final _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 750),
    value: 1,
  );

  bool get _still => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_still && _life.value == 1) _life.forward(from: 0);
  }

  @override
  void didUpdateWidget(covariant PigBank old) {
    super.didUpdateWidget(old);
    if (_still || widget.coins == old.coins) return;
    (widget.coins > old.coins ? _drop : _shake).forward(from: 0);
    _life.forward(from: 0);
  }

  void _tap() {
    iosTapBuzz();
    if (_still) return;
    _shake.forward(from: 0);
    _life.forward(from: 0);
  }

  @override
  void dispose() {
    _life.dispose();
    _drop.dispose();
    _shake.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    key: const Key('celengan'),
    onTap: _tap,
    child: TweenAnimationBuilder<double>(
      tween: Tween(end: widget.level),
      duration: Duration(milliseconds: _still ? 0 : 1200),
      curve: Curves.easeInOutCubic,
      builder: (_, v, _) => AnimatedBuilder(
        animation: Listenable.merge([_life, _drop, _shake]),
        builder: (_, _) {
          final t = _life.value * _span;
          return PigFigure(
            level: v,
            width: widget.width,
            pose: PigPose(
              time: t,
              life: _life.value == 1
                  ? 0
                  : math.min(1, math.min(t / .6, (_span - t) / 1.2)),
              drop: _drop.value,
              shake: _shake.value,
            ),
          );
        },
      ),
    ),
  );
}

class _PigPainter extends CustomPainter {
  final double level;
  final PigPose pose;
  const _PigPainter(this.level, this.pose);

  static const _skin = Color(0xFFF2A08A);
  static const _skinLit = Color(0xFFF9BFAE);
  static const _coral = Color(0xFFDE6A4A);
  static const _hoof = Color(0xFF8E3420);
  static const _glass = Color(0xFFFDEEE8);
  static const _coin = Color(0xFFE8B548);
  static const _coinEdge = Color(0xFF9A6A14);

  // Perut seperti buah pir yang rebah: berat di belakang, menyempit ke leher.
  static final _body = Path()
    ..moveTo(28, 116)
    ..cubicTo(24, 78, 58, 50, 104, 48)
    ..cubicTo(140, 46, 172, 58, 184, 86)
    ..cubicTo(196, 118, 186, 152, 154, 168)
    ..cubicTo(124, 182, 78, 182, 52, 164)
    ..cubicTo(36, 152, 30, 136, 28, 116)
    ..close();

  static final _head = Path()
    ..moveTo(146, 92)
    ..cubicTo(148, 66, 168, 52, 190, 54)
    ..cubicTo(214, 56, 230, 74, 230, 98)
    ..cubicTo(230, 126, 212, 144, 186, 143)
    ..cubicTo(160, 142, 144, 120, 146, 92)
    ..close();

  double _pulse(double t, double at, double len) =>
      t < at || t > at + len ? 0 : math.sin((t - at) / len * math.pi);

  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / 240);
    final fill = Paint();
    final ink = Paint()
      ..color = Pulau.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    void shape(Path p, Color color) => c
      ..drawPath(p, fill..color = color)
      ..drawPath(p, ink);

    final t = pose.time, life = pose.life;
    final breath = math.sin(t * 2.3) * life;
    final d = pose.drop, sh = pose.shake;

    // Koin masuk: menengok ke atas, mengejan, melompat, mendarat empuk.
    final look = d < .42
        ? math.sin(d / .42 * math.pi / 2)
        : math.max(0, 1 - (d - .42) / .2);
    final brace = d > .3 && d < .5 ? math.sin((d - .3) / .2 * math.pi) : 0.0;
    final hop = d > .48 && d < .78 ? math.sin((d - .48) / .3 * math.pi) : 0.0;
    final land = d > .76 && d < 1
        ? math.sin((d - .76) / .24 * math.pi * 2) * (1 - (d - .76) / .24)
        : 0.0;
    final wob = sh < 1 ? math.sin(sh * math.pi * 6) * (1 - sh) : 0.0;
    final squash = brace * .06 + land * .07 - hop * .05 + breath * .012;
    final jump = hop * 13 + (sh < 1 ? math.sin(sh * math.pi).abs() * 4 : 0);

    // Bayangan mengecil saat babinya terangkat.
    c.drawOval(
      Rect.fromCenter(
        center: const Offset(116, 195),
        width: 150 - jump * 3,
        height: 7,
      ),
      fill..color = const Color(0x33101B31),
    );

    // Volume dijaga: memendek berarti melebar.
    c
      ..translate(116, 194 - jump)
      ..rotate(wob * .07)
      ..scale(1 + squash * .8, 1 - squash)
      ..translate(-116, -194);

    // Ekor keriting bergoyang.
    c
      ..save()
      ..translate(32, 106)
      ..rotate(
        math.sin(t * 7) * .22 * life * (.35 + _pulse(t % 5, 1.6, 1.6)) +
            wob * .5,
      )
      ..drawPath(
        Path()
          ..moveTo(2, 2)
          ..cubicTo(-14, 8, -24, -4, -16, -13)
          ..cubicTo(-9, -20, 0, -10, -8, -4)
          ..cubicTo(-14, 0, -24, -10, -20, -22),
        ink,
      )
      ..restore();

    // Kaki pendek meruncing; yang depan melangkah sedikit saat menoleh.
    void leg(double x, double lean, bool near) {
      final bottom = near ? 193.0 : 188.0;
      final p = Path()
        ..moveTo(x - 15, 146)
        ..cubicTo(x - 14, 166, x - 12 + lean, 176, x - 11 + lean, bottom - 5)
        ..quadraticBezierTo(x - 11 + lean, bottom, x - 6 + lean, bottom)
        ..lineTo(x + 8 + lean, bottom)
        ..quadraticBezierTo(x + 13 + lean, bottom, x + 13 + lean, bottom - 5)
        ..cubicTo(x + 13 + lean, 176, x + 16, 166, x + 17, 146)
        ..close();
      c
        ..drawPath(p, fill..color = near ? _skin : _coral)
        ..save()
        ..clipPath(p)
        ..drawRect(
          Rect.fromLTWH(x - 30, bottom - 10, 64, 14),
          fill..color = _hoof,
        )
        ..restore()
        ..drawPath(p, ink);
    }

    leg(88, 3, false);
    leg(164, 5, false);
    leg(60, -3, true);
    leg(136, 2, true);

    // Perut kaca.
    c
      ..drawPath(_body, fill..color = _glass)
      ..save()
      ..clipPath(_body);
    // Koin jatuh dari lubang atas ke dasar tumpukan di dalam perut kaca.
    if (d >= .34 && d < .74) {
      final f = ((d - .34) / .40).clamp(0.0, 1.0);
      final ease = f * f;
      final pileTop = (180 - 134 * level).clamp(62.0, 174.0);
      final cy = 48.0 + (pileTop - 48.0) * ease;
      final cx = 103.0 + math.sin(f * math.pi * 2.5) * 4.0 * (1 - f);
      c
        ..save()
        ..translate(cx, cy)
        ..rotate(.45 * math.sin(f * 6));
      final innerR = Rect.fromCenter(
        center: Offset.zero,
        width: 24 * (.45 + .55 * math.cos(f * math.pi * 2.5).abs()),
        height: 22,
      );
      c
        ..drawOval(innerR, fill..color = const Color(0xFFF5C856))
        ..drawOval(innerR, ink..strokeWidth = 2.6)
        ..restore();
      ink.strokeWidth = 4.2;
    }
    if (level > 0) {
      _coins(c, hop + (sh < 1 ? math.sin(sh * math.pi) * .7 : 0), wob);
    }
    // Sisi bawah lebih gelap supaya perutnya terasa bulat.
    c
      ..drawPath(
        Path.combine(
          PathOperation.difference,
          Path()..addRect(const Rect.fromLTWH(10, 30, 200, 170)),
          _body.shift(const Offset(-4, -13)),
        ),
        fill..color = const Color(0x26701F10),
      )
      ..restore()
      ..drawPath(_body, ink)
      ..drawPath(
        Path()
          ..moveTo(42, 104)
          ..cubicTo(44, 84, 56, 71, 72, 64),
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 7,
      )
      ..drawCircle(const Offset(84, 60), 3.5, fill..color = Colors.white);

    // Celah koin di punggung.
    c.drawPath(
      Path()
        ..moveTo(84, 50)
        ..quadraticBezierTo(103, 45.5, 122, 48.5),
      ink..strokeWidth = 9,
    );
    ink.strokeWidth = 4.2;

    _drawHead(c, fill, ink, shape, look.toDouble(), breath, wob, hop);

    if (d < .36) {
      final f = d / .36, y = -38 + 86 * f * f;
      c
        ..save()
        ..clipRect(const Rect.fromLTWH(60, -90, 90, 138))
        ..translate(103, y)
        ..rotate(.3 * math.sin(f * 5));
      final r = Rect.fromCenter(
        center: Offset.zero,
        width: 28 * (.3 + .7 * math.cos(f * math.pi * 2).abs()),
        height: 28,
      );
      c
        ..drawOval(r, fill..color = _coin)
        ..drawOval(r, ink..strokeWidth = 3)
        ..restore();
    }
  }

  void _drawHead(
    Canvas c,
    Paint fill,
    Paint ink,
    void Function(Path, Color) shape,
    double look,
    double breath,
    double wob,
    double hop,
  ) {
    final t = pose.time, life = pose.life;
    c
      ..save()
      ..translate(160, 118 - breath * 1.2)
      ..rotate(-.04 + math.sin(t * 1.1) * .035 * life - look * .16 + wob * .12)
      ..translate(-160, -118);

    // Telinga terkulai; satu berkedut sesekali.
    final flick = _pulse(t % 4.6, 2.4, .35) * life;
    void ear(Offset at, double turn, double size, Color a, Color b) {
      c
        ..save()
        ..translate(at.dx, at.dy)
        ..rotate(turn)
        ..scale(size);
      shape(
        Path()
          ..moveTo(-13, 8)
          ..cubicTo(-20, -14, -10, -32, 6, -33)
          ..cubicTo(20, -33, 25, -20, 20, -12)
          ..cubicTo(14, -4, 14, 2, 13, 9)
          ..close(),
        a,
      );
      c
        ..drawPath(
          Path()
            ..moveTo(-6, 3)
            ..cubicTo(-10, -11, -4, -24, 5, -25)
            ..cubicTo(8, -14, 5, -4, 5, 4)
            ..close(),
          fill..color = b,
        )
        ..restore();
    }

    ear(Offset(208, 62), .5 + hop * .3, .82, _coral, _hoof);
    shape(_head, _skin);
    // Cahaya di dahi.
    c
      ..save()
      ..clipPath(_head)
      ..drawOval(const Rect.fromLTWH(160, 48, 62, 34), fill..color = _skinLit)
      ..restore()
      ..drawPath(_head, ink);
    ear(
      const Offset(166, 66),
      -.42 - flick * .35 - hop * .35 + look * .1,
      1,
      _skin,
      _coral,
    );

    // Pipi.
    c
      ..drawOval(const Rect.fromLTWH(160, 108, 20, 13), fill..color = _coral)
      ..drawOval(const Rect.fromLTWH(217, 104, 10, 12), fill);

    // Mata: berkedip, melirik ke koin, dan tersenyum saat penuh.
    final b = t % 4.6;
    final blink = math.max(
      _pulse(b, 1.3, .16),
      math.max(_pulse(b, 3.5, .14), _pulse(b, 3.72, .14)),
    );
    void eye(Offset o, double r) {
      if (level >= 1 || blink * life > .5 || hop > .3) {
        c.drawArc(
          Rect.fromCenter(
            center: o.translate(0, 2),
            width: r * 2.1,
            height: r * 1.8,
          ),
          math.pi * 1.08,
          math.pi * .84,
          false,
          ink,
        );
        return;
      }
      c
        ..drawOval(
          Rect.fromCenter(center: o, width: r * 1.8, height: r * 2.2),
          fill..color = Pulau.ink,
        )
        ..drawCircle(
          o.translate(r * .25 - look * 3, -r * .4 - look * 1.5),
          r * .36,
          fill..color = Colors.white,
        );
    }

    eye(const Offset(178, 93), 6.6);
    eye(const Offset(217, 91), 5.6);

    // Moncong menghadap tiga perempat, dengan senyum di bawahnya.
    c.drawPath(
      Path()
        ..moveTo(188, 125)
        ..quadraticBezierTo(199, level >= 1 || hop > .3 ? 140 : 133, 212, 124),
      ink..strokeWidth = 3.6,
    );
    ink.strokeWidth = 4.2;
    c
      ..save()
      ..translate(201, 109)
      ..rotate(-.08);
    final snout = Path()
      ..addOval(Rect.fromCenter(center: Offset.zero, width: 38, height: 28));
    shape(snout, _coral);
    c
      ..drawOval(
        Rect.fromCenter(center: const Offset(-6.5, 0), width: 5.5, height: 9),
        fill..color = Pulau.ink,
      )
      ..drawOval(
        Rect.fromCenter(center: const Offset(6.5, 0), width: 5.5, height: 9),
        fill,
      )
      ..restore()
      ..restore();
  }

  void _coins(Canvas c, double toss, double slide) {
    final fill = Paint();
    final edge = Paint()
      ..color = _coinEdge
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final top = 180 - 134 * level;
    // Tumpukan menggunung di bawah celah, rata saat penuh.
    double surface(double x) =>
        top +
        (level < 1 ? 13 * math.pow((x - 104) / 84, 2) : 0) +
        slide * (x - 104) * .1;
    final heap = Path()..moveTo(20, 190);
    for (var x = 20.0; x <= 200; x += 6) {
      heap.lineTo(x, surface(x) + 7);
    }
    c.drawPath(
      heap
        ..lineTo(200, 190)
        ..close(),
      fill..color = const Color(0xFFC98F2A),
    );
    var row = 0;
    for (var y = 178.0; y > top - 6; y -= 12.5, row++) {
      for (var x = 22.0 + (row.isOdd ? 10.5 : 0); x < 200; x += 21) {
        final a = math.sin(x * 12.9 + row * 78.2);
        final e = math.cos(x * 7.3 + row * 41.7);
        final base = Offset(x + a * 5, y + e * 3.5);
        if (base.dy < surface(base.dx)) continue;
        // Koin di atas terlempar lebih tinggi daripada yang tertimbun.
        final free = (1 - (base.dy - top) / 60).clamp(0.0, 1.0);
        final o = base.translate(
          slide * 5 * free,
          -toss * free * (7 + 6 * a.abs()),
        );
        // Kemiringannya berbeda-beda, jadi tidak tampak seperti sisik.
        c
          ..save()
          ..translate(o.dx, o.dy)
          ..rotate(a * 1.2 + toss * a);
        final r = Rect.fromCenter(
          center: Offset.zero,
          width: 23,
          height: 15 + 7 * e.abs(),
        );
        c
          ..drawOval(r, fill..color = a > .3 ? const Color(0xFFF0C766) : _coin)
          ..drawOval(r, edge)
          ..drawLine(
            Offset(-4, -r.height * .16),
            Offset(4, -r.height * .16),
            edge,
          )
          ..restore();
      }
    }
  }

  @override
  bool shouldRepaint(_PigPainter o) => o.level != level || o.pose != pose;
}
