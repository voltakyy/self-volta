// Setelan pengingat sholat: dibuka dari lonceng di kartu waktu sholat.
//
// Hanya ada dua pengingat, masing-masing dengan nadanya sendiri:
//   1. saat waktu sholat masuk (default adzan)
//   2. 10 menit sebelumnya (default nada pendek; adzan tidak ditawarkan)

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/alarm_audio.dart';
import '../services/todo_notifications.dart';
import '../store.dart';
import '../theme.dart';
import '../ui_kit.dart';
import '../widgets.dart';

Future<void> showPrayerNotifSheet(BuildContext context) =>
    showSvSheet<void>(context, (_) => const _PrayerNotifSheet());

typedef _Tone = ({String key, String title, String sub});

const _adzanTones = <_Tone>[
  (key: 'adzan_mekkah_rost', title: 'Adzan Makkah', sub: 'Masjidil Haram, maqam Rost'),
  (key: 'adzan_madinah', title: 'Adzan Madinah', sub: 'Masjid Nabawi'),
  (key: 'adzan_alafasy', title: 'Mishary Rashid Alafasy', sub: 'Kuwait'),
  (key: 'adzan_thaha', title: 'Muhammad Thaha Al-Junayd', sub: 'Suara jernih dan lembut'),
  (key: 'adzan_alaqsa', title: 'Adzan Masjidil Aqsa', sub: 'Palestina'),
  (key: 'sistem', title: 'Nada notifikasi HP', sub: 'Ikut setelan perangkat'),
];

const _shortTones = <_Tone>[
  (key: 'chime', title: 'Chime', sub: 'Dua nada naik'),
  (key: 'lembut', title: 'Lembut', sub: 'Nada rendah, cocok untuk malam'),
  (key: 'kristal', title: 'Kristal', sub: 'Empat nada bening'),
  (key: 'pagi', title: 'Pagi cerah', sub: 'Nada segar'),
  (key: 'ding', title: 'Ding', sub: 'Bel tunggal pendek'),
  (key: 'tegas', title: 'Tegas', sub: 'Ketukan ganda'),
  (key: 'sistem', title: 'Nada notifikasi HP', sub: 'Ikut setelan perangkat'),
];

class _PrayerNotifSheet extends StatefulWidget {
  const _PrayerNotifSheet();
  @override
  State<_PrayerNotifSheet> createState() => _PrayerNotifSheetState();
}

class _PrayerNotifSheetState extends State<_PrayerNotifSheet> {
  /// Bagian yang daftar nadanya terbuka: null = keduanya tertutup.
  bool? _openBefore;
  bool _picking = false;
  String? _playing;

  @override
  void dispose() {
    AlarmAudio.stopPreview();
    super.dispose();
  }

  Future<void> _pickFile({required bool before, required bool system}) async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final res = system
          ? await AlarmAudio.pickSystemNotif()
          : await AlarmAudio.pickCustomAudio(slot: before ? 'h10' : 'sholat');
      if (res == null) return;
      await AppState.I.setPrayerCustomSound(
        res.name,
        res.uri,
        before: before,
        isSystem: system,
      );
      if (mounted) svToast(context, 'Nada diganti ke "${res.name}"');
    } on PlatformException catch (e) {
      if (mounted) svToast(context, e.message ?? 'File audio tidak bisa dipakai.');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _preview(String key, {required bool before}) async {
    final id = '$before-$key';
    if (_playing == id) {
      setState(() => _playing = null);
      await AlarmAudio.stopPreview();
      return;
    }
    setState(() => _playing = id);
    final st = AppState.I;
    final raw = TodoNotif.rawToneOf(key);
    if (raw != null) {
      await AlarmAudio.previewRaw(raw);
    } else if (key == 'kustom' || key == 'hp') {
      await AlarmAudio.previewCustom(
        uri: before ? st.prayerPreCustomUri : st.prayerNotifCustomUri,
      );
    } else {
      await TodoNotif.showPrayerTest(before: before);
    }
    if (mounted && _playing == id) setState(() => _playing = null);
  }

  String _label(String key, {required bool before}) {
    for (final t in before ? _shortTones : _adzanTones) {
      if (t.key == key) return t.title;
    }
    return AppState.I.prayerCustomNameOf(before: before);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AppState.I,
    builder: (context, _) => SheetFrame(
      title: 'Pengingat sholat',
      subtitle: 'Berlaku untuk lima waktu, setiap hari.',
      children: [
        _section(
          before: false,
          title: 'Waktu sholat',
          desc: 'Berbunyi tepat saat waktu sholat masuk.',
          icon: Icons.mosque_rounded,
        ),
        const SizedBox(height: 12),
        _section(
          before: true,
          title: '10 menit sebelumnya',
          desc: 'Nada pendek untuk bersiap, bukan adzan.',
          icon: Icons.notifications_active_rounded,
        ),
      ],
    ),
  );

  Widget _section({
    required bool before,
    required String title,
    required String desc,
    required IconData icon,
  }) {
    final st = AppState.I;
    final on = st.prayerToneOn(before: before);
    final current = st.prayerSoundOf(before: before);
    final open = on && _openBefore == before;
    final custom = st.prayerCustomNameOf(before: before);
    final tones = before ? _shortTones : _adzanTones;
    return Panel(
      padding: EdgeInsets.zero,
      color: Star.fill,
      radius: 18,
      border: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 10, 12),
            child: Row(
              children: [
                Icon(icon, size: 22, color: on ? Star.star : Star.faint),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: sv(15.5, w: FontWeight.w800, h: 1.25)),
                      const SizedBox(height: 2),
                      Text(desc, style: sv(12.5, c: Star.mut, h: 1.35)),
                    ],
                  ),
                ),
                Switch(
                  key: Key(before ? 'prayer-on-before' : 'prayer-on-time'),
                  value: on,
                  onChanged: (v) {
                    iosTapBuzz();
                    st.setPrayerToneOn(v, before: before);
                  },
                ),
              ],
            ),
          ),
          if (on) ...[
            const Divider(height: 1, indent: 16),
            InkWell(
              key: Key(before ? 'prayer-tone-before' : 'prayer-tone-time'),
              onTap: () {
                iosTapBuzz();
                setState(() => _openBefore = open ? null : before);
              },
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 14, 12),
                child: Row(
                  children: [
                    Text('Nada', style: sv(13.5, c: Star.mut)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _label(current, before: before),
                        textAlign: TextAlign.right,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: sv(13.5, w: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      open
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      size: 20,
                      color: Star.mut,
                    ),
                  ],
                ),
              ),
            ),
            if (open) ...[
              for (final t in tones)
                _toneRow(t, current == t.key, before: before),
              if (custom.isNotEmpty && (current == 'kustom' || current == 'hp'))
                _toneRow(
                  (
                    key: current,
                    title: custom,
                    sub: current == 'hp' ? 'Nada bawaan HP' : 'File dari HP-mu',
                  ),
                  true,
                  before: before,
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: _srcBtn(
                        Icons.folder_open_rounded,
                        'File audio',
                        () => _pickFile(before: before, system: false),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _srcBtn(
                        Icons.library_music_outlined,
                        'Nada HP',
                        () => _pickFile(before: before, system: true),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
                child: TextButton.icon(
                  onPressed: TodoNotif.ready
                      ? () => TodoNotif.showPrayerTest(before: before)
                      : null,
                  icon: const Icon(Icons.play_circle_outline_rounded, size: 18),
                  label: Text(
                    'Coba kirim notifikasi',
                    style: const TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _srcBtn(IconData icon, String label, VoidCallback onTap) =>
      OutlinedButton.icon(
        onPressed: _picking ? null : onTap,
        style: OutlinedButton.styleFrom(
          backgroundColor: Star.surface,
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 8),
        ),
        icon: Icon(icon, size: 17),
        label: FittedBox(
          child: Text(label, style: sv(13, w: FontWeight.w700)),
        ),
      );

  Widget _toneRow(_Tone t, bool selected, {required bool before}) {
    final playing = _playing == '$before-${t.key}';
    return InkWell(
      onTap: () {
        iosTapBuzz();
        if (t.key != 'kustom' && t.key != 'hp') {
          AppState.I.setPrayerSound(t.key, before: before);
        }
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 6, 4),
        child: Row(
          children: [
            Icon(
              selected ? Icons.check_circle_rounded : Icons.circle_outlined,
              size: 20,
              color: selected ? Star.star : Star.overlay,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: sv(
                      14,
                      w: selected ? FontWeight.w800 : FontWeight.w600,
                      h: 1.3,
                    ),
                  ),
                  Text(t.sub, style: sv(12, c: Star.mut, h: 1.3)),
                ],
              ),
            ),
            IconButton(
              tooltip: playing ? 'Hentikan contoh' : 'Dengar ${t.title}',
              onPressed: () => _preview(t.key, before: before),
              icon: Icon(
                playing ? Icons.stop_rounded : Icons.play_arrow_rounded,
                size: 22,
                color: Star.star,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
