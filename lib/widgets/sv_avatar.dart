// Foto profil bulat. Tanpa foto, memakai logo aplikasi yang sama dengan ikon
// di layar utama HP. Termasuk pemilihan dan pemotongan foto dari galeri.

import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../store.dart';
import '../ui_kit.dart';
import '../widgets.dart';

class SvAvatar extends StatelessWidget {
  final double size;

  /// Cincin luar; dipakai di halaman Profil.
  final Color? ring;
  const SvAvatar({super.key, this.size = 44, this.ring});

  @override
  Widget build(BuildContext context) {
    final img = AppState.I.avatar;
    final pic = ClipOval(
      child: SizedBox(
        width: size,
        height: size,
        child: img == null
            ? Image.asset(
                'assets/app_icon.png',
                fit: BoxFit.cover,
                cacheWidth: (size * 3).round(),
              )
            : Image.memory(
                img,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) =>
                    Image.asset('assets/app_icon.png', fit: BoxFit.cover),
              ),
      ),
    );
    if (ring == null) return pic;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: ring, shape: BoxShape.circle),
      child: pic,
    );
  }
}

/// Lembar pilihan foto: ambil dari galeri, atau kembali ke logo.
Future<void> showAvatarSheet(BuildContext context) async {
  iosTapBuzz();
  final has = AppState.I.avatar != null;
  final pick = await showSvSheet<String>(
    context,
    (ctx) => SheetFrame(
      title: 'Foto profil',
      children: [
        const Center(child: SvAvatar(size: 120)),
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: () => Navigator.pop(ctx, 'galeri'),
          icon: const Icon(Icons.photo_library_outlined, size: 20),
          label: Text(has ? 'Ganti dari galeri' : 'Pilih dari galeri'),
        ),
        if (has) ...[
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx, 'logo'),
            child: const Text('Pakai logo SELF VOLTA'),
          ),
        ],
      ],
    ),
  );
  if (!context.mounted) return;
  if (pick == 'logo') {
    await AppState.I.setAvatar(null);
    if (context.mounted) svToast(context, 'Foto profil kembali ke logo');
  }
  if (pick != 'galeri') return;
  Uint8List? bytes;
  try {
    bytes = await pickImageBytes();
  } catch (_) {
    if (context.mounted) svToast(context, 'Galeri tidak bisa dibuka.');
    return;
  }
  if (bytes == null || !context.mounted) return;
  ui.Image image;
  try {
    // Dikecilkan saat dibaca supaya foto kamera besar tidak memenuhi memori.
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final desc = await ui.ImageDescriptor.encoded(buffer);
    final landscape = desc.width >= desc.height;
    final codec = await desc.instantiateCodec(
      targetHeight: landscape ? desc.height.clamp(1, 1024) : null,
      targetWidth: landscape ? null : desc.width.clamp(1, 1024),
    );
    image = (await codec.getNextFrame()).image;
  } catch (_) {
    if (context.mounted) {
      svToast(context, 'File itu bukan foto yang bisa dibaca.');
    }
    return;
  }
  if (!context.mounted) return;
  final png = await Navigator.of(context, rootNavigator: true).push<Uint8List>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _CropPage(image: image),
    ),
  );
  if (png == null) return;
  await AppState.I.setAvatar(png);
  if (context.mounted) svToast(context, 'Foto profil diganti');
}

/// Dibuka lewat variabel supaya tes bisa mengganti galeri.
@visibleForTesting
Future<Uint8List?> Function() pickImageBytes = _pickFromGallery;

Future<Uint8List?> _pickFromGallery() async {
  final file = await FilePicker.pickFile(
    dialogTitle: 'Pilih foto profil',
    type: FileType.image,
  );
  return file?.readAsBytes();
}

/// Geser dan cubit foto di dalam lingkaran, lalu simpan 384 x 384.
class _CropPage extends StatefulWidget {
  final ui.Image image;
  const _CropPage({required this.image});

  @override
  State<_CropPage> createState() => _CropPageState();
}

class _CropPageState extends State<_CropPage> {
  final _key = GlobalKey();
  bool _busy = false;

  Future<void> _save(double side) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final box =
          _key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await box.toImage(pixelRatio: 384 / side);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      img.dispose();
      if (mounted) Navigator.pop(context, data!.buffer.asUint8List());
    } catch (_) {
      if (mounted) {
        setState(() => _busy = false);
        svToast(context, 'Foto gagal disimpan. Coba foto lain.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final side = (size.shortestSide - 48).clamp(200.0, 380.0);
    final im = widget.image;
    final k = side / (im.width < im.height ? im.width : im.height);
    return Scaffold(
      backgroundColor: const Color(0xFF14223F),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          'Atur foto',
          style: sv(17, w: FontWeight.w700, c: Colors.white),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: Stack(
                  children: [
                    RepaintBoundary(
                      key: _key,
                      child: SizedBox.square(
                        dimension: side,
                        child: InteractiveViewer(
                          constrained: false,
                          minScale: 1,
                          maxScale: 5,
                          child: SizedBox(
                            width: im.width * k,
                            height: im.height * k,
                            child: RawImage(image: im, fit: BoxFit.fill),
                          ),
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(painter: _MaskPainter()),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Text(
              'Geser untuk mengatur posisi, cubit untuk memperbesar.',
              textAlign: TextAlign.center,
              style: sv(13.5, c: const Color(0xD9FFFFFF)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _busy ? null : () => _save(side),
                  child: Text(_busy ? 'Menyimpan…' : 'Pakai foto ini'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MaskPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final r = Offset.zero & s;
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(r)
        ..addOval(r),
      Paint()..color = const Color(0xB314223F),
    );
    canvas.drawOval(
      r.deflate(1),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
