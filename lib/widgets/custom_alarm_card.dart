// Kartu nada audio kustom: pilih file audio milik user dari HP, dengar
// contoh, dan hapus. File disalin ke penyimpanan app (untuk alarm looping)
// sekaligus diekspor ke MediaStore/FileProvider agar bisa dipakai juga oleh
// notifikasi biasa!

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/alarm_audio.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

class CustomAlarmCard extends StatefulWidget {
  /// Tampilkan versi lebih rapat (dipakai di sheet yang sudah panjang).
  final bool dense;

  /// Bila true, memilih file audio langsung mengaktifkannya juga sebagai
  /// nada notifikasi biasa (bukan hanya alarm penuh).
  final bool activateNotifOnPick;

  const CustomAlarmCard({
    super.key,
    this.dense = false,
    this.activateNotifOnPick = true,
  });

  @override
  State<CustomAlarmCard> createState() => _CustomAlarmCardState();
}

class _CustomAlarmCardState extends State<CustomAlarmCard> {
  bool _busy = false;

  void _toast(String copy, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(copy),
          behavior: SnackBarBehavior.floating,
          backgroundColor: error ? Star.error : Star.star,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
  }

  Future<void> _pick() async {
    if (_busy) return;
    iosTapBuzz();
    setState(() => _busy = true);
    try {
      final res = await AlarmAudio.pickCustomAudio();
      if (res == null) return;
      await AppState.I.setCustomAlarmAudio(
        res.name,
        uri: res.uri,
        activateForNotif: widget.activateNotifOnPick,
      );
      if (!mounted) return;
      _toast(
        widget.activateNotifOnPick
            ? 'Nada kustom aktif untuk Notifikasi & Alarm: ${res.name}'
            : 'Nada alarm disimpan: ${res.name}',
      );
    } on PlatformException catch (e) {
      if (!mounted) return;
      _toast(e.message ?? 'File audio tidak bisa dipakai.', error: true);
    } catch (_) {
      if (!mounted) return;
      _toast('Tidak bisa membuka file audio.', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    iosTapBuzz();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Star.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Hapus audio kustom?',
          style: TextStyle(
            fontFamily: 'Manrope',
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: Star.ink,
          ),
        ),
        content: const Text(
          'Alarm & notifikasi kustom akan kembali memakai nada bawaan HP.',
          style: TextStyle(
            fontFamily: 'Manrope',
            fontSize: 12.5,
            height: 1.45,
            color: Star.mut,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'Batal',
              style: TextStyle(
                fontFamily: 'Manrope',
                fontWeight: FontWeight.w600,
                color: Star.mut,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Hapus',
              style: TextStyle(
                fontFamily: 'Manrope',
                fontWeight: FontWeight.w700,
                color: Star.error,
              ),
            ),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await AppState.I.clearCustomAlarm();
    _toast('Audio kustom dihapus.');
  }

  void _preview() {
    iosTapBuzz();
    AlarmAudio.previewCustom(uri: AppState.I.notifCustomUri);
    _toast('Memutar contoh audio kustom ±6 detik.');
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppState.I,
      builder: (context, _) {
        final st = AppState.I;
        final has = st.hasCustomAlarm;
        final name = st.customAlarmName.trim();
        return Container(
          padding: EdgeInsets.fromLTRB(12, widget.dense ? 10 : 12, 8, 12),
          decoration: BoxDecoration(
            color: Star.fill,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Star.lineSoft),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: widget.dense ? 32 : 36,
                    height: widget.dense ? 32 : 36,
                    decoration: BoxDecoration(
                      color: Star.star.withValues(alpha: .12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      has
                          ? Icons.audio_file_rounded
                          : Icons.library_music_outlined,
                      size: widget.dense ? 17 : 19,
                      color: Star.star,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          has ? name : 'Belum ada audio dari HP',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Manrope',
                            fontSize: widget.dense ? 12.5 : 13,
                            fontWeight: FontWeight.w700,
                            color: Star.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          has
                              ? 'Siap dipakai untuk Alarm Penuh & Notifikasi'
                              : 'MP3, WAV, M4A, OGG dari perangkatmu · maks 25 MB',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Manrope',
                            fontSize: 10.5,
                            color: Star.mut,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (has) ...[
                    IconButton(
                      key: const Key('custom-alarm-play'),
                      onPressed: _preview,
                      tooltip: 'Dengar nada kustom',
                      iconSize: 19,
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(
                        minWidth: 34,
                        minHeight: 34,
                      ),
                      padding: EdgeInsets.zero,
                      color: Star.success,
                      icon: const Icon(Icons.play_arrow_rounded),
                    ),
                    IconButton(
                      key: const Key('custom-alarm-delete'),
                      onPressed: _delete,
                      tooltip: 'Hapus nada kustom',
                      iconSize: 18,
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(
                        minWidth: 34,
                        minHeight: 34,
                      ),
                      padding: EdgeInsets.zero,
                      color: Star.error,
                      icon: const Icon(Icons.delete_outline_rounded),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  key: const Key('custom-alarm-pick'),
                  onPressed: _busy ? null : _pick,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Star.star,
                    side: const BorderSide(color: Star.line),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                    textStyle: const TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  icon: _busy
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Star.star,
                          ),
                        )
                      : const Icon(Icons.folder_open_rounded, size: 17),
                  label: Text(
                    has ? 'Ganti audio dari HP' : 'Pilih audio dari HP',
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
