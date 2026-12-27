// Banner bersama: tampil di Profil dan Tabungan. Tanpa foto, memakai gambar
// senja bawaan. Ketuk untuk menggantinya dari galeri.

import 'package:flutter/material.dart';

import '../store.dart';
import '../ui_kit.dart';
import '../widgets.dart';
import 'photo_crop.dart';

class SvCover extends StatelessWidget {
  /// Perbandingan lebar dan tinggi; pemotong foto memakai angka yang sama
  /// supaya hasilnya persis seperti yang dipilih.
  static const aspect = 2.2;

  final double radius;
  final bool editable;
  const SvCover({super.key, this.radius = 28, this.editable = true});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AppState.I,
    builder: (context, _) {
      final img = AppState.I.cover;
      const art = SizedBox.expand(child: CustomPaint(painter: CoverArt()));
      final pic = ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: AspectRatio(
          aspectRatio: aspect,
          child: img == null
              ? art
              : Image.memory(
                  img,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  excludeFromSemantics: true,
                  errorBuilder: (_, _, _) => art,
                ),
        ),
      );
      if (!editable) return pic;
      return Semantics(
        button: true,
        label: 'Ganti banner',
        excludeSemantics: true,
        child: GestureDetector(
          key: const Key('banner'),
          onTap: () => showCoverSheet(context),
          child: Stack(
            children: [
              pic,
              Positioned(
                right: 10,
                top: 10,
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFF101B31),
                      width: 2,
                    ),
                  ),
                  child: const Icon(
                    Icons.wallpaper_rounded,
                    size: 19,
                    color: Color(0xFF101B31),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

Future<void> showCoverSheet(BuildContext context) async {
  iosTapBuzz();
  final old = AppState.I.cover;
  final pick = await showSvSheet<String>(
    context,
    (ctx) => SheetFrame(
      title: 'Banner',
      subtitle: 'Dipakai di Profil dan Tabungan.',
      children: [
        const SvCover(editable: false, radius: 18),
        const SizedBox(height: 18),
        FilledButton.icon(
          key: const Key('banner-galeri'),
          onPressed: () => Navigator.pop(ctx, 'galeri'),
          icon: const Icon(Icons.photo_library_outlined, size: 20),
          label: Text(old == null ? 'Pilih dari galeri' : 'Ganti dari galeri'),
        ),
        if (old != null) ...[
          const SizedBox(height: 8),
          OutlinedButton(
            key: const Key('banner-bawaan'),
            onPressed: () => Navigator.pop(ctx, 'bawaan'),
            child: const Text('Pakai gambar bawaan'),
          ),
        ],
      ],
    ),
  );
  if (!context.mounted || pick == null) return;
  final jpg = pick == 'bawaan'
      ? null
      : await pickAndCrop(
          context,
          title: 'Atur banner',
          outWidth: 1200,
          aspect: SvCover.aspect,
        );
  if (pick == 'galeri' && jpg == null) return;
  final ok = await AppState.I.setCover(jpg);
  if (!context.mounted) return;
  svToast(
    context,
    !ok
        ? 'Banner tidak tersimpan. Coba foto lain.'
        : jpg == null
        ? 'Banner kembali ke gambar bawaan'
        : 'Banner diganti',
    action: SnackBarAction(
      label: 'Urungkan',
      onPressed: () => AppState.I.setCover(old),
    ),
  );
}

/// Senja di atas bukit, warna datar berlapis seperti cetakan poster.
class CoverArt extends CustomPainter {
  const CoverArt();

  @override
  void paint(Canvas c, Size s) {
    c
      ..clipRect(Offset.zero & s)
      ..scale(s.width / 390, s.height / 177);
    final p = Paint()..color = const Color(0xFF13223F);
    c.drawRect(const Rect.fromLTWH(0, 0, 390, 177), p);
    const sun = Offset(98, 104);
    for (final (r, color) in const [
      (196.0, 0xFF1D3B56),
      (142.0, 0xFF1F5560),
      (96.0, 0xFF2F7F95),
      (50.0, 0xFFE8B548),
    ]) {
      c.drawCircle(sun, r, p..color = Color(color));
    }
    for (final (x, y, r) in const [
      (318.0, 26.0, 2.0),
      (356.0, 58.0, 1.6),
      (286.0, 48.0, 1.4),
      (338.0, 84.0, 1.4),
    ]) {
      c.drawCircle(Offset(x, y), r, p..color = Colors.white);
    }
    void hill(Path path, int color) => c.drawPath(
      path
        ..lineTo(390, 177)
        ..lineTo(0, 177)
        ..close(),
      p..color = Color(color),
    );
    hill(
      Path()
        ..moveTo(0, 124)
        ..quadraticBezierTo(80, 92, 176, 122)
        ..quadraticBezierTo(280, 152, 390, 92),
      0xFF0B7472,
    );
    hill(
      Path()
        ..moveTo(0, 152)
        ..quadraticBezierTo(120, 120, 236, 146)
        ..quadraticBezierTo(320, 164, 390, 138),
      0xFF66B07A,
    );
    // Cemara di bukit kanan memberi ukuran pada pemandangan.
    for (final (x, y, h) in const [
      (322.0, 118.0, 34.0),
      (344.0, 111.0, 44.0),
      (366.0, 102.0, 30.0),
    ]) {
      c.drawPath(
        Path()
          ..moveTo(x, y - h)
          ..lineTo(x + h * .3, y + 4)
          ..lineTo(x - h * .3, y + 4)
          ..close(),
        p..color = const Color(0xFF101B31),
      );
    }
  }

  @override
  bool shouldRepaint(CoverArt old) => false;
}
