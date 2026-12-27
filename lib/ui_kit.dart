// Komponen bersama tampilan v1.5.
//
// Aturan pakai:
//  * Satu halaman = satu bidang gelap (`HillPanel`) paling banyak; sisanya
//    `Panel` putih tanpa bayangan. Baris di dalam panel datar, dipisah garis
//    rambut, bukan kartu di dalam kartu.
//  * Judul memakai huruf kalimat (bukan HURUF BESAR) dan langsung menyebut isi.

import 'package:flutter/material.dart';

import 'theme.dart';
import 'widgets.dart';

const kTab = [FontFeature.tabularFigures()];

TextStyle sv(
  double size, {
  FontWeight w = FontWeight.w500,
  Color c = Star.ink,
  double? h,
  double? ls,
  bool tab = false,
}) => TextStyle(
  fontFamily: 'Manrope',
  fontSize: size,
  fontWeight: w,
  color: c,
  height: h,
  letterSpacing: ls,
  fontFeatures: tab ? kTab : null,
);

/// Logo aplikasi yang sama dengan ikon di layar utama HP.
class AppMark extends StatelessWidget {
  final double size;
  final double? radius;
  const AppMark({super.key, this.size = 40, this.radius});

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(radius ?? size * .26),
    child: Image.asset(
      'assets/app_icon.png',
      width: size,
      height: size,
      fit: BoxFit.cover,
      cacheWidth: (size * 3).round(),
      semanticLabel: 'Logo SELF VOLTA',
    ),
  );
}

/// Panel putih datar.
class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color color;
  final double radius;
  final bool border;
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.color = Star.surface,
    this.radius = 20,
    this.border = true,
  });

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: border ? const BorderSide(color: Star.lineSoft) : BorderSide.none,
    );
    return Material(
      color: color,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? Padding(padding: padding, child: child)
          : InkWell(
              onTap: () {
                iosTapBuzz();
                onTap!();
              },
              child: Padding(padding: padding, child: child),
            ),
    );
  }
}

/// Bidang gelap dengan bukit, turunan dari hero sholat & cuaca di Beranda.
class HillPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final List<Color> sky;
  final Color back;
  final Color front;
  final double horizon;
  const HillPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.radius = 24,
    this.sky = const [Color(0xFF14223F), Color(0xFF17495A)],
    this.back = const Color(0xFF1B6470),
    this.front = const Color(0xFF0E8C87),
    this.horizon = .72,
  });

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: CustomPaint(
      painter: _HillPainter(sky, back, front, horizon),
      child: Material(
        type: MaterialType.transparency,
        child: Padding(padding: padding, child: child),
      ),
    ),
  );
}

class _HillPainter extends CustomPainter {
  final List<Color> sky;
  final Color back, front;
  final double horizon;
  const _HillPainter(this.sky, this.back, this.front, this.horizon);

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    canvas.drawRect(
      Offset.zero & s,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: sky,
        ).createShader(Offset.zero & s),
    );
    final y = h * horizon;
    final amp = (h * .07).clamp(8.0, 22.0);
    canvas.drawPath(
      Path()
        ..moveTo(0, y)
        ..quadraticBezierTo(w * .28, y - amp * 1.8, w * .60, y - amp * .2)
        ..quadraticBezierTo(w * .84, y + amp, w, y - amp * .7)
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close(),
      Paint()..color = back,
    );
    final f = y + amp * 1.3;
    canvas.drawPath(
      Path()
        ..moveTo(0, f)
        ..quadraticBezierTo(w * .34, f - amp * 1.5, w * .66, f - amp * .1)
        ..quadraticBezierTo(w * .86, f + amp * .8, w, f - amp * .4)
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close(),
      Paint()..color = front,
    );
  }

  @override
  bool shouldRepaint(covariant _HillPainter o) =>
      o.horizon != horizon || o.back != back || o.front != front;
}

/// Judul halaman: besar, rata kiri, dengan aksi ikon di kanan.
class PageHead extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  const PageHead(
    this.title, {
    super.key,
    this.subtitle,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 4, 0, 14),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: sv(26, w: FontWeight.w800, h: 1.12, ls: -.9),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(subtitle!, style: sv(13, c: Star.mut, h: 1.35)),
              ],
            ],
          ),
        ),
        for (final a in actions) ...[const SizedBox(width: 6), a],
      ],
    ),
  );
}

/// Tombol ikon bulat berlatar putih untuk aksi halaman.
class RoundIcon extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color color;
  final Color bg;
  final double size;
  const RoundIcon({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.color = Star.ink,
    this.bg = Star.surface,
    this.size = 44,
  });

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Material(
      color: bg,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          iosTapBuzz();
          onTap();
        },
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, size: size * .46, color: color),
        ),
      ),
    ),
  );
}

/// Judul bagian. [action] = tautan teks di kanan.
class SectionTitle extends StatelessWidget {
  final String text;
  final String? note;
  final String? action;
  final VoidCallback? onAction;
  const SectionTitle(
    this.text, {
    super.key,
    this.note,
    this.action,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 0, 0, 0),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 40),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(text, style: sv(17, w: FontWeight.w800, h: 1.25, ls: -.4)),
                if (note != null)
                  Text(note!, style: sv(12, c: Star.mut, h: 1.35)),
              ],
            ),
          ),
          if (action != null)
            Flexible(
              flex: 0,
              child: TextButton(
                onPressed: () {
                  iosTapBuzz();
                  onAction?.call();
                },
                style: TextButton.styleFrom(
                  minimumSize: const Size(44, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                child: Text(action!, style: sv(13, w: FontWeight.w700, c: Star.star)),
              ),
            ),
        ],
      ),
    ),
  );
}

/// Bilah progres tunggal dengan penanda opsional ([mark] 0..1).
class ProgressLine extends StatelessWidget {
  final double value;
  final double? mark;
  final Color color;
  final Color track;
  final Color markColor;
  final double height;
  const ProgressLine(
    this.value, {
    super.key,
    this.mark,
    this.color = Star.star,
    this.track = Star.fillStrong,
    this.markColor = Star.ink,
    this.height = 8,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    height: mark == null ? height : height + 8,
    width: double.infinity,
    child: CustomPaint(
      painter: _LinePainter(
        value.isFinite ? value.clamp(0.0, 1.0) : 0,
        mark?.clamp(0.0, 1.0),
        color,
        track,
        markColor,
        height,
      ),
    ),
  );
}

class _LinePainter extends CustomPainter {
  final double v;
  final double? mark;
  final Color color, track, markColor;
  final double h;
  const _LinePainter(
    this.v,
    this.mark,
    this.color,
    this.track,
    this.markColor,
    this.h,
  );

  @override
  void paint(Canvas canvas, Size s) {
    final top = (s.height - h) / 2;
    final r = Radius.circular(h / 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(0, top, s.width, h), r),
      Paint()..color = track,
    );
    if (v > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, top, (s.width * v).clamp(h, s.width), h),
          r,
        ),
        Paint()..color = color,
      );
    }
    if (mark != null) {
      final x = (s.width * mark!).clamp(1.5, s.width - 1.5);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x - 1.5, 0, 3, s.height),
          const Radius.circular(2),
        ),
        Paint()..color = markColor,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _LinePainter o) =>
      o.v != v || o.mark != mark || o.color != color;
}

/// Baris daftar dalam panel (ikon, judul, keterangan, nilai, panah).
class NavRow extends StatelessWidget {
  final IconData? icon;
  final Widget? leading;
  final String title;
  final String? subtitle;
  final String? value;
  final VoidCallback? onTap;
  final Widget? trailing;
  final Color color;
  final bool last;
  const NavRow({
    super.key,
    this.icon,
    this.leading,
    required this.title,
    this.subtitle,
    this.value,
    this.onTap,
    this.trailing,
    this.color = Star.ink,
    this.last = false,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap == null
        ? null
        : () {
            iosTapBuzz();
            onTap!();
          },
    child: Container(
      constraints: const BoxConstraints(minHeight: 58),
      margin: const EdgeInsets.only(left: 16),
      padding: const EdgeInsets.fromLTRB(0, 10, 12, 10),
      decoration: BoxDecoration(
        border: last
            ? null
            : const Border(bottom: BorderSide(color: Star.lineSoft)),
      ),
      child: Row(
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 12)],
          if (icon != null) ...[
            Icon(icon, size: 21, color: color),
            const SizedBox(width: 14),
          ],
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: sv(14.5, w: FontWeight.w700, c: color, h: 1.3)),
                if (subtitle != null)
                  Text(subtitle!, style: sv(12.5, c: Star.mut, h: 1.35)),
              ],
            ),
          ),
          if (value != null) ...[
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width * .4,
              ),
              child: Text(
                value!,
                textAlign: TextAlign.right,
                style: sv(13, w: FontWeight.w600, c: Star.mut, tab: true),
              ),
            ),
          ],
          ?trailing,
          if (onTap != null && trailing == null)
            const Padding(
              padding: EdgeInsets.only(left: 4),
              child: Icon(Icons.chevron_right_rounded, size: 20, color: Star.faint),
            ),
        ],
      ),
    ),
  );
}

/// Pilihan tunggal berderet (segmented) dengan indikator pill geser mulus.
class Segments<T> extends StatelessWidget {
  final List<(T, String)> items;
  final T value;
  final ValueChanged<T> onPick;
  const Segments({
    super.key,
    required this.items,
    required this.value,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    final idx = items.indexWhere((e) => e.$1 == value);
    final sel = idx < 0 ? 0 : idx;
    final alignX = items.length <= 1
        ? 0.0
        : -1.0 + (2.0 * sel / (items.length - 1));
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Star.sunken,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedAlign(
              alignment: Alignment(alignX, 0),
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              child: FractionallySizedBox(
                widthFactor: items.isEmpty ? 1 : 1 / items.length,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Star.surface,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x120F172A),
                        blurRadius: 6,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final (v, label) in items)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: v == value,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        iosTapBuzz();
                        onPick(v);
                      },
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 38),
                        child: Container(
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: AnimatedDefaultTextStyle(
                              duration: const Duration(milliseconds: 180),
                              curve: Curves.easeOut,
                              style: sv(
                                13,
                                w: v == value ? FontWeight.w800 : FontWeight.w600,
                                c: v == value ? Star.ink : Star.mut,
                              ),
                              child: Text(label),
                            ),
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
    );
  }
}

/// Transisi konten halus saat berpindah tab/submenu agar tidak lompat mendadak.
class SegmentReveal extends StatelessWidget {
  final Widget child;
  final Duration duration;
  const SegmentReveal({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 220),
  });

  @override
  Widget build(BuildContext context) => AnimatedSize(
    duration: duration,
    curve: Curves.easeOutCubic,
    alignment: Alignment.topCenter,
    child: AnimatedSwitcher(
      duration: duration,
      reverseDuration: const Duration(milliseconds: 150),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeIn,
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.topCenter,
        children: [...previous, ?current],
      ),
      transitionBuilder: (c, a) => FadeTransition(
        opacity: a,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.025),
            end: Offset.zero,
          ).animate(a),
          child: c,
        ),
      ),
      child: child,
    ),
  );
}

/// Tombol −/nilai/+.
class Stepper2 extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;
  const Stepper2({
    super.key,
    required this.label,
    required this.value,
    this.onMinus,
    this.onPlus,
  });

  Widget _btn(IconData i, String tip, VoidCallback? f) => IconButton(
    tooltip: tip,
    onPressed: f == null
        ? null
        : () {
            iosTapBuzz();
            f();
          },
    style: IconButton.styleFrom(
      backgroundColor: Star.fill,
      disabledBackgroundColor: Star.fill,
      minimumSize: const Size(44, 44),
    ),
    icon: Icon(i, size: 20, color: f == null ? Star.overlay : Star.ink),
  );

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Expanded(child: Text(label, style: sv(14, w: FontWeight.w600))),
        _btn(Icons.remove_rounded, 'Kurangi $label', onMinus),
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 74),
          child: Text(
            value,
            textAlign: TextAlign.center,
            style: sv(15.5, w: FontWeight.w800, tab: true),
          ),
        ),
        _btn(Icons.add_rounded, 'Tambah $label', onPlus),
      ],
    ),
  );
}

/// Kerangka sheet bawah: pegangan, judul, isi yang bisa digulir.
class SheetFrame extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> children;
  final Widget? footer;
  final Widget? action;
  const SheetFrame({
    super.key,
    required this.title,
    this.subtitle,
    required this.children,
    this.footer,
    this.action,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: Align(
      alignment: Alignment.bottomCenter,
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 440,
          maxHeight: MediaQuery.sizeOf(context).height * .9,
        ),
        child: Material(
          color: Star.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          clipBehavior: Clip.antiAlias,
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 10),
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Star.overlay,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 10, 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: sv(19, w: FontWeight.w800, h: 1.2, ls: -.5),
                              ),
                              if (subtitle != null) ...[
                                const SizedBox(height: 3),
                                Text(
                                  subtitle!,
                                  style: sv(13, c: Star.mut, h: 1.4),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      ?action,
                      IconButton(
                        tooltip: 'Tutup',
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 22,
                          color: Star.mut,
                        ),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: children,
                    ),
                  ),
                ),
                if (footer != null)
                  Container(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
                    decoration: const BoxDecoration(
                      border: Border(top: BorderSide(color: Star.lineSoft)),
                    ),
                    child: footer,
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

Future<T?> showSvSheet<T>(BuildContext context, WidgetBuilder builder) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: builder,
    );

void svToast(BuildContext context, String text, {SnackBarAction? action}) {
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Text(text),
        action: action,
        duration: Duration(milliseconds: action == null ? 2200 : 2750),
        // Ditambah animasi masuk, pesan dengan Urungkan tampil 3 detik.
        // Bawaan Flutter: pesan bertombol menetap sampai ditutup sendiri.
        persist: false,
      ),
    );
}

/// Halaman turunan (didorong di atas shell) dengan bilah judul sederhana.
class SubPage extends StatelessWidget {
  final String title;
  final List<Widget> children;
  final List<Widget> actions;
  const SubPage({
    super.key,
    required this.title,
    required this.children,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Star.bg,
    appBar: AppBar(
      title: Text(title),
      leading: IconButton(
        tooltip: 'Kembali',
        onPressed: () => Navigator.maybePop(context),
        icon: const Icon(Icons.arrow_back_rounded),
      ),
      actions: actions,
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: children,
        ),
      ),
    ),
  );
}

Future<void> pushPage(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
