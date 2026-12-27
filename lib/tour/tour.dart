// Tur interaktif: menyorot satu bagian layar, menjelaskannya singkat, lalu
// pindah ke bagian berikutnya. Selalu bisa dilewati dan diulang dari Panduan.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../pages/home/pulau_scene.dart' show DayBulb, Pulau, fr;
import '../pages/tabungan/ayam_bank.dart';
import '../ui_kit.dart';
import '../widgets.dart';
import 'chapters.dart';

/// Penanda bagian layar yang bisa disorot tur.
class TourSpot extends StatelessWidget {
  final Widget child;
  TourSpot(String id, {required this.child}) : super(key: Key(id));
  @override
  Widget build(BuildContext context) => child;
}

class Tour {
  Tour._();
  static final Tour I = Tour._();
  static const _pref = 'sv_tur';

  bool _loaded = false, _asked = false, _on = false;
  final Set<String> _done = {};
  OverlayEntry? _entry;
  final _view = GlobalKey<_TourViewState>();

  bool get active => _entry != null;

  /// Pengguna belum pernah ditawari tur.
  bool get shouldAsk => _loaded && !_asked;
  bool isDone(String page) => _done.contains(page);

  /// Bab [page] perlu dibuka sendiri saat halamannya pertama kali dikunjungi.
  bool wants(String page) =>
      _loaded && _on && !_done.contains(page) && kTours.containsKey(page);

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    final v = p.getStringList(_pref);
    _loaded = true;
    _asked = v != null;
    _on = v != null && v.isNotEmpty && v.first == 'on';
    _done
      ..clear()
      ..addAll(v == null ? const [] : v.skip(1));
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setStringList(_pref, [_on ? 'on' : 'off', ..._done]);
  }

  /// Jawaban atas tawaran tur.
  Future<void> answer(bool yes) {
    _asked = true;
    _on = yes;
    return _save();
  }

  /// Ulangi semua bab, satu per halaman yang dibuka.
  Future<void> restart() {
    _done.clear();
    return answer(true);
  }

  void start(BuildContext context, String page) {
    final steps = kTours[page];
    if (steps == null || active) return;
    _entry = OverlayEntry(
      builder: (_) => _TourView(key: _view, steps: steps, page: page),
    );
    Overlay.of(context, rootOverlay: true).insert(_entry!);
  }

  /// Tutup tur yang tampil. Tombol Kembali memanggil ini juga.
  void close() {
    final page = _view.currentState?.widget.page;
    _entry?.remove();
    _entry = null;
    if (page != null) {
      _done.add(page);
      unawaited(_save());
    }
  }

  /// "Lewati": bab ini ditutup dan bab halaman lain tidak muncul sendiri.
  void skip() {
    _on = false;
    close();
  }
}

Element? _find(String id) {
  final key = ValueKey<String>(id);
  Element? hit;
  void walk(Element e) {
    if (hit != null) return;
    if (e.widget.key == key) {
      final r = e.findRenderObject();
      if (r is RenderBox && r.attached && r.hasSize) {
        hit = e;
        return;
      }
    }
    e.debugVisitOnstageChildren(walk);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(walk);
  return hit;
}

class _TourView extends StatefulWidget {
  final String page;
  final List<TourStep> steps;
  const _TourView({super.key, required this.steps, required this.page});
  @override
  State<_TourView> createState() => _TourViewState();
}

class _TourViewState extends State<_TourView>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final _move = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 340),
  );
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
    value: 1,
  );
  int _i = -1;
  Rect? _from, _to;
  bool _busy = false;
  Offset? _down;

  TourStep get _step => widget.steps[_i];
  bool get _still => MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  bool get _last => _i == widget.steps.length - 1;

  Rect? get _rect {
    final a = _from, b = _to;
    if (b == null) return null;
    if (a == null) return b;
    return Rect.lerp(a, b, Curves.easeInOutCubic.transform(_move.value));
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
    WidgetsBinding.instance.addPostFrameCallback((_) => _go(1));
  }

  @override
  void dispose() {
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
    WidgetsBinding.instance.removeObserver(this);
    _move.dispose();
    _pulse.dispose();
    super.dispose();
  }

  @override
  void didChangeMetrics() =>
      WidgetsBinding.instance.addPostFrameCallback((_) => _measure());

  /// Ketukan di dalam sorotan: pada langkah "coba", widgetnya ikut menerima.
  void _onPointer(PointerEvent e) {
    final hole = _to;
    if (hole == null || _i < 0 || _busy) return;
    if (e is PointerDownEvent) {
      _down = hole.contains(e.position) ? e.position : null;
    } else if (e is PointerUpEvent && _down != null) {
      final near = (e.position - _down!).distance < 18;
      _down = null;
      // Langkah coba menunggu sebentar supaya hasil ketukannya terlihat.
      if (near) _go(1, wait: _step.tryIt ? 700 : 0);
    }
  }

  Future<void> _go(int dir, {int wait = 0}) async {
    if (_busy) return;
    _busy = true;
    if (wait > 0) {
      await Future<void>.delayed(Duration(milliseconds: wait));
      if (!mounted) return;
    }
    var n = _i + dir;
    Element? e;
    while (n >= 0 && n < widget.steps.length) {
      e = await _reach(widget.steps[n].target);
      if (!mounted) return;
      if (e != null) break;
      n += dir;
    }
    _busy = false;
    if (e == null) {
      // Tidak ada langkah lagi ke depan: selesai. Ke belakang: tetap di sini.
      if (dir > 0) Tour.I.close();
      return;
    }
    final to = _rectOf(e);
    setState(() {
      _from = _rect;
      _to = to;
      _i = n;
    });
    if (_still || _from == null) {
      _move.value = 1;
    } else {
      _move.forward(from: 0);
    }
    if (!_still) _pulse.forward(from: 0);
    // Isi halaman bisa bergeser sesaat setelah langkah sebelumnya.
    await Future<void>.delayed(const Duration(milliseconds: 420));
    if (mounted && _i == n) _measure();
  }

  void _tapTarget() {
    var done = false;
    void walk(Element e) {
      if (done) return;
      final w = e.widget;
      if (w is GestureDetector && w.onTap != null) {
        done = true;
        w.onTap!();
        return;
      }
      e.visitChildren(walk);
    }

    final e = _find(_step.target);
    if (e != null) walk(e);
  }

  void _measure() {
    if (!mounted || _i < 0) return;
    final e = _find(_step.target);
    if (e == null) return;
    final r = _rectOf(e);
    if (r != _to) {
      setState(() {
        _from = r;
        _to = r;
      });
    }
  }

  /// Temukan targetnya, gulir halaman bila perlu.
  Future<Element?> _reach(String id) async {
    var e = _find(id);
    if (e == null) {
      final pos = _pageScroll();
      if (pos != null) {
        pos.jumpTo(0);
        for (var k = 0; k < 16; k++) {
          await WidgetsBinding.instance.endOfFrame;
          if (!mounted) return null;
          e = _find(id);
          if (e != null || pos.pixels >= pos.maxScrollExtent) break;
          pos.jumpTo(
            math.min(
              pos.pixels + pos.viewportDimension * .7,
              pos.maxScrollExtent,
            ),
          );
        }
      }
    }
    if (e == null || !e.mounted) return null;
    if (Scrollable.maybeOf(e, axis: Axis.vertical) != null) {
      final h = (e.findRenderObject()! as RenderBox).size.height;
      await Scrollable.ensureVisible(
        e,
        alignment: h > 300 ? .04 : .22,
        duration: Duration(milliseconds: _still ? 0 : 260),
        curve: Curves.easeInOut,
      );
      await WidgetsBinding.instance.endOfFrame;
    }
    return e.mounted ? e : null;
  }

  /// Gulungan utama halaman: yang vertikal dan paling tinggi.
  ScrollPosition? _pageScroll() {
    ScrollPosition? best;
    void walk(Element e) {
      if (e is StatefulElement && e.state is ScrollableState) {
        final p = (e.state as ScrollableState).position;
        if (p.axis == Axis.vertical &&
            p.hasContentDimensions &&
            p.hasViewportDimension &&
            p.viewportDimension > (best?.viewportDimension ?? 0)) {
          best = p;
        }
      }
      e.debugVisitOnstageChildren(walk);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(walk);
    return best;
  }

  Rect _rectOf(Element e) {
    final box = e.findRenderObject()! as RenderBox;
    final size = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    final r = (box.localToGlobal(Offset.zero) & box.size).inflate(7);
    final safe = Rect.fromLTRB(
      5,
      pad.top + 2,
      size.width - 5,
      size.height - pad.bottom - 2,
    );
    return r.intersect(safe);
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([_move, _pulse]),
    builder: (context, _) {
      final rect = _rect;
      if (rect == null || _i < 0) {
        return const AbsorbPointer(
          child: ColoredBox(
            color: Colors.transparent,
            child: SizedBox.expand(),
          ),
        );
      }
      final size = MediaQuery.sizeOf(context);
      final pad = MediaQuery.paddingOf(context);
      final target = _to!;
      final below = size.height - pad.bottom - target.bottom;
      final above = target.top - pad.top;
      final down = below >= above;
      final need = 190 * MediaQuery.textScalerOf(context).scale(1) + 40;
      final apart = math.max(below, above) >= need;
      return Stack(
        children: [
          Positioned.fill(
            child: _Hole(
              hole: _step.tryIt && !_busy ? rect : null,
              child: BlockSemantics(
                child: CustomPaint(
                  painter: _ScrimPainter(
                    rect,
                    _pulse.value,
                    cable: !apart
                        ? 0
                        : down
                        ? 1
                        : -1,
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: CustomSingleChildLayout(
              delegate: _CardSpot(target, down, apart, pad),
              child: _Card(
                step: _step,
                index: _i,
                total: widget.steps.length,
                last: _last,
                onNext: () {
                  iosTapBuzz();
                  if (_last) {
                    Tour.I.close();
                  } else if (_step.tryIt) {
                    // Langkah berikutnya bergantung pada ketukan ini.
                    _tapTarget();
                    _go(1, wait: 450);
                  } else {
                    _go(1);
                  }
                },
                onBack: _i == 0
                    ? null
                    : () {
                        iosTapBuzz();
                        _go(-1);
                      },
                onSkip: () {
                  iosTapBuzz();
                  Tour.I.skip();
                },
              ),
            ),
          ),
        ],
      );
    },
  );
}

/// Menelan semua ketukan, kecuali di dalam [hole].
class _Hole extends SingleChildRenderObjectWidget {
  final Rect? hole;
  const _Hole({required this.hole, required Widget super.child});
  @override
  RenderObject createRenderObject(BuildContext context) => _HoleBox(hole);
  @override
  void updateRenderObject(BuildContext context, _HoleBox r) => r.hole = hole;
}

class _HoleBox extends RenderProxyBox {
  Rect? hole;
  _HoleBox(this.hole);
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (hole?.contains(position) ?? false) return false;
    result.add(BoxHitTestEntry(this, position));
    return true;
  }
}

RRect _holeShape(Rect r) => RRect.fromRectAndRadius(
  r,
  Radius.circular(
    (r.width - r.height).abs() < 14 && r.width < 110
        ? r.shortestSide / 2
        : math.min(26, r.shortestSide / 2),
  ),
);

class _ScrimPainter extends CustomPainter {
  final Rect hole;
  final double pulse;

  /// Kabel dari sorotan ke kartu: 1 ke bawah, -1 ke atas, 0 tidak ada.
  final int cable;
  const _ScrimPainter(this.hole, this.pulse, {required this.cable});

  @override
  void paint(Canvas c, Size s) {
    final shape = _holeShape(hole);
    c.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & s)
        ..addRRect(shape),
      Paint()..color = const Color(0xD6101B31),
    );
    final pen = Paint()
      ..color = Pulau.gold
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5;
    c.drawRRect(shape, pen);
    if (pulse < 1) {
      c.drawRRect(
        shape.inflate(16 * Curves.easeOut.transform(pulse)),
        Paint()
          ..color = Pulau.gold.withValues(alpha: .7 * (1 - pulse))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }
    if (cable != 0) {
      final x = hole.center.dx.clamp(44.0, s.width - 44);
      final y = cable > 0 ? hole.bottom : hole.top;
      c.drawLine(Offset(x, y), Offset(x, y + 22.0 * cable), pen);
    }
  }

  @override
  bool shouldRepaint(_ScrimPainter o) =>
      o.hole != hole || o.pulse != pulse || o.cable != cable;
}

class _CardSpot extends SingleChildLayoutDelegate {
  final Rect target;
  final bool down, apart;
  final EdgeInsets pad;
  const _CardSpot(this.target, this.down, this.apart, this.pad);

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints c) => BoxConstraints(
    maxWidth: math.min(400, c.maxWidth - 28),
    maxHeight: c.maxHeight - pad.vertical - 16,
  );

  @override
  Offset getPositionForChild(Size s, Size child) {
    final lo = pad.top + 8;
    final hi = math.max(lo, s.height - pad.bottom - 12 - child.height);
    final y = !apart
        // Sorotan memenuhi layar: kartu menumpang di sisi yang lebih lega.
        ? (down ? hi : lo)
        : down
        ? target.bottom + 20
        : target.top - 20 - child.height;
    return Offset((s.width - child.width) / 2, y.clamp(lo, hi));
  }

  @override
  bool shouldRelayout(_CardSpot o) =>
      o.target != target || o.down != down || o.apart != apart || o.pad != pad;
}

class _Card extends StatelessWidget {
  final TourStep step;
  final int index, total;
  final bool last;
  final VoidCallback onNext, onSkip;
  final VoidCallback? onBack;
  const _Card({
    required this.step,
    required this.index,
    required this.total,
    required this.last,
    required this.onNext,
    required this.onSkip,
    this.onBack,
  });

  @override
  Widget build(BuildContext context) => Material(
    key: const Key('tur-kartu'),
    color: Colors.white,
    borderRadius: BorderRadius.circular(26),
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 14, 14, 12),
      child: Semantics(
        container: true,
        liveRegion: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              label: 'Langkah ${index + 1} dari $total',
              child: Row(
                children: [
                  for (var i = 0; i < total; i++)
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: DayBulb(
                        size: 20,
                        on: i <= index,
                        today: i == index,
                        light: true,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(step.title, style: fr(21, w: 700, h: 1.2)),
            const SizedBox(height: 4),
            Text(step.text, style: sv(15, c: Pulau.ink, h: 1.45)),
            const SizedBox(height: 10),
            Row(
              children: [
                if (!last)
                  TextButton(
                    key: const Key('tur-lewati'),
                    onPressed: onSkip,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      foregroundColor: Pulau.ink,
                    ),
                    child: const Text('Lewati'),
                  ),
                const Spacer(),
                if (onBack != null)
                  IconButton(
                    key: const Key('tur-kembali'),
                    tooltip: 'Langkah sebelumnya',
                    onPressed: onBack,
                    icon: const Icon(Icons.arrow_back_rounded, size: 22),
                  ),
                const SizedBox(width: 4),
                Flexible(
                  child: Material(
                    color: Pulau.ink,
                    borderRadius: BorderRadius.circular(24),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      key: const Key('tur-lanjut'),
                      onTap: onNext,
                      child: Container(
                        constraints: const BoxConstraints(
                          minHeight: 48,
                          minWidth: 104,
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        alignment: Alignment.center,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            last ? 'Selesai' : 'Lanjut',
                            style: fr(16.5, w: 600, c: Colors.white),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// Tawaran tur saat aplikasi pertama kali dibuka.
Future<bool> askForTour(BuildContext context) async =>
    await showSvSheet<bool>(
      context,
      (ctx) => SheetFrame(
        title: 'Mau diajak keliling dulu?',
        footer: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton(
              key: const Key('tur-mulai'),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Mulai tur'),
            ),
            TextButton(
              key: const Key('tur-tolak'),
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Lewati, langsung pakai'),
            ),
          ],
        ),
        children: [
          Container(
            height: 150,
            alignment: Alignment.bottomCenter,
            padding: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: Pulau.room['jadwal'] == null
                  ? null
                  : const Color(0xFFC4DEE0),
              borderRadius: BorderRadius.circular(22),
            ),
            child: const RoosterBank(level: .55, width: 132, coins: 0),
          ),
          const SizedBox(height: 14),
          Text(
            'Mulai dari ${kTours['home']!.length} langkah di Beranda. Halaman lain dijelaskan singkat saat pertama kali kamu membukanya.',
            style: sv(15, h: 1.5),
          ),
        ],
      ),
    ) ??
    false;
