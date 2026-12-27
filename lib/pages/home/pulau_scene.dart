// Pemandangan Pulau Menyala: lima benda 3D di atas bukit. Tiap benda punya
// dua pencahayaan: cahaya bulan yang sejuk, dan cahaya lampu hangat saat
// target pilarnya tercapai. Rancangannya selebar 390, mengikuti lebar layar.

import 'dart:async';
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
    'jadwal': Color(0xFFEDF4FD),
    'air': Color(0xFFE0F2FE),
    'latihan': Color(0xFFECFDF5),
    'fokus': Color(0xFFFFF1EB),
    'uang': Color(0xFFFEF6DC),
  };

  static const roomBottom = {
    'jadwal': Color(0xFFDCEAFF),
    'air': Color(0xFFCAE8FB),
    'latihan': Color(0xFFD1FAE5),
    'fokus': Color(0xFFFEE2D5),
    'uang': Color(0xFFFCE9B8),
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

/// Tema langit dinamis mengikuti jam perangkat (Pagi / Siang / Sore / Malam).
class PulauSkyTheme {
  final String period; // 'pagi' | 'siang' | 'sore' | 'malam'
  final Color top;
  final Color bottom;
  final Color farHill;
  final Color nearHill;
  final Color baseBackdrop;
  final Color onSky;
  final Color onSkyMuted;
  final Color sunColor;
  final bool showStars;
  final bool isLight;

  const PulauSkyTheme({
    required this.period,
    required this.top,
    required this.bottom,
    required this.farHill,
    required this.nearHill,
    required this.baseBackdrop,
    required this.onSky,
    required this.onSkyMuted,
    required this.sunColor,
    required this.showStars,
    required this.isLight,
  });

  /// Siklus waktu mengikuti SkyAtmosphere waktu sholat:
  /// Fajar/Subuh (04.00–06.00), Pagi & Siang (06.00–15.00),
  /// Sore (15.00–18.00), Malam (18.00–04.00). Tanpa warna ungu.
  static PulauSkyTheme of(DateTime now) {
    final minutes = now.hour * 60 + now.minute;
    // Fajar / Subuh (04.00–06.00) — deep navy + dawn slate blue (tanpa ungu)
    if (minutes >= 240 && minutes < 360) {
      return const PulauSkyTheme(
        period: 'fajar',
        top: Color(0xFF0F2540),
        bottom: Color(0xFF335C81),
        farHill: Color(0xFF284F75),
        nearHill: Color(0xFF17314F),
        baseBackdrop: Color(0xFF0F2540),
        onSky: Colors.white,
        onSkyMuted: Color(0xFFE2E8F0),
        sunColor: Color(0xFFFDE047),
        showStars: true,
        isLight: false,
      );
    }
    // Pagi & Siang (06.00–15.00) — serasi SkyAtmosphere biru langit cerah
    if (minutes >= 360 && minutes < 900) {
      return const PulauSkyTheme(
        period: 'siang',
        top: Color(0xFF0284C7),
        bottom: Color(0xFF7DD3FC),
        farHill: Color(0xFF38BDF8),
        nearHill: Color(0xFF0369A1),
        baseBackdrop: Color(0xFF075985),
        onSky: Colors.white,
        onSkyMuted: Color(0xFFE0F2FE),
        sunColor: Color(0xFFFEF08A),
        showStars: false,
        isLight: false,
      );
    }
    // Sore (15.00–18.00) — serasi SkyAtmosphere jingga hangat (tanpa ungu)
    if (minutes >= 900 && minutes < 1080) {
      return const PulauSkyTheme(
        period: 'sore',
        top: Color(0xFF9A3412),
        bottom: Color(0xFFFB923C),
        farHill: Color(0xFFC2410C),
        nearHill: Color(0xFF7C2D12),
        baseBackdrop: Color(0xFF431407),
        onSky: Colors.white,
        onSkyMuted: Color(0xFFFFEDD5),
        sunColor: Color(0xFFFEF08A),
        showStars: false,
        isLight: false,
      );
    }
    // Malam (18.00–04.00) — serasi SkyAtmosphere malam biru tua tenang
    return const PulauSkyTheme(
      period: 'malam',
      top: Color(0xFF090D16),
      bottom: Color(0xFF1E293B),
      farHill: Color(0xFF162032),
      nearHill: Color(0xFF0B1120),
      baseBackdrop: Color(0xFF090D16),
      onSky: Colors.white,
      onSkyMuted: Color(0xFFE2E8F0),
      sunColor: Color(0xFFF1F5F9),
      showStars: true,
      isLight: false,
    );
  }
}

class PulauScene extends StatefulWidget {
  final DateTime? now;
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
    this.now,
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
  late final _enter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1850),
  );
  Timer? _enterDelay;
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

  bool _entered = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_entered) {
      _entered = true;
      if (_still) {
        _enter.value = 1;
      } else {
        // Mulai persis setelah delay 0,5 dtk saat kartu Pilar Harian naik.
        _enterDelay = Timer(const Duration(milliseconds: 500), () {
          if (mounted) _enter.forward(from: 0);
        });
      }
    }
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
    _enterDelay?.cancel();
    _enter.dispose();
    _live.dispose();
    _glow.dispose();
    _shake.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final k = box.maxWidth / 390;
      final sky = PulauSkyTheme.of(widget.now ?? DateTime.now());
      return SizedBox(
        height: 248 * k,
        child: Stack(
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _SkyPainter(_live, _enter, sky, widget.now ?? DateTime.now()),
                ),
              ),
            ),
            for (final (idx, x, y, w, drift, alpha) in const [
              (0, 22.0, 10.0, 96.0, 9.0, .86),
              (1, 272.0, 26.0, 74.0, -7.0, .74),
            ])
              AnimatedBuilder(
                animation: Listenable.merge([_enter, _live]),
                builder: (_, child) {
                  // Awan masuk dari pojok kiri layar meluncur ke kanan menuju posisinya.
                  final startAt = idx * 0.08;
                  final slideRaw =
                      ((_enter.value - startAt) / 0.58).clamp(0.0, 1.0);
                  final slideEase = Curves.easeOutCubic.transform(slideRaw);
                  final startX = -w * 1.05;
                  final curX = startX + (x - startX) * slideEase;
                  final floatDx = drift * Curves.easeInOut.transform(_live.value);
                  return Positioned(
                    left: (curX + floatDx * slideEase) * k,
                    top: y * k,
                    width: w * k,
                    child: slideEase >= 0.99
                        ? child!
                        : Opacity(
                            opacity: (slideEase * 1.35).clamp(0.0, 1.0),
                            child: child!,
                          ),
                  );
                },
                child: Opacity(opacity: alpha, child: _art('awan', width: 220)),
              ),
            Positioned.fill(
              child: RepaintBoundary(
                child: ClipPath(
                  clipper: const _HillClip(),
                  child: _art('bukit', width: 640),
                ),
              ),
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
                child: _tab(Pulau.order[i], math.max(40, 44 * k)),
              ),
          ],
        ),
      );
    },
  );

  static Widget _art(String name, {int width = 260, double opacity = 1}) =>
      Image.asset(
        'assets/pulau/$name.webp',
        fit: BoxFit.fill,
        cacheWidth: width,
        gaplessPlayback: true,
        excludeFromSemantics: true,
        filterQuality: FilterQuality.medium,
        color: opacity >= .99 ? null : Colors.white.withValues(alpha: opacity),
        colorBlendMode: opacity >= .99 ? null : BlendMode.modulate,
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

  static const _size = 86.0;

  /// Titik tengah alas tiap benda: tepat di atas pusat 5 tab (lebar 71 mulai x=18).
  static const _foot = [
    Offset(56, 178),
    Offset(125.5, 160),
    Offset(195.5, 152),
    Offset(265.5, 160),
    Offset(335, 178),
  ];

  Widget _thing(int i, double k) => Positioned(
    left: (_foot[i].dx - _size / 2) * k,
    top: (_foot[i].dy - _size * .87) * k,
    width: _size * k,
    height: _size * k,
    child: IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: Listenable.merge([_enter, _live, _glow, _shake]),
          builder: (_, _) {
            // Animasi masuk awal berurutan tiap benda 3D (muncul setelah bukit pulau terlihat).
            final start = 0.26 + i * 0.095;
            final eRaw = ((_enter.value - start) / 0.24).clamp(0.0, 1.0);
            final ePos = Curves.easeOutBack.transform(eRaw);
            final eAlpha = (eRaw * 2.2).clamp(0.0, 1.0);
            final enterY = (1.0 - ePos) * 26.0 * k;
            final enterScale = 0.55 + 0.45 * ePos;

            final t = _live.value * 6;
            // Gerak bernapas & mengayun halus tiap benda (beda fase biar hidup).
            final phase = t * 1.05 + i * 1.3;
            final bob = math.sin(phase) * 2.2 * k;
            final sway = math.cos(phase * 0.85) * 0.022;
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
            final scaled = Transform(
              alignment: const Alignment(0, .74),
              transform: Matrix4.translationValues(
                0,
                -8 * up * k + bob + enterY,
                0,
              )
                ..rotateZ(turn + sway)
                ..scaleByDouble(
                  (1 - up * .03 + pop) * enterScale,
                  (1 + up * .05 + pop) * enterScale,
                  1,
                  1,
                ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  for (final (name, a) in _layers(i, _now()))
                    if (a > .01) _art(name, opacity: a),
                ],
              ),
            );
            return eAlpha >= 0.99
                ? scaled
                : Opacity(opacity: eAlpha, child: scaled);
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
          child: AnimatedBuilder(
            animation: _enter,
            builder: (_, child) {
              // Tab nama (Jadwal, Air, ...) muncul belakangan setelah 5 barang selesai.
              final t = Curves.easeOutCubic.transform(
                ((_enter.value - 0.78) / 0.22).clamp(0.0, 1.0),
              );
              return Opacity(
                opacity: t,
                child: Transform.translate(
                  offset: Offset(0, (1.0 - t) * 10),
                  child: child,
                ),
              );
            },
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
      ),
    );
  }
}

/// Di bawah tab, bukitnya dipotong lurus tepat selebar kotak (18..373) agar menyatu rapi.
class _HillClip extends CustomClipper<Path> {
  const _HillClip();
  @override
  Path getClip(Size s) {
    final k = s.width / 390;
    return Path()
      ..addRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(10 * k, 130 * k, 370 * k, 74 * k),
          topLeft: Radius.circular(36 * k),
          topRight: Radius.circular(36 * k),
        ),
      )
      ..addRect(Rect.fromLTRB(18 * k, 200 * k, 373 * k, s.height));
  }

  @override
  bool shouldReclip(_HillClip old) => false;
}

/// Langit dinamis (Fajar / Siang / Sore / Malam): lintasan orbit matahari & bulan, bukit jauh, dan bintang.
class _SkyPainter extends CustomPainter {
  final Animation<double> live;
  final Animation<double> enter;
  final PulauSkyTheme sky;
  final DateTime now;
  _SkyPainter(this.live, this.enter, this.sky, this.now)
    : super(repaint: Listenable.merge([live, enter]));

  /// Posisi 0..1 sepanjang busur langit (terbit 05.00 → terbenam 18.00; malam 18.00 → 05.00).
  ({double t, bool isMoon}) _orbit() {
    final m = now.hour * 60 + now.minute;
    const rise = 300; // 05:00
    const set = 1080; // 18:00
    if (m >= rise && m < set) {
      return (t: ((m - rise) / (set - rise)).clamp(0.0, 1.0), isMoon: false);
    }
    final nightMin = m >= set ? m - set : (1440 - set) + m;
    return (t: (nightMin / (1440 - set + rise)).clamp(0.0, 1.0), isMoon: true);
  }

  Offset _arcPoint(double t) {
    // Quadratic Bezier dari kiri bawah (42, 92) → puncak tengah (195, 22) → kanan bawah (348, 92)
    final u = 1 - t;
    const p0 = Offset(42, 92);
    const p1 = Offset(195, -24);
    const p2 = Offset(348, 92);
    return Offset(
      u * u * p0.dx + 2 * u * t * p1.dx + t * t * p2.dx,
      u * u * p0.dy + 2 * u * t * p1.dy + t * t * p2.dy,
    );
  }

  @override
  void paint(Canvas c, Size size) {
    c
      ..clipRect(Offset.zero & size)
      ..scale(size.width / 390);
    c.drawRect(
      const Rect.fromLTWH(0, 0, 390, 260),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [sky.top, sky.bottom],
        ).createShader(const Rect.fromLTWH(0, 0, 390, 210)),
    );

    // Subtle dashed celestial arc (matching prayer card)
    final arcPaint = Paint()
      ..color = Colors.white.withValues(alpha: sky.showStars ? 0.16 : 0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (var i = 0; i < 24; i += 2) {
      final a = _arcPoint(i / 24);
      final b = _arcPoint((i + 1) / 24);
      c.drawLine(a, b, arcPaint);
    }

    // Dynamic sun / moon position along the sky arc + smooth zoom-in dari bulatan kecil.
    final orbZoom = Curves.easeOutCubic.transform(
      ((enter.value - 0.10) / 0.52).clamp(0.0, 1.0),
    );
    final orbScale = 0.10 + 0.90 * orbZoom;
    final orbit = _orbit();
    final orbCenter = _arcPoint(orbit.t);
    c.drawCircle(
      orbCenter,
      46 * orbScale,
      Paint()
        ..shader = RadialGradient(
          colors: [
            sky.sunColor.withValues(
              alpha: (orbit.isMoon ? .28 : .40) * orbZoom,
            ),
            sky.sunColor.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: orbCenter, radius: 46 * orbScale)),
    );
    c.drawCircle(
      orbCenter,
      (orbit.isMoon ? 14 : 16) * orbScale,
      Paint()
        ..color = sky.sunColor.withValues(
          alpha: (orbit.isMoon ? .94 : .96) * (0.25 + 0.75 * orbZoom),
        ),
    );
    if (orbit.isMoon && orbScale > 0.2) {
      c.drawCircle(
        orbCenter.translate(5 * orbScale, -4 * orbScale),
        12 * orbScale,
        Paint()..color = sky.top.withValues(alpha: 0.72 * orbZoom),
      );
    }

    c.drawPath(
      Path()
        ..moveTo(0, 148)
        ..quadraticBezierTo(78, 92, 165, 122)
        ..quadraticBezierTo(275, 160, 390, 98)
        ..lineTo(390, 260)
        ..lineTo(0, 260)
        ..close(),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [sky.farHill, sky.nearHill],
        ).createShader(const Rect.fromLTWH(0, 92, 390, 120)),
    );

    if (sky.showStars) {
      final t = live.value * 6;
      for (final (x, y, r, p) in const [
        (46.0, 36.0, 1.4, .4),
        (140.0, 28.0, 1.8, .0),
        (178.0, 56.0, 1.4, 1.4),
        (226.0, 24.0, 2.1, 2.2),
        (254.0, 62.0, 1.3, 3.1),
        (366.0, 18.0, 1.7, 4.0),
      ]) {
        final a = live.value < 1 ? .65 + .35 * math.sin(t * 2.2 + p) : .92;
        c.drawCircle(
          Offset(x, y),
          r,
          Paint()..color = Colors.white.withValues(alpha: a),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_SkyPainter o) =>
      o.sky.period != sky.period ||
      o.now.hour != now.hour ||
      o.now.minute ~/ 5 != now.minute ~/ 5;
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
    // Rumput melebur jadi bidang rata tepat selebar kotak (18..373): sambungan tab bersih.
    c.drawRRect(
      RRect.fromRectAndCorners(
        const Rect.fromLTRB(18, 188, 373, 248),
        topLeft: const Radius.circular(18),
        topRight: const Radius.circular(18),
      ),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0, .42, 1],
          colors: [Pulau.grass.withValues(alpha: 0), Pulau.grass, Pulau.grass],
        ).createShader(const Rect.fromLTRB(18, 188, 373, 248)),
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
            r * 3.0,
            Paint()..color = const Color(0xFFF0D79A).withValues(alpha: .16),
          )
          ..drawCircle(
            o,
            r * 1.9,
            Paint()..color = const Color(0xFFF0D79A).withValues(alpha: .36),
          )
          ..drawCircle(o, r, Paint()..color = const Color(0xFFFBEFC8));
      }
    }
  }

  @override
  bool shouldRepaint(_LightPainter o) => false;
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
