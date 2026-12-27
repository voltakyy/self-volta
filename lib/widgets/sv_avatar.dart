// Foto profil bulat. Tanpa foto, memakai logo aplikasi yang sama dengan ikon
// di layar utama HP.

import 'package:flutter/material.dart';

import '../store.dart';
import '../ui_kit.dart';
import '../widgets.dart';
import 'photo_crop.dart';

class SvAvatar extends StatelessWidget {
  final double size;

  /// Cincin luar; dipakai di halaman Profil.
  final Color? ring;
  const SvAvatar({super.key, this.size = 44, this.ring});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AppState.I,
    builder: (context, _) {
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
    },
  );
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
  if (pick != 'galeri' || !context.mounted) return;
  final png = await pickAndCrop(
    context,
    title: 'Atur foto profil',
    outWidth: 384,
    round: true,
  );
  if (png == null) return;
  final ok = await AppState.I.setAvatar(png);
  if (context.mounted) {
    svToast(context, ok ? 'Foto profil diganti' : 'Foto tidak tersimpan.');
  }
}
