// Celengan babi. Badannya tembus pandang: tumpukan koin di dalamnya naik
// sesuai persentase tabungan, koin baru jatuh lewat celah di punggung.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../home/pulau_scene.dart' show Pulau;

class PigFigure extends StatelessWidget {
  /// Isi 0 sampai 1.
  final double level;
  final double width;

  /// Waktu koin jatuh 0 sampai 1; 1 = diam.
  final double drop;
  const PigFigure({
    super.key,
    required this.level,
    required this.width,
    this.drop = 1,
  });

  static const ratio = 240 / 196;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    height: width / ratio,
    child: CustomPaint(painter: _PigPainter(level.clamp(0.0, 1.0), drop)),
  );
}

/// Celengan di halaman Tabungan: isinya bergerak halus, dan [coins] yang
/// bertambah memutar animasi koin masuk.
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

class _PigBankState extends State<PigBank> with SingleTickerProviderStateMixin {
  late final _drop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    value: 1,
  );

  bool get _still => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  @override
  void didUpdateWidget(covariant PigBank old) {
    super.didUpdateWidget(old);
    if (widget.coins > old.coins && !_still) _drop.forward(from: 0);
  }

  @override
  void dispose() {
    _drop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: widget.level),
    duration: Duration(milliseconds: _still ? 0 : 1100),
    curve: Curves.easeInOutCubic,
    builder: (_, v, _) => AnimatedBuilder(
      animation: _drop,
      builder: (_, _) =>
          PigFigure(level: v, width: widget.width, drop: _drop.value),
    ),
  );
}

class _PigPainter extends CustomPainter {
  final double level, drop;
  const _PigPainter(this.level, this.drop);

  static const _coral = Color(0xFFDE6A4A);
  static const _coralDark = Color(0xFFB9452A);
  static const _shell = Color(0xFFFBE6DD);
  static const _coin = Color(0xFFE8B548);
  static const _coinEdge = Color(0xFF9A6A14);

  static final _body = Path.combine(
    PathOperation.union,
    Path()..addOval(const Rect.fromLTWH(22, 42, 172, 132)),
    Path()..addOval(const Rect.fromLTWH(136, 58, 84, 88)),
  );

  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / 240);
    final fill = Paint();
    final ink = Paint()
      ..color = Pulau.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    void shape(Path p, Color color) => c
      ..drawPath(p, fill..color = color)
      ..drawPath(p, ink);

    // Badan memendek sebentar saat koin masuk.
    final hit = drop > .55 && drop < 1
        ? math.sin((drop - .55) / .45 * math.pi)
        : 0.0;
    c
      ..translate(120, 194)
      ..scale(1 + hit * .03, 1 - hit * .05)
      ..translate(-120, -194);

    // Ekor.
    c.drawPath(
      Path()
        ..moveTo(25, 100)
        ..cubicTo(4, 100, 2, 78, 14, 78)
        ..cubicTo(24, 78, 20, 94, 8, 90),
      ink,
    );

    void leg(double x, Color color) => shape(
      Path()..addRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(x, 146, 27, 46),
          bottomLeft: const Radius.circular(7),
          bottomRight: const Radius.circular(7),
        ),
      ),
      color,
    );
    leg(78, _coralDark);
    leg(158, _coralDark);
    leg(50, _coral);
    leg(130, _coral);

    // Telinga jauh.
    shape(
      Path()
        ..moveTo(186, 66)
        ..quadraticBezierTo(196, 40, 212, 42)
        ..quadraticBezierTo(212, 62, 204, 78)
        ..close(),
      _coralDark,
    );

    // Badan kaca dan koinnya.
    c
      ..drawPath(_body, fill..color = _shell)
      ..save()
      ..clipPath(_body);
    if (level > 0) {
      final top = 176 - 136 * level;
      // Permukaan tumpukan sedikit menggunung di bawah celah.
      double surface(double x) =>
          top +
          8 * math.pow((x - 108) / 86, 2).toDouble() * (level < 1 ? 1 : 0);
      final heap = Path()..moveTo(18, 180);
      for (var x = 18.0; x <= 224; x += 6) {
        heap.lineTo(x, surface(x) + 5);
      }
      c.drawPath(
        heap
          ..lineTo(224, 180)
          ..close(),
        fill..color = const Color(0xFFC98F2A),
      );
      final edge = Paint()
        ..color = _coinEdge
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      var row = 0;
      for (var y = 170.0; y > top - 4; y -= 14, row++) {
        for (var x = 24.0 + (row.isOdd ? 9 : 0); x < 222; x += 18) {
          // Letaknya sedikit acak tapi tetap: tidak berkedip saat naik.
          final j = math.sin(x * 12.9 + row * 78.2);
          final o = Offset(x + j * 2.5, y + math.cos(x + row * 3) * 2);
          if (o.dy < surface(o.dx)) continue;
          c
            ..drawCircle(o, 10, fill..color = _coin)
            ..drawCircle(o, 10, edge)
            ..drawCircle(o, 5.5, edge..strokeWidth = 1.4);
          edge.strokeWidth = 2;
        }
      }
    }
    c
      ..restore()
      ..drawPath(_body, ink)
      // Kilap kaca.
      ..drawArc(
        const Rect.fromLTWH(36, 56, 140, 106),
        math.pi * 1.02,
        math.pi * .24,
        false,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 7,
      );

    // Celah koin.
    c.drawLine(
      const Offset(86, 43),
      const Offset(124, 43),
      ink..strokeWidth = 9,
    );
    ink.strokeWidth = 4.5;

    // Wajah.
    shape(
      Path()
        ..moveTo(150, 72)
        ..quadraticBezierTo(150, 42, 168, 38)
        ..quadraticBezierTo(180, 54, 178, 74)
        ..quadraticBezierTo(164, 82, 150, 72)
        ..close(),
      _coral,
    );
    // Topeng wajah menjaga mata tetap terbaca di depan tumpukan koin.
    c.drawCircle(const Offset(194, 92), 10, fill..color = _shell);
    if (level >= 1) {
      c.drawArc(
        const Rect.fromLTWH(188, 88, 13, 11),
        math.pi,
        math.pi,
        false,
        ink..strokeWidth = 4,
      );
      ink.strokeWidth = 4.5;
    } else {
      c
        ..drawCircle(const Offset(194, 92), 6, fill..color = Pulau.ink)
        ..drawCircle(const Offset(196, 90), 2, fill..color = Colors.white);
    }
    shape(
      Path()..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(203, 94, 30, 36),
          const Radius.circular(13),
        ),
      ),
      _coral,
    );
    c
      ..drawLine(const Offset(214, 107), const Offset(214, 116), ink)
      ..drawLine(const Offset(224, 107), const Offset(224, 116), ink);

    // Koin yang jatuh hilang saat menyentuh celah.
    if (drop < .55) {
      final f = drop / .55;
      final y = -20 + 60 * f * f;
      c
        ..save()
        ..clipRect(const Rect.fromLTWH(60, -60, 90, 101))
        ..translate(105, y)
        ..rotate(f * 1.2);
      final r = Rect.fromCenter(
        center: Offset.zero,
        width: 26 * (.35 + .65 * math.cos(f * math.pi * 2).abs()),
        height: 26,
      );
      c
        ..drawOval(r, fill..color = _coin)
        ..drawOval(r, ink..strokeWidth = 3)
        ..restore();
      ink.strokeWidth = 4.5;
    }
  }

  @override
  bool shouldRepaint(_PigPainter o) => o.level != level || o.drop != drop;
}
