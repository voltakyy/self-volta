// Ambil foto dari galeri lalu atur potongannya. Dipakai foto profil (bulat)
// dan banner (persegi panjang, ukurannya sama dengan banner yang tampil).

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:image/image.dart' as codec;

import '../ui_kit.dart';

/// Dibuka lewat variabel supaya tes bisa mengganti galeri.
@visibleForTesting
Future<Uint8List?> Function() pickImageBytes = _pickFromGallery;

Future<Uint8List?> _pickFromGallery() async {
  final file = await FilePicker.pickFile(
    dialogTitle: 'Pilih foto',
    type: FileType.image,
  );
  return file?.readAsBytes();
}

/// Null bila dibatalkan atau gagal (pesannya sudah ditampilkan).
/// [round] menghasilkan PNG untuk foto bulat; selain itu JPEG.
Future<Uint8List?> pickAndCrop(
  BuildContext context, {
  required String title,
  required int outWidth,
  double aspect = 1,
  bool round = false,
}) async {
  Uint8List? bytes;
  try {
    bytes = await pickImageBytes();
  } catch (_) {
    if (context.mounted) svToast(context, 'Galeri tidak bisa dibuka.');
    return null;
  }
  if (bytes == null || !context.mounted) return null;
  ui.Image image;
  try {
    // Dikecilkan saat dibaca supaya foto kamera besar tidak memenuhi memori.
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final desc = await ui.ImageDescriptor.encoded(buffer);
    final landscape = desc.width >= desc.height;
    final c = await desc.instantiateCodec(
      targetHeight: landscape ? desc.height.clamp(1, 1280) : null,
      targetWidth: landscape ? null : desc.width.clamp(1, 1280),
    );
    image = (await c.getNextFrame()).image;
  } catch (_) {
    if (context.mounted) {
      svToast(context, 'File itu bukan foto yang bisa dibaca.');
    }
    return null;
  }
  if (!context.mounted) return null;
  return Navigator.of(context, rootNavigator: true).push<Uint8List>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _CropPage(
        image: image,
        title: title,
        aspect: aspect,
        round: round,
        outWidth: outWidth,
      ),
    ),
  );
}

Uint8List _toJpg((int, int, Uint8List) a) => codec.encodeJpg(
  codec.Image.fromBytes(
    width: a.$1,
    height: a.$2,
    bytes: a.$3.buffer,
    numChannels: 4,
  ),
  quality: 84,
);

class _CropPage extends StatefulWidget {
  final ui.Image image;
  final String title;
  final double aspect;
  final bool round;
  final int outWidth;
  const _CropPage({
    required this.image,
    required this.title,
    required this.aspect,
    required this.round,
    required this.outWidth,
  });

  @override
  State<_CropPage> createState() => _CropPageState();
}

class _CropPageState extends State<_CropPage> {
  final _key = GlobalKey();
  final _view = TransformationController();
  bool _busy = false, _centered = false;

  @override
  void dispose() {
    _view.dispose();
    super.dispose();
  }

  Future<void> _save(double width) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final box =
          _key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await box.toImage(pixelRatio: widget.outWidth / width);
      final data = (await img.toByteData(
        format: widget.round
            ? ui.ImageByteFormat.png
            : ui.ImageByteFormat.rawRgba,
      ))!.buffer.asUint8List();
      final out = widget.round
          ? data
          : await compute(_toJpg, (img.width, img.height, data));
      img.dispose();
      if (mounted) Navigator.pop(context, out);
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
    final w = widget.round
        ? (size.shortestSide - 48).clamp(200.0, 380.0)
        : (size.shortestSide - 32).clamp(200.0, 560.0);
    final h = w / widget.aspect;
    final im = widget.image;
    final k = math.max(w / im.width, h / im.height);
    if (!_centered) {
      _centered = true;
      _view.value = Matrix4.translationValues(
        (w - im.width * k) / 2,
        (h - im.height * k) / 2,
        0,
      );
    }
    return Scaffold(
      backgroundColor: const Color(0xFF13223F),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          widget.title,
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
                      child: SizedBox(
                        width: w,
                        height: h,
                        child: InteractiveViewer(
                          transformationController: _view,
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
                        child: CustomPaint(painter: _MaskPainter(widget.round)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                'Geser untuk mengatur posisi, cubit untuk memperbesar.',
                textAlign: TextAlign.center,
                style: sv(14, c: const Color(0xD9FFFFFF)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const Key('potong-simpan'),
                  onPressed: _busy ? null : () => _save(w),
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
  final bool round;
  const _MaskPainter(this.round);

  @override
  void paint(Canvas canvas, Size s) {
    final r = Offset.zero & s;
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = Colors.white;
    if (!round) {
      canvas.drawRect(r.deflate(1), pen);
      return;
    }
    canvas
      ..drawPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(r)
          ..addOval(r),
        Paint()..color = const Color(0xB313223F),
      )
      ..drawOval(r.deflate(1), pen);
  }

  @override
  bool shouldRepaint(_MaskPainter old) => old.round != round;
}
