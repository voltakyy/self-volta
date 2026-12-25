// Peraga gerakan: siluet yang digambar langsung di kanvas (tanpa gambar/aset).
//
// Tiap gerakan hanya menyimpan dua pose kunci berisi posisi bahu, pinggul,
// tangan, dan kaki. Siku & lutut dihitung (inverse kinematics) dengan panjang
// anggota badan tetap, jadi tubuh tidak pernah memanjang saat bergerak.
// Kanvas kerja 100 x 68 satuan, lantai di y = 62.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';

enum WorkPart { arm, leg, torso, none }

enum Prop { none, bar, box, table, wall }

class Pose {
  final Offset shoulder, hip, handN, footN;
  final Offset? handF, footF;

  /// Posisi kepala relatif terhadap bahu.
  final Offset head;

  /// Lengkung punggung (satuan), + = ke atas/keluar.
  final double spine;
  const Pose({
    required this.shoulder,
    required this.hip,
    required this.handN,
    required this.footN,
    this.handF,
    this.footF,
    this.head = const Offset(1, -9),
    this.spine = 0,
  });
}

class MoveArt {
  final Pose a, b;

  /// Arah tekuk siku & lutut (+1 / -1) untuk sisi dekat dan jauh.
  final double elbowN, elbowF, kneeN, kneeF;
  final double scale;
  final bool front;
  final Prop prop;
  final Offset propAt;
  final WorkPart part;

  /// Durasi satu siklus a -> b -> a dalam milidetik.
  final int ms;
  final double toe;
  final bool toeDown;
  const MoveArt({
    required this.a,
    required this.b,
    this.elbowN = 1,
    double? elbowF,
    this.kneeN = 1,
    double? kneeF,
    this.scale = 1,
    this.front = false,
    this.prop = Prop.none,
    this.propAt = Offset.zero,
    this.part = WorkPart.arm,
    this.ms = 2600,
    this.toe = 5,
    this.toeDown = false,
  }) : elbowF = elbowF ?? elbowN,
       kneeF = kneeF ?? kneeN;
}

const _o = Offset.new;

/// Kunci peraga dipakai oleh `WorkoutMove.art`.
final Map<String, MoveArt> kMoveArt = {
  'pushup': MoveArt(
    a: Pose(shoulder: _o(62, 38), hip: _o(41.8, 46.8), handN: _o(65, 60), footN: _o(16, 57), head: _o(8, -3)),
    b: Pose(shoulder: _o(65, 52), hip: _o(43.5, 54), handN: _o(65, 60), footN: _o(16, 57), head: _o(9, -1)),
    elbowN: 1, kneeN: -1, toe: 0,
  ),
  'decline': MoveArt(
    a: Pose(shoulder: _o(65, 39), hip: _o(43, 42), handN: _o(66, 60), footN: _o(16, 43), head: _o(9, 0)),
    b: Pose(shoulder: _o(66, 52), hip: _o(43.6, 48), handN: _o(66, 60), footN: _o(16, 43), head: _o(9, 3)),
    elbowN: 1, kneeN: -1, prop: Prop.box, propAt: _o(12, 46), toe: 0,
  ),
  'pike': MoveArt(
    a: Pose(shoulder: _o(60, 46), hip: _o(43, 33), handN: _o(76, 60), footN: _o(29, 58), head: _o(7, 6)),
    b: Pose(shoulder: _o(64, 50), hip: _o(46, 36), handN: _o(76, 60), footN: _o(29, 58), head: _o(6, 7)),
    elbowN: -1, kneeN: -1,
  ),
  'dip': MoveArt(
    a: Pose(shoulder: _o(39, 23), hip: _o(44, 44), handN: _o(35, 44), footN: _o(69, 60), head: _o(2, -9)),
    b: Pose(shoulder: _o(40, 32), hip: _o(45, 53), handN: _o(35, 44), footN: _o(69, 60), head: _o(2, -9)),
    elbowN: 1, kneeN: -1, prop: Prop.box, propAt: _o(24, 46),
  ),
  'pullup': MoveArt(
    a: Pose(shoulder: _o(50, 23), hip: _o(50, 39), handN: _o(43, 7), handF: _o(57, 7), footN: _o(48, 59.6), footF: _o(52, 59.6), head: _o(0, -6.5)),
    b: Pose(shoulder: _o(50, 13), hip: _o(50, 29), handN: _o(43, 7), handF: _o(57, 7), footN: _o(48, 49.5), footF: _o(52, 49.5), head: _o(0, -7)),
    elbowN: -1, elbowF: 1, kneeN: 1, kneeF: -1, scale: .74, front: true, prop: Prop.bar, propAt: _o(50, 7), toe: 0,
  ),
  'pullwide': MoveArt(
    a: Pose(shoulder: _o(50, 22), hip: _o(50, 38), handN: _o(35, 7), handF: _o(65, 7), footN: _o(48, 58.6), footF: _o(52, 58.6), head: _o(0, -6.5)),
    b: Pose(shoulder: _o(50, 13.5), hip: _o(50, 29.5), handN: _o(35, 7), handF: _o(65, 7), footN: _o(48, 50), footF: _o(52, 50), head: _o(0, -7)),
    elbowN: -1, elbowF: 1, kneeN: 1, kneeF: -1, scale: .74, front: true, prop: Prop.bar, propAt: _o(50, 7), toe: 0,
  ),
  'shrug': MoveArt(
    a: Pose(shoulder: _o(50, 23.5), hip: _o(50, 39.5), handN: _o(41, 7), handF: _o(59, 7), footN: _o(48, 60.1), footF: _o(52, 60.1), head: _o(0, -5)),
    b: Pose(shoulder: _o(50, 21), hip: _o(50, 37), handN: _o(41, 7), handF: _o(59, 7), footN: _o(48, 57.6), footF: _o(52, 57.6), head: _o(0, -7.5)),
    elbowN: -1, elbowF: 1, kneeN: 1, kneeF: -1, scale: .74, front: true, prop: Prop.bar, propAt: _o(50, 7), part: WorkPart.torso, toe: 0,
  ),
  'row': MoveArt(
    a: Pose(shoulder: _o(62, 46), hip: _o(41, 52), handN: _o(63, 26), footN: _o(14, 59), head: _o(8, -2)),
    b: Pose(shoulder: _o(58, 34), hip: _o(39, 45), handN: _o(63, 26), footN: _o(14, 59), head: _o(8, -4)),
    elbowN: 1, kneeN: -1, prop: Prop.table, propAt: _o(63, 26), toe: 0,
  ),
  'squat': MoveArt(
    a: Pose(shoulder: _o(47, 14.3), hip: _o(46, 34.4), handN: _o(58, 28), footN: _o(46, 60)),
    b: Pose(shoulder: _o(45, 32.2), hip: _o(35, 50), handN: _o(66, 33), footN: _o(46, 60), head: _o(4, -8)),
    elbowN: -1, kneeN: -1, scale: .92, part: WorkPart.leg,
  ),
  'lunge': MoveArt(
    a: Pose(shoulder: _o(47, 17), hip: _o(46, 39), handN: _o(51, 37), footN: _o(62, 60), footF: _o(29, 58)),
    b: Pose(shoulder: _o(47, 26), hip: _o(46, 47.5), handN: _o(51, 46), footN: _o(62, 60), footF: _o(23, 58)),
    elbowN: 1, kneeN: -1, kneeF: -1, part: WorkPart.leg,
  ),
  'bridge': MoveArt(
    a: Pose(shoulder: _o(26, 56), hip: _o(48, 57), handN: _o(47, 60.5), footN: _o(65, 60), head: _o(-9, -1)),
    b: Pose(shoulder: _o(26, 56), hip: _o(45, 45), handN: _o(47, 60.5), footN: _o(65, 60), head: _o(-9, 0)),
    elbowN: 1, kneeN: -1, part: WorkPart.leg,
  ),
  'calf': MoveArt(
    a: Pose(shoulder: _o(49, 15.2), hip: _o(48, 35), handN: _o(52, 33), footN: _o(48, 60)),
    b: Pose(shoulder: _o(50, 10.8), hip: _o(49, 30.6), handN: _o(53, 28), footN: _o(49, 55.5)),
    elbowN: 1, kneeN: -1, part: WorkPart.leg, ms: 2200, toeDown: true, scale: .9,
  ),
  'plank': MoveArt(
    a: Pose(shoulder: _o(64, 47), hip: _o(41, 51), handN: _o(75, 60), footN: _o(13.6, 57), head: _o(9, -2)),
    b: Pose(shoulder: _o(64, 46.2), hip: _o(41, 50), handN: _o(75, 60), footN: _o(13.6, 57), head: _o(9, -2)),
    elbowN: 1, kneeN: -1, part: WorkPart.torso, ms: 3600, toe: 0,
  ),
  'deadbug': MoveArt(
    a: Pose(shoulder: _o(30, 56), hip: _o(52, 57), handN: _o(31, 34), handF: _o(31, 34), footN: _o(67, 43), footF: _o(67, 43), head: _o(-9, 0)),
    b: Pose(shoulder: _o(30, 56), hip: _o(52, 57), handN: _o(10, 50), handF: _o(31, 34), footN: _o(67, 43), footF: _o(79, 53), head: _o(-9, 0)),
    elbowN: 1, kneeN: -1, part: WorkPart.torso, ms: 3200,
  ),
  'birddog': MoveArt(
    a: Pose(shoulder: _o(62, 41), hip: _o(40, 46), handN: _o(63, 61), handF: _o(63, 61), footN: _o(26, 59), footF: _o(26, 59), head: _o(9, -1)),
    b: Pose(shoulder: _o(62, 41), hip: _o(40, 45), handN: _o(63, 61), handF: _o(83, 37), footN: _o(13, 41), footF: _o(26, 59), head: _o(9, -2)),
    elbowN: 1, kneeN: 1, part: WorkPart.torso, ms: 3200, toe: 0,
  ),
  'legraise': MoveArt(
    a: Pose(shoulder: _o(24, 56), hip: _o(46, 57), handN: _o(45.6, 60), footN: _o(74, 55), head: _o(-9, 0)),
    b: Pose(shoulder: _o(24, 56), hip: _o(46, 57), handN: _o(45.6, 60), footN: _o(49, 29.5), head: _o(-9, 0)),
    elbowN: 1, kneeN: -1, part: WorkPart.torso, toe: 0,
  ),
  'hollow': MoveArt(
    a: Pose(shoulder: _o(29, 52), hip: _o(50, 57), handN: _o(9, 45), footN: _o(77, 50), head: _o(-8, -4), spine: -2),
    b: Pose(shoulder: _o(29, 50), hip: _o(50, 57), handN: _o(9, 42), footN: _o(76, 51), head: _o(-8, -5), spine: -3),
    elbowN: 1, kneeN: -1, part: WorkPart.torso, ms: 3000, toe: 0,
  ),
  'prone': MoveArt(
    a: Pose(shoulder: _o(38, 56), hip: _o(60, 57), handN: _o(19, 59), footN: _o(88, 58), head: _o(-9, -2)),
    b: Pose(shoulder: _o(39, 51), hip: _o(60, 57), handN: _o(57, 45), footN: _o(88, 58), head: _o(-8, -5), spine: -2),
    elbowN: -1, kneeN: -1, ms: 3000, toe: 0,
  ),
  'jack': MoveArt(
    a: Pose(shoulder: _o(50, 20), hip: _o(50, 38), handN: _o(39, 35), handF: _o(61, 35), footN: _o(47, 60), footF: _o(53, 60), head: _o(0, -8.5)),
    b: Pose(shoulder: _o(50, 18), hip: _o(50, 36), handN: _o(38, 4), handF: _o(62, 4), footN: _o(36, 59), footF: _o(64, 59), head: _o(0, -8.5)),
    elbowN: 1, elbowF: -1, kneeN: -1, kneeF: 1, scale: .82, front: true, part: WorkPart.none, ms: 1300, toe: 0,
  ),
  'armcircle': MoveArt(
    a: Pose(shoulder: _o(50, 20), hip: _o(50, 38), handN: _o(30, 26), handF: _o(70, 26), footN: _o(45, 60), footF: _o(55, 60), head: _o(0, -8.5)),
    b: Pose(shoulder: _o(50, 20), hip: _o(50, 38), handN: _o(30, 13), handF: _o(70, 13), footN: _o(45, 60), footF: _o(55, 60), head: _o(0, -8.5)),
    elbowN: 1, elbowF: -1, kneeN: -1, kneeF: 1, scale: .82, front: true, ms: 1700, toe: 0,
  ),
  'neck': MoveArt(
    a: Pose(shoulder: _o(50, 20), hip: _o(50, 38), handN: _o(40, 37), handF: _o(60, 37), footN: _o(45, 60), footF: _o(55, 60), head: _o(-4, -7.8)),
    b: Pose(shoulder: _o(50, 20), hip: _o(50, 38), handN: _o(40, 37), handF: _o(60, 37), footN: _o(45, 60), footF: _o(55, 60), head: _o(4, -7.8)),
    elbowN: 1, elbowF: -1, kneeN: -1, kneeF: 1, scale: .82, front: true, part: WorkPart.none, ms: 3600, toe: 0,
  ),
  'crossarm': MoveArt(
    a: Pose(shoulder: _o(50, 20), hip: _o(50, 38), handN: _o(62, 22), handF: _o(55, 24), footN: _o(45, 60), footF: _o(55, 60), head: _o(0, -8.5)),
    b: Pose(shoulder: _o(50, 20), hip: _o(50, 38), handN: _o(65, 21), handF: _o(57, 23), footN: _o(45, 60), footF: _o(55, 60), head: _o(-1, -8.5)),
    elbowN: 1, elbowF: -1, kneeN: -1, kneeF: 1, scale: .82, front: true, ms: 3200, toe: 0,
  ),
  'overhead': MoveArt(
    a: Pose(shoulder: _o(50, 20), hip: _o(50, 38), handN: _o(52, 16), handF: _o(46, 5), footN: _o(45, 60), footF: _o(55, 60), head: _o(0, -8.5)),
    b: Pose(shoulder: _o(50, 20), hip: _o(50, 38), handN: _o(55, 18), handF: _o(44, 5), footN: _o(45, 60), footF: _o(55, 60), head: _o(1, -8.5)),
    elbowN: 1, elbowF: 1, kneeN: -1, kneeF: 1, scale: .82, front: true, ms: 3200, toe: 0,
  ),
  'sidebend': MoveArt(
    a: Pose(shoulder: _o(43, 21), hip: _o(50, 38), handN: _o(37, 38), handF: _o(39, 3), footN: _o(44, 60), footF: _o(56, 60), head: _o(-3, -8)),
    b: Pose(shoulder: _o(57, 21), hip: _o(50, 38), handN: _o(61, 3), handF: _o(63, 38), footN: _o(44, 60), footF: _o(56, 60), head: _o(3, -8)),
    elbowN: 1, elbowF: -1, kneeN: -1, kneeF: 1, scale: .82, front: true, part: WorkPart.torso, ms: 4200, toe: 0,
  ),
  'catcow': MoveArt(
    a: Pose(shoulder: _o(62, 42), hip: _o(40, 46), handN: _o(63, 61), footN: _o(26, 59), head: _o(8, -5), spine: -4),
    b: Pose(shoulder: _o(61, 43), hip: _o(40, 46), handN: _o(63, 61), footN: _o(26, 59), head: _o(8, 5), spine: 6),
    elbowN: 1, kneeN: 1, part: WorkPart.torso, ms: 4000, toe: 0,
  ),
  'fold': MoveArt(
    a: Pose(shoulder: _o(62, 25), hip: _o(44, 32.4), handN: _o(62, 46), footN: _o(46, 60), head: _o(8, 1)),
    b: Pose(shoulder: _o(57, 48), hip: _o(42, 32.4), handN: _o(56, 59), footN: _o(46, 60), head: _o(4, 8), spine: 2),
    elbowN: 1, kneeN: -1, part: WorkPart.leg, ms: 4200,
  ),
  'child': MoveArt(
    a: Pose(shoulder: _o(49, 51), hip: _o(29, 48), handN: _o(69, 59), footN: _o(22, 59), head: _o(8, 3), spine: 2),
    b: Pose(shoulder: _o(50, 53), hip: _o(29, 49), handN: _o(71, 60), footN: _o(22, 59), head: _o(8, 3), spine: 3),
    elbowN: 1, kneeN: -1, part: WorkPart.torso, ms: 4600, toe: 0,
  ),
  'twist': MoveArt(
    a: Pose(shoulder: _o(24, 56), hip: _o(46, 57), handN: _o(27, 40), footN: _o(62, 47), head: _o(-9, 0)),
    b: Pose(shoulder: _o(24, 56), hip: _o(46, 56), handN: _o(27, 40), footN: _o(62, 60), head: _o(-9, 0)),
    elbowN: 1, kneeN: -1, part: WorkPart.torso, ms: 4600, toe: 4,
  ),
  'walllegs': MoveArt(
    a: Pose(shoulder: _o(35, 56), hip: _o(57, 57), handN: _o(56.6, 60), footN: _o(62.6, 29.3), head: _o(-9, 0)),
    b: Pose(shoulder: _o(35, 55.4), hip: _o(57, 57), handN: _o(56.6, 60), footN: _o(62.6, 29.3), head: _o(-9, 0)),
    elbowN: 1, kneeN: -1, prop: Prop.wall, propAt: _o(66, 14), part: WorkPart.none, ms: 4200, toe: 0,
  ),
  'breathe': MoveArt(
    a: Pose(shoulder: _o(50, 36), hip: _o(50, 55), handN: _o(33, 52), handF: _o(67, 52), footN: _o(59, 60), footF: _o(41, 60), head: _o(0, -9)),
    b: Pose(shoulder: _o(50, 34.6), hip: _o(50, 55), handN: _o(33, 51.4), handF: _o(67, 51.4), footN: _o(59, 60), footF: _o(41, 60), head: _o(0, -9)),
    elbowN: 1, elbowF: -1, kneeN: 1, kneeF: -1, scale: .9, front: true, part: WorkPart.torso, ms: 5000, toe: 0,
  ),
  'run': MoveArt(
    a: Pose(shoulder: _o(52, 18), hip: _o(47, 38), handN: _o(65, 27), handF: _o(38, 32), footN: _o(29, 52), footF: _o(61, 57), head: _o(3, -8.5)),
    b: Pose(shoulder: _o(52, 17), hip: _o(47, 37), handN: _o(40, 32), handF: _o(66, 26), footN: _o(62, 55), footF: _o(28, 51), head: _o(3, -8.5)),
    elbowN: 1, kneeN: -1, scale: .92, part: WorkPart.none, ms: 900,
  ),
};

class MoveFigure extends StatefulWidget {
  final String art;
  final bool animate;
  final Color body;
  final Color accent;
  final Color prop;

  /// Titik berhenti (0..1) saat tidak dianimasikan.
  final double at;

  /// Jumlah ulangan sebelum berhenti. Null berarti terus bergerak, hanya untuk
  /// layar yang memang sedang dipakai mencontoh gerakannya.
  final int? reps;
  const MoveFigure(
    this.art, {
    super.key,
    this.animate = false,
    this.body = Star.ink,
    this.accent = Star.workoutBright,
    this.prop = Star.overlay,
    this.at = 0,
    this.reps,
  });

  /// Warna untuk bidang gelap (`HillPanel`, layar sesi).
  const MoveFigure.onDark(
    this.art, {
    super.key,
    this.animate = false,
    this.at = 0,
    this.reps,
  }) : body = const Color(0xFFF1F7F7),
       accent = Star.workoutBright,
       prop = const Color(0x66FFFFFF);

  @override
  State<MoveFigure> createState() => _MoveFigureState();
}

class _MoveFigureState extends State<MoveFigure>
    with SingleTickerProviderStateMixin {
  AnimationController? _c;

  MoveArt get _art => kMoveArt[widget.art] ?? kMoveArt['squat']!;

  String? _played;

  void _sync() {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (!widget.animate || still) {
      _c?.dispose();
      _c = null;
      _played = null;
      return;
    }
    if (_played == widget.art) return;
    _played = widget.art;
    (_c ??= AnimationController(vsync: this))
      ..duration = Duration(milliseconds: _art.ms)
      ..reset()
      ..repeat(count: widget.reps);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(covariant MoveFigure old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: AspectRatio(
        aspectRatio: 100 / 68,
        child: CustomPaint(
          painter: _FigurePainter(
            _art,
            _c,
            widget.at,
            widget.body,
            widget.accent,
            widget.prop,
          ),
        ),
      ),
    ),
  );
}

class _FigurePainter extends CustomPainter {
  final MoveArt art;
  final Animation<double>? anim;
  final double at;
  final Color body, accent, prop;
  _FigurePainter(
    this.art,
    this.anim,
    this.at,
    this.body,
    this.accent,
    this.prop,
  ) : super(repaint: anim);

  static Offset _joint(Offset a, Offset b, double l1, double l2, double bend) {
    final d = b - a;
    final dist = d.distance.clamp(.001, l1 + l2 - .01);
    final x = (l1 * l1 - l2 * l2 + dist * dist) / (2 * dist);
    final h = math.sqrt(math.max(0, l1 * l1 - x * x));
    final u = d / math.max(d.distance, .001);
    return a + u * x + Offset(-u.dy, u.dx) * h * bend;
  }

  static Offset _reach(Offset a, Offset b, double l) {
    final d = b - a;
    return d.distance <= l ? b : a + d / d.distance * l;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 100;
    canvas.save();
    canvas.scale(s);
    final raw = anim == null ? at : (1 - math.cos(anim!.value * 2 * math.pi)) / 2;
    // Tahan sebentar di ujung gerak supaya pose terbaca.
    final t = Curves.easeInOut.transform(raw.clamp(0.0, 1.0));
    Offset l(Offset a, Offset b) => Offset.lerp(a, b, t)!;
    final a = art.a, b = art.b, k = art.scale;
    final sh = l(a.shoulder, b.shoulder), hip = l(a.hip, b.hip);
    final head = sh + l(a.head, b.head);
    final spine = a.spine + (b.spine - a.spine) * t;
    final handN = l(a.handN, b.handN), footN = l(a.footN, b.footN);
    final handF = l(a.handF ?? a.handN, b.handF ?? b.handN);
    final footF = l(a.footF ?? a.footN, b.footF ?? b.footN);
    final far = Color.lerp(body, prop.withValues(alpha: 1), .55)!;

    _drawProp(canvas);

    final shOff = art.front ? 5.2 * k : 0.0;
    final hipOff = art.front ? 2.8 * k : 0.0;
    void limb(
      Offset from,
      Offset to,
      double l1,
      double l2,
      double w1,
      double w2,
      double bend,
      Color upper,
      Color lower,
    ) {
      final end = _reach(from, to, l1 + l2);
      final j = _joint(from, end, l1, l2, bend);
      final p = Paint()..strokeCap = StrokeCap.round;
      canvas.drawLine(j, end, p..color = lower..strokeWidth = w2 * k);
      canvas.drawLine(from, j, p..color = upper..strokeWidth = w1 * k);
    }

    final armHot = art.part == WorkPart.arm ? accent : null;
    final legHot = art.part == WorkPart.leg ? accent : null;
    final farC = art.front ? body : far;
    void leg(Offset foot, double bend, double side, Color c, bool near) {
      final from = hip + Offset(side * hipOff, 0);
      final end = _reach(from, foot, 28 * k);
      if (art.toe != 0) {
        final toe = art.toeDown
            ? Offset(end.dx + art.toe, 61.4)
            : end + Offset(art.toe, .6);
        canvas.drawLine(
          end,
          toe,
          Paint()
            ..color = c
            ..strokeWidth = 4 * k
            ..strokeCap = StrokeCap.round,
        );
      }
      limb(from, foot, 14 * k, 14 * k, 7.4, 5.8, bend, near || art.front ? (legHot ?? c) : c, c);
    }

    void arm(Offset hand, double bend, double side, Color c, bool near) => limb(
      sh + Offset(side * shOff, 0),
      hand,
      11 * k,
      11 * k,
      5.8,
      4.8,
      bend,
      near || art.front ? (armHot ?? c) : c,
      c,
    );

    leg(footF, art.kneeF, 1, farC, false);
    arm(handF, art.elbowF, 1, farC, false);
    if (art.front) leg(footN, art.kneeN, -1, body, true);

    // Badan.
    final mid = Offset.lerp(sh, hip, .5)!;
    final ax = hip - sh;
    final n = ax.distance == 0
        ? Offset.zero
        : Offset(-ax.dy, ax.dx) / ax.distance;
    final up = n.dy > 0 ? -n : n;
    final torso = Paint()
      ..color = art.part == WorkPart.torso ? accent : body
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = (art.front ? 11 : 9.4) * k;
    canvas.drawPath(
      Path()
        ..moveTo(sh.dx, sh.dy)
        ..quadraticBezierTo(
          mid.dx + up.dx * spine * 2,
          mid.dy + up.dy * spine * 2,
          hip.dx,
          hip.dy,
        ),
      torso,
    );
    if (art.front) {
      canvas.drawLine(
        sh - Offset(shOff, 0),
        sh + Offset(shOff, 0),
        Paint()
          ..color = torso.color
          ..strokeWidth = 6 * k
          ..strokeCap = StrokeCap.round,
      );
    }
    if (!art.front) leg(footN, art.kneeN, -1, body, true);
    canvas.drawCircle(head, 5.1 * k, Paint()..color = body);
    arm(handN, art.elbowN, -1, body, true);
    canvas.restore();
  }

  void _drawProp(Canvas canvas) {
    final p = Paint()
      ..color = prop
      ..strokeCap = StrokeCap.round;
    final at = art.propAt;
    if (art.prop != Prop.bar) {
      canvas.drawLine(
        const Offset(4, 64),
        const Offset(96, 64),
        p..strokeWidth = 1.2,
      );
    }
    switch (art.prop) {
      case Prop.none:
        break;
      case Prop.bar:
        canvas.drawLine(
          Offset(at.dx - 32, at.dy - 1),
          Offset(at.dx + 32, at.dy - 1),
          p..strokeWidth = 3,
        );
      case Prop.box:
        canvas.drawRRect(
          RRect.fromLTRBR(at.dx - 10, at.dy, at.dx + 13, 63.6, const Radius.circular(2.5)),
          Paint()..color = prop,
        );
      case Prop.table:
        canvas.drawLine(Offset(at.dx - 5, at.dy - 1), Offset(at.dx + 28, at.dy - 1), p..strokeWidth = 3.4);
        canvas.drawLine(Offset(at.dx + 24, at.dy), Offset(at.dx + 24, 63.4), p..strokeWidth = 2.6);
      case Prop.wall:
        canvas.drawLine(at, Offset(at.dx, 63.4), p..strokeWidth = 3);
    }
  }

  @override
  bool shouldRepaint(covariant _FigurePainter o) =>
      o.art != art || o.at != at || o.body != body || o.anim != anim;
}
