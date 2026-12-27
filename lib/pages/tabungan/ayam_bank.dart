// Celengan ayam jago 3D (.webp transparan) di atas meja bulat kayu planks,
// dengan tumpukan koin dinamis (0–100%), fisika koin 3D jatuh & memantul,
// serta suara real-time "cling → krrrrr" saat koin mendarat.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../services/alarm_audio.dart';
import '../../widgets.dart' show iosTapBuzz;

/// Meja bulat kayu planks yang rata & punya ketebalan sisi untuk dudukan ayam.
class RoundPlankTable extends StatelessWidget {
  final double width;
  const RoundPlankTable({super.key, required this.width});

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: SizedBox(
      width: width,
      height: width * 0.27,
      child: CustomPaint(painter: _RoundPlankPainter()),
    ),
  );
}

class _RoundPlankPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final topRect = Rect.fromLTWH(0, h * 0.04, w, h * 0.68);
    final edgeRect = topRect.shift(Offset(0, h * 0.22));

    // Bayangan lembut di bawah meja
    c.drawOval(
      Rect.fromLTWH(w * 0.07, h * 0.56, w * 0.86, h * 0.42),
      Paint()..color = const Color(0x28090D16),
    );
    c.drawOval(
      Rect.fromLTWH(w * 0.13, h * 0.64, w * 0.74, h * 0.30),
      Paint()..color = const Color(0x36090D16),
    );

    // Sisi tebal meja kayu (silinder bawah)
    final sidePath = Path()
      ..moveTo(topRect.left, topRect.center.dy)
      ..lineTo(edgeRect.left, edgeRect.center.dy)
      ..arcTo(edgeRect, math.pi, -math.pi, false)
      ..lineTo(topRect.right, topRect.center.dy)
      ..close();
    c.drawPath(
      sidePath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            Color(0xFF4A2814),
            Color(0xFF6B3D22),
            Color(0xFF7E492A),
            Color(0xFF563019),
            Color(0xFF3E2010),
          ],
        ).createShader(Rect.fromLTWH(0, topRect.center.dy, w, h * 0.5)),
    );

    // Permukaan atas meja bulat kayu planks
    final topPath = Path()..addOval(topRect);
    c
      ..save()
      ..clipPath(topPath)
      ..drawRect(
        topRect,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFFC28E5C),
              Color(0xFFA97445),
              Color(0xFF8C5A31),
            ],
          ).createShader(topRect),
      );

    // Garis sambungan papan kayu (planks) horizontal
    final seam = Paint()
      ..color = const Color(0x553E2010)
      ..strokeWidth = 1.4;
    final sheen = Paint()
      ..color = const Color(0x28FFE4C4)
      ..strokeWidth = 1.0;
    for (final frac in const [0.24, 0.49, 0.75]) {
      final y = topRect.top + topRect.height * frac;
      c
        ..drawLine(Offset(0, y), Offset(w, y), seam)
        ..drawLine(Offset(0, y + 1.5), Offset(w, y + 1.5), sheen);
    }

    // Serat kayu halus
    final grain = Paint()
      ..color = const Color(0x1E4A2814)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    for (var i = 0; i < 6; i++) {
      final y = topRect.top + topRect.height * (0.12 + i * 0.14);
      final p = Path()
        ..moveTo(w * 0.04, y)
        ..quadraticBezierTo(w * 0.35, y + (i.isEven ? 2.5 : -2.2), w * 0.96, y);
      c.drawPath(p, grain);
    }
    c.restore();

    // Rim cahaya tipis di bibir atas meja
    c.drawOval(
      topRect,
      Paint()
        ..color = const Color(0x45FFE8CC)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
  }

  @override
  bool shouldRepaint(covariant _RoundPlankPainter old) => false;
}

/// Celengan ayam jago 3D interaktif dengan fisika koin 3D & suara real-time.
class RoosterBank extends StatefulWidget {
  final double level;
  final double width;
  final int coins;
  final bool grounded;
  const RoosterBank({
    super.key,
    required this.level,
    required this.width,
    required this.coins,
    this.grounded = true,
  });

  /// Rasio lebar / tinggi aset `ayam_kosong.webp` (512 × 586).
  static const ratio = 512 / 586;

  @override
  State<RoosterBank> createState() => _RoosterBankState();
}

class _RoosterBankState extends State<RoosterBank>
    with TickerProviderStateMixin {
  late final _drop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1250),
    value: 1.0,
  );
  late final _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 680),
    value: 1.0,
  );
  bool _soundPlayed = false;

  bool get _still => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  @override
  void initState() {
    super.initState();
    _drop.addListener(_onDropTick);
  }

  void _onDropTick() {
    // Bunyikan "cling → krrrrr" tepat saat koin pertama menyentuh tumpukan.
    if (!_soundPlayed && _drop.value >= 0.40 && _drop.value < 0.99) {
      _soundPlayed = true;
      iosTapBuzz();
      AlarmAudio.playCoinDrop();
    }
  }

  @override
  void didUpdateWidget(covariant RoosterBank old) {
    super.didUpdateWidget(old);
    if (widget.coins == old.coins) return;
    if (widget.coins > old.coins) {
      _soundPlayed = false;
      if (_still) {
        AlarmAudio.playCoinDrop();
      } else {
        _drop.forward(from: 0);
      }
    } else if (!_still) {
      _shake.forward(from: 0);
    }
  }

  void _tap() {
    iosTapBuzz();
    if (!_still) _shake.forward(from: 0);
  }

  @override
  void dispose() {
    _drop.removeListener(_onDropTick);
    _drop.dispose();
    _shake.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.width;
    final h = w / RoosterBank.ratio;
    return GestureDetector(
      key: const Key('celengan'),
      onTap: _tap,
      child: SizedBox(
        width: w,
        height: h,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: widget.level.clamp(0.0, 1.0)),
          duration: Duration(milliseconds: _still ? 0 : 950),
          curve: Curves.easeOutCubic,
          builder: (_, lvl, _) => AnimatedBuilder(
            animation: Listenable.merge([_drop, _shake]),
            builder: (_, _) {
              final d = _drop.value;
              final sh = _shake.value;
              final wob =
                  sh < 1 ? math.sin(sh * math.pi * 6) * (1 - sh) : 0.0;
              final hop = d > 0.42 && d < 0.68
                  ? math.sin((d - 0.42) / 0.26 * math.pi)
                  : 0.0;
              final impact = d > 0.42 && d < 0.85
                  ? math.sin((d - 0.42) / 0.43 * math.pi * 2) *
                        (1 - (d - 0.42) / 0.43)
                  : 0.0;
              final scaleX = 1.0 + impact.abs() * 0.025;
              final scaleY = 1.0 - impact.abs() * 0.025;

              return Transform.translate(
                offset: Offset(0, -hop * 5.0),
                child: Transform.rotate(
                  alignment: Alignment.bottomCenter,
                  angle: wob * 0.045,
                  child: Transform.scale(
                    alignment: Alignment.bottomCenter,
                    scaleX: scaleX,
                    scaleY: scaleY,
                    child: RepaintBoundary(
                      child: Stack(
                        clipBehavior: Clip.none,
                        fit: StackFit.expand,
                        children: [
                          if (widget.grounded) ...[
                            // Bayangan pijakan kaki belakang agar menempel di papan kayu.
                            Positioned(
                              left: w * 0.48,
                              right: w * 0.22,
                              bottom: h * 0.070,
                              height: h * 0.045,
                              child: const IgnorePointer(
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.all(
                                      Radius.elliptical(99, 24),
                                    ),
                                    gradient: RadialGradient(
                                      colors: [
                                        Color(0x641D0B02),
                                        Color(0x281D0B02),
                                        Color(0x001D0B02),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            // Bayangan pijakan kaki depan tepat di tengah permukaan meja.
                            Positioned(
                              left: w * 0.30,
                              right: w * 0.32,
                              bottom: h * 0.014,
                              height: h * 0.056,
                              child: const IgnorePointer(
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.all(
                                      Radius.elliptical(99, 24),
                                    ),
                                    gradient: RadialGradient(
                                      colors: [
                                        Color(0x761A0902),
                                        Color(0x321A0902),
                                        Color(0x001A0902),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                          // Gambar ayam jago 3D (.webp transparan, perut kaca kosong).
                          Image.asset(
                            'assets/pulau/ayam_kosong.webp',
                            fit: BoxFit.contain,
                            cacheWidth: (w * 2.5).round().clamp(160, 420),
                            filterQuality: FilterQuality.medium,
                          ),
                          // Lapisan tumpukan koin dinamis + pantulan kaca + koin 3D jatuh.
                          CustomPaint(
                            painter: _AyamCoinsPainter(
                              level: lvl,
                              drop: d,
                              shake: wob,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _AyamCoinsPainter extends CustomPainter {
  final double level;
  final double drop;
  final double shake;
  const _AyamCoinsPainter({
    required this.level,
    required this.drop,
    required this.shake,
  });

  Path _bellyPath(Size s) {
    final w = s.width, h = s.height;
    // Bezier mengikuti lengkung DALAM bingkai kaca `ayam_kosong.webp` secara presisi.
    return Path()
      ..moveTo(w * 0.305, h * 0.495)
      ..cubicTo(w * 0.405, h * 0.502, w * 0.505, h * 0.492, w * 0.592, h * 0.486)
      ..cubicTo(w * 0.658, h * 0.484, w * 0.692, h * 0.542, w * 0.690, h * 0.608)
      ..cubicTo(w * 0.688, h * 0.678, w * 0.628, h * 0.728, w * 0.520, h * 0.734)
      ..cubicTo(w * 0.415, h * 0.740, w * 0.312, h * 0.708, w * 0.270, h * 0.648)
      ..cubicTo(w * 0.232, h * 0.592, w * 0.244, h * 0.512, w * 0.305, h * 0.495)
      ..close();
  }

  /// Koin emas logam pipih dengan ketebalan sisi 3D (bukan bulat/bola kecil).
  void _drawCoin3D(
    Canvas c,
    Offset center,
    double rx,
    double ry,
    double tilt,
    double bright,
  ) {
    c
      ..save()
      ..translate(center.dx, center.dy)
      ..rotate(tilt);

    final thick = math.max(2.2, ry * 0.78);
    // Dinding samping koin (emas perunggu gelap agar terlihat keping tebal)
    final edgeRect = Rect.fromCenter(
      center: Offset(0, thick),
      width: rx * 2,
      height: ry * 2,
    );
    final sidePath = Path()
      ..moveTo(-rx, 0)
      ..lineTo(-rx, thick)
      ..arcTo(edgeRect, math.pi, -math.pi, false)
      ..lineTo(rx, 0)
      ..close();
    c.drawPath(
      sidePath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            Color(0xFF7B4D08),
            Color(0xFFB87B14),
            Color(0xFFE0A628),
            Color(0xFF9E680D),
            Color(0xFF6B4105),
          ],
        ).createShader(Rect.fromLTWH(-rx, 0, rx * 2, thick + ry)),
    );

    // Muka atas koin pipih mengilap
    final faceRect = Rect.fromCenter(
      center: Offset.zero,
      width: rx * 2,
      height: ry * 2,
    );
    c
      ..drawOval(
        faceRect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.lerp(
                const Color(0xFFFFF6C2),
                const Color(0xFFF6C644),
                (1 - bright).clamp(0.0, 1.0),
              )!,
              const Color(0xFFE7A922),
              const Color(0xFFB97A10),
            ],
          ).createShader(faceRect),
      )
      ..drawOval(
        faceRect,
        Paint()
          ..color = const Color(0xFF8C5A0B)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.9,
      );

    // Garis emboss tipis di permukaan koin
    final inner = Rect.fromCenter(
      center: Offset.zero,
      width: rx * 1.48,
      height: ry * 1.38,
    );
    c.drawOval(
      inner,
      Paint()
        ..color = const Color(0x70FFF8CE)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );
    c.restore();
  }

  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final belly = _bellyPath(s);
    final bRect = belly.getBounds();

    // Gelombang benturan saat koin mendarat (untuk menggetarkan koin atas).
    final impactWave = drop > 0.43 && drop < 0.88
        ? math.sin((drop - 0.43) / 0.45 * math.pi * 2.5) *
              (1 - (drop - 0.43) / 0.45)
        : 0.0;

    // 1. Tumpukan koin dinamis di dalam jendela perut kaca.
    c
      ..save()
      ..clipPath(belly);
    if (level > 0) {
      final fillTop = bRect.bottom - bRect.height * (0.14 + 0.82 * level);
      final baseFill = Path()..moveTo(bRect.left - 4, bRect.bottom + 4);
      for (var x = bRect.left; x <= bRect.right + 4; x += 6) {
        final mound = (1 - level) * 5.0 * math.pow((x - bRect.center.dx) / (bRect.width * 0.55), 2);
        baseFill.lineTo(x, fillTop + mound + 3);
      }
      c.drawPath(
        baseFill
          ..lineTo(bRect.right + 4, bRect.bottom + 4)
          ..close(),
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFC98B1E), Color(0xFF8C580B)],
          ).createShader(bRect),
      );

      final rx = math.max(8.5, bRect.width * 0.145);
      final ry = math.max(3.6, rx * 0.36);
      final stepY = ry * 1.55;
      final stepX = rx * 1.62;
      var row = 0;
      for (var y = bRect.bottom - 3; y > fillTop - 2; y -= stepY, row++) {
        final offX = (row % 2 == 0) ? 0.0 : stepX * 0.48;
        for (var x = bRect.left + offX; x < bRect.right + rx; x += stepX) {
          final seed = math.sin(x * 0.41 + row * 17.3);
          final free =
              (1 - (y - fillTop) / (bRect.height * 0.42)).clamp(0.0, 1.0);
          final bounceY = -impactWave.abs() * free * (3.0 + 2.5 * seed.abs());
          final slideX = shake * free * 4.5 + seed * 3.0;
          _drawCoin3D(
            c,
            Offset(x + slideX, y + bounceY),
            rx * (0.94 + 0.10 * seed),
            ry,
            seed * 0.24 + shake * 0.12,
            0.55 + 0.45 * seed,
          );
        }
      }
    }

    // 2. Koin 3D jatuh di DALAM perut kaca + memantul 2× saat menimpa tumpukan.
    final pileTop = bRect.bottom - bRect.height * (0.14 + 0.82 * level);
    if (drop >= 0.28 && drop < 0.90) {
      final slotX = w * 0.395;
      final landY = pileTop.clamp(bRect.top + 8, bRect.bottom - 6);
      double cy, cx, spin, scaleX;
      if (drop < 0.45) {
        // Jatuh bebas dari celah punggung menuju tumpukan koin
        final f = (drop - 0.28) / 0.17;
        cy = (h * 0.36) + (landY - h * 0.36) * (f * f);
        cx = slotX + math.sin(f * math.pi) * 3.0;
        spin = f * math.pi * 2.2;
        scaleX = 0.45 + 0.55 * math.cos(spin).abs();
      } else {
        // Memantul 2× (bouncing physics) sambil bergeser tipis ke samping
        final b = (drop - 0.45) / 0.45;
        final bounce = (math.sin(b * math.pi * 2.0)).abs() * math.pow(1 - b, 1.8);
        cy = landY - bounce * 22.0;
        cx = slotX + b * 10.0 * (shake == 0 ? 1.0 : shake.sign);
        spin = b * math.pi * 3.0;
        scaleX = 0.5 + 0.5 * math.cos(spin).abs();
      }
      _drawCoin3D(
        c,
        Offset(cx, cy),
        math.max(6.0, w * 0.048 * scaleX),
        math.max(5.5, w * 0.042),
        math.sin(spin) * 0.35,
        0.95,
      );
    }

    // 3. Kilau pantulan kaca transparan di atas koin (biar koin terasa di dalam kaca).
    c.drawPath(
      Path()
        ..moveTo(bRect.left + bRect.width * 0.10, bRect.top + bRect.height * 0.42)
        ..quadraticBezierTo(
          bRect.left + bRect.width * 0.22,
          bRect.top + bRect.height * 0.14,
          bRect.left + bRect.width * 0.54,
          bRect.top + bRect.height * 0.13,
        ),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.48)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 4.2,
    );
    c.restore();

    // 4. Koin 3D di LUAR sebelum masuk celah punggung (0.00 -> 0.30).
    if (drop < 0.30) {
      final f = drop / 0.30;
      final cy = (h * 0.02) + (h * 0.35 - h * 0.02) * (f * f);
      final spin = f * math.pi * 2.4;
      final scaleX = 0.4 + 0.6 * math.cos(spin).abs();
      c
        ..save()
        ..clipRect(Rect.fromLTWH(w * 0.2, -20, w * 0.45, h * 0.375));
      _drawCoin3D(
        c,
        Offset(w * 0.395, cy),
        math.max(6.5, w * 0.056 * scaleX),
        math.max(6.0, w * 0.050),
        math.sin(spin) * 0.25,
        1.0,
      );
      c.restore();
    }
  }

  @override
  bool shouldRepaint(_AyamCoinsPainter o) =>
      o.level != level || o.drop != drop || o.shake != shake;
}
