// Wajik: bentuk dasar Pilar Harian. Garis tepinya sekaligus bilah progres.

import 'package:flutter/material.dart';

import '../../widgets.dart';

/// Garis wajik bersudut tumpul, dimulai dari puncak searah jarum jam.
Path diamondPath(Size s, {double inset = 0}) {
  final c = s.center(Offset.zero);
  final r = s.width / 2 - inset;
  final v = [
    c + Offset(0, -r),
    c + Offset(r, 0),
    c + Offset(0, r),
    c + Offset(-r, 0),
  ];
  const t = .2; // bagian sisi yang dipakai lengkung sudut
  final p = Path();
  for (var i = 0; i < 4; i++) {
    final at = v[i];
    final from = Offset.lerp(at, v[(i + 3) % 4], t)!;
    final to = Offset.lerp(at, v[(i + 1) % 4], t)!;
    i == 0 ? p.moveTo(from.dx, from.dy) : p.lineTo(from.dx, from.dy);
    p.quadraticBezierTo(at.dx, at.dy, to.dx, to.dy);
  }
  return p..close();
}

class _DiamondClip extends CustomClipper<Path> {
  final double inset;
  const _DiamondClip(this.inset);
  @override
  Path getClip(Size size) => diamondPath(size, inset: inset);
  @override
  bool shouldReclip(_DiamondClip old) => old.inset != inset;
}

class _EdgePainter extends CustomPainter {
  final double value, width;
  final Color track, color;
  const _EdgePainter(this.value, this.width, this.track, this.color);

  @override
  void paint(Canvas canvas, Size s) {
    final path = diamondPath(s, inset: width);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, pen..color = track);
    if (value <= 0) return;
    final m = path.computeMetrics().first;
    canvas.drawPath(m.extractPath(0, m.length * value), pen..color = color);
  }

  @override
  bool shouldRepaint(_EdgePainter o) =>
      o.value != value || o.track != track || o.color != color;
}

/// Wajik yang bisa diketuk. Area sentuhnya mengikuti bentuk, jadi wajik yang
/// berdekatan tidak saling mencuri ketukan.
class Diamond extends StatelessWidget {
  /// Setengah diagonal.
  final double r;
  final List<Color> fill;
  final Color edge;

  /// 0..1. Null = tanpa garis progres.
  final double? progress;
  final double stroke;
  final String label;
  final VoidCallback? onTap;
  final Key? tapKey;
  final Widget child;
  const Diamond({
    super.key,
    required this.r,
    required this.fill,
    required this.label,
    required this.child,
    this.edge = Colors.white,
    this.progress,
    this.stroke = 4,
    this.onTap,
    this.tapKey,
  });

  @override
  Widget build(BuildContext context) {
    final p = progress;
    final body = ClipPath(
      clipper: _DiamondClip(p == null ? 0 : stroke * 2.6),
      child: Material(
        type: MaterialType.transparency,
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: fill,
            ),
          ),
          child: InkWell(
            key: tapKey,
            onTap: onTap == null
                ? null
                : () {
                    iosTapBuzz();
                    onTap!();
                  },
            child: SizedBox.expand(child: child),
          ),
        ),
      ),
    );
    return Semantics(
      button: onTap != null,
      label: label,
      onTap: onTap,
      child: ExcludeSemantics(
        child: SizedBox.square(
          dimension: r * 2,
          child: p == null
              ? body
              : TweenAnimationBuilder<double>(
                  tween: Tween(end: p.clamp(0.0, 1.0)),
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 700),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, child) => CustomPaint(
                    painter: _EdgePainter(
                      v,
                      stroke,
                      edge.withValues(alpha: .24),
                      edge,
                    ),
                    child: child,
                  ),
                  child: body,
                ),
        ),
      ),
    );
  }
}
