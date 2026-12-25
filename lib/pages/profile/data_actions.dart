// Cadangkan, pulihkan, dan hapus semua data. Dipanggil dari halaman Profil.

import 'package:flutter/material.dart';

import '../../services/backup_service.dart';
import '../../store.dart';
import '../../theme.dart';
import '../../widgets.dart';

Future<void> exportBackup(BuildContext context) async {
  iosTapBuzz();
  final messenger = ScaffoldMessenger.of(context);
  try {
    // Pastikan tulisan yang masih ditunda (debounce) sudah ke disk.
    await AppState.I.flushNow();
    final uri = await BackupService.exportToFile(AppState.I.exportJson());
    if (uri == null) return; // pengguna membatalkan dialog
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Cadangan tersimpan. Simpan file itu di tempat aman.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  } catch (e) {
    debugPrint('[Profil] ekspor gagal: $e');
    messenger.showSnackBar(
      SnackBar(
        content: Text('Gagal ekspor: $e'),
        behavior: SnackBarBehavior.floating,
        backgroundColor: Star.error,
      ),
    );
  }
}

Future<void> importBackup(BuildContext context) async {
  iosTapBuzz();
  final messenger = ScaffoldMessenger.of(context);
  final Map<String, dynamic> data;
  try {
    final text = await BackupService.pickJsonText();
    if (text == null) return; // pengguna membatalkan dialog
    data = BackupService.validate(text);
  } on FormatException catch (e) {
    messenger.showSnackBar(
      SnackBar(
        content: Text('File ditolak: ${e.message}'),
        behavior: SnackBarBehavior.floating,
        backgroundColor: Star.error,
      ),
    );
    return;
  } catch (e) {
    debugPrint('[Profil] impor tidak bisa dibaca: $e');
    messenger.showSnackBar(
      SnackBar(
        content: Text('Gagal membaca file: $e'),
        behavior: SnackBarBehavior.floating,
        backgroundColor: Star.error,
      ),
    );
    return;
  }
  if (!context.mounted) return;

  final summary = BackupService.summarize(data);
  // 0 = batal, 1 = gabung, 2 = timpa
  final mode = await showDialog<int>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Row(
        children: [
          Icon(Icons.restore_rounded, color: Star.star, size: 24),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Pulihkan dari file ini?',
              style: TextStyle(
                fontFamily: 'Manrope',
                fontWeight: FontWeight.w700,
                fontSize: 16,
              ),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              summary.description,
              style: const TextStyle(
                fontFamily: 'Manrope',
                fontSize: 12.5,
                height: 1.45,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 14),
            _restoreModeNote(
              Icons.merge_type_rounded,
              'Gabung',
              'Transaksi, to-do, catatan makan, dan tabungan ditambahkan '
                  'tanpa duplikat. XP, streak, budget, pemasukan, dan profil '
                  'tetap memakai data yang sekarang — tidak dijumlah.',
            ),
            const SizedBox(height: 10),
            _restoreModeNote(
              Icons.swap_horiz_rounded,
              'Timpa',
              'Seluruh data sekarang diganti isi file. Pakai saat pindah HP '
                  'atau setelah install ulang.',
            ),
            const SizedBox(height: 14),
            const Text(
              'Data sekarang otomatis disalin ke cadangan internal '
              '(sv_v1_bak) sebelum proses, jadi masih bisa dikembalikan.',
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 11.5,
                height: 1.4,
                color: Star.mut,
              ),
            ),
          ],
        ),
      ),
      actionsOverflowButtonSpacing: 4,
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, 0),
          child: const Text(
            'Batal',
            style: TextStyle(color: Star.mut, fontWeight: FontWeight.w700),
          ),
        ),
        OutlinedButton(
          onPressed: () => Navigator.pop(ctx, 1),
          style: OutlinedButton.styleFrom(
            foregroundColor: Star.star,
            side: const BorderSide(color: Star.star),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: const Text(
            'Gabung',
            style: TextStyle(
              fontFamily: 'Manrope',
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, 2),
          style: FilledButton.styleFrom(
            backgroundColor: Star.star,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: const Text(
            'Timpa',
            style: TextStyle(
              fontFamily: 'Manrope',
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
  if (mode == null || mode == 0) return;

  try {
    if (mode == 1) {
      await AppState.I.mergeJson(data);
      messenger.showSnackBar(
        SnackBar(
          content: Text('Data digabung: ${summary.description}'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: Star.success,
        ),
      );
    } else {
      await AppState.I.importJson(data);
      messenger.showSnackBar(
        SnackBar(
          content: Text('Data dipulihkan: ${summary.description}'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: Star.success,
        ),
      );
    }
  } catch (e) {
    debugPrint('[Profil] impor gagal: $e');
    messenger.showSnackBar(
      SnackBar(
        content: Text('Impor gagal, data lama tetap utuh. ($e)'),
        behavior: SnackBarBehavior.floating,
        backgroundColor: Star.error,
      ),
    );
  }
}

/// Satu baris penjelasan mode pemulihan di dialog impor.
Widget _restoreModeNote(IconData icon, String title, String body) {
  return Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 18, color: Star.star),
      const SizedBox(width: 8),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontFamily: 'Manrope',
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              body,
              style: const TextStyle(
                fontFamily: 'Manrope',
                fontSize: 11.5,
                height: 1.4,
                color: Star.mut,
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

void confirmResetAll(BuildContext context) {
  iosTapBuzz();
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: Star.error, size: 24),
          SizedBox(width: 8),
          Text(
            'Reset Total Program?',
            style: TextStyle(
              fontFamily: 'Manrope',
              fontWeight: FontWeight.w700,
              fontSize: 16,
            ),
          ),
        ],
      ),
      content: const Text(
        'Tindakan ini akan mengembalikan level, XP, riwayat centang makan/workout, dan catatan keuangan ke kondisi awal (Fresh Start).\n\nApakah Anda yakin ingin memulai ulang program dari nol?',
        style: TextStyle(fontFamily: 'Manrope', fontSize: 12.5, height: 1.45),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text(
            'Batal',
            style: TextStyle(color: Star.mut, fontWeight: FontWeight.w700),
          ),
        ),
        FilledButton(
          onPressed: () async {
            triumphBuzz();
            Navigator.pop(ctx);
            await AppState.I.resetAllData();
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Seluruh data program dan XP telah berhasil direset ke awal.',
                  ),
                  backgroundColor: Star.error,
                  behavior: SnackBarBehavior.floating,
                ),
              );
            }
          },
          style: FilledButton.styleFrom(
            backgroundColor: Star.error,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: const Text(
            'Ya, Reset Total',
            style: TextStyle(
              fontFamily: 'Manrope',
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
}

