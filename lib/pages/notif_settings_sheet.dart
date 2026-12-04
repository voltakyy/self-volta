// Sheet setelan notifikasi: status & pintasan izin perangkat, nada dering
// (termasuk 6 nada bawaan, audio kustom dari HP, dan Ringtone Picker HP),
// getar, dan jadwal pengingat latihan.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/alarm_audio.dart';
import '../services/todo_notifications.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import '../widgets/custom_alarm_card.dart';
import '../widgets/permission_onboarding_sheet.dart';
import 'workout_reminder_sheet.dart';

Future<void> showNotifSettingsSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _NotifSettingsSheet(),
  );
}

class _NotifSettingsSheet extends StatefulWidget {
  const _NotifSettingsSheet();

  @override
  State<_NotifSettingsSheet> createState() => _NotifSettingsSheetState();
}

class _NotifSettingsSheetState extends State<_NotifSettingsSheet> {
  bool _picking = false;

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

  Future<void> _testAlarm() async {
    final ok = await TodoNotif.scheduleTest();
    if (!mounted) return;
    _toast(
      ok
          ? 'Alarm uji dijadwalkan 10 detik lagi — suara looping & layar penuh akan langsung muncul.'
          : 'Gagal menjadwalkan alarm — cek izin perangkat di atas.',
      error: !ok,
    );
  }

  Future<void> _pickSound(String key) async {
    final st = AppState.I;
    if (key == 'kustom' && !st.hasCustomAlarm) {
      await _pickCustomFileForNotif();
      return;
    }
    if (key == 'hp' && !st.hasCustomSystemNotif) {
      await _pickSystemRingtone();
      return;
    }
    if (st.notifSound == key) {
      await TodoNotif.showTest();
      return;
    }
    iosTapBuzz();
    await st.setNotifPrefs(sound: key);
    if (!mounted) return;
    setState(() {});
    await TodoNotif.showTest();
  }

  Future<void> _pickCustomFileForNotif() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final res = await AlarmAudio.pickCustomAudio();
      if (res == null) return;
      await AppState.I.setCustomAlarmAudio(
        res.name,
        uri: res.uri,
        activateForNotif: true,
      );
      if (!mounted) return;
      setState(() {});
      _toast('Audio "${res.name}" aktif untuk notifikasi & alarm!');
      await TodoNotif.showTest();
    } on PlatformException catch (e) {
      _toast(e.message ?? 'File audio tidak bisa dipakai.', error: true);
    } catch (_) {
      _toast('Tidak bisa membuka file audio.', error: true);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _pickSystemRingtone() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final res = await AlarmAudio.pickSystemNotif();
      if (res == null) return;
      await AppState.I.setSystemNotifAudio(res.name, res.uri);
      if (!mounted) return;
      setState(() {});
      _toast('Nada HP "${res.name}" dipilih!');
      await TodoNotif.showTest();
    } on PlatformException catch (e) {
      _toast(e.message ?? 'Gagal memilih nada dari HP.', error: true);
    } catch (_) {
      _toast('Tidak bisa membuka daftar nada HP.', error: true);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _pickPrayerSound(String key) async {
    final st = AppState.I;
    if (key == 'kustom' && !st.hasPrayerCustomSound) {
      await _pickPrayerCustomFile();
      return;
    }
    if (key == 'hp') {
      await _pickPrayerSystemRingtone();
      return;
    }
    if (st.prayerNotifSound == key) {
      await TodoNotif.showPrayerTest();
      return;
    }
    iosTapBuzz();
    await st.setPrayerNotifSound(key);
    if (!mounted) return;
    setState(() {});
    await TodoNotif.showPrayerTest();
  }

  Future<void> _pickPrayerCustomFile() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final res = await AlarmAudio.pickCustomAudio();
      if (res == null) return;
      await AppState.I.setPrayerCustomSound(res.name, res.uri);
      if (!mounted) return;
      setState(() {});
      _toast('Audio adzan/sholat "${res.name}" aktif!');
      await TodoNotif.showPrayerTest();
    } on PlatformException catch (e) {
      _toast(e.message ?? 'File audio tidak bisa dipakai.', error: true);
    } catch (_) {
      _toast('Tidak bisa membuka file audio.', error: true);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _pickPrayerSystemRingtone() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final res = await AlarmAudio.pickSystemNotif();
      if (res == null) return;
      await AppState.I.setPrayerCustomSound(
        res.name,
        res.uri,
        isSystem: true,
      );
      if (!mounted) return;
      setState(() {});
      _toast('Nada HP "${res.name}" aktif untuk sholat!');
      await TodoNotif.showPrayerTest();
    } on PlatformException catch (e) {
      _toast(e.message ?? 'Gagal memilih nada dari HP.', error: true);
    } catch (_) {
      _toast('Tidak bisa membuka daftar nada HP.', error: true);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = AppState.I;
    final builtInKeys = const [
      'sistem',
      'ding',
      'chime',
      'lembut',
      'kristal',
      'pagi',
      'tegas',
    ];
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        decoration: const BoxDecoration(
          color: Star.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.9,
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Star.sunken,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Star.star.withValues(alpha: .10),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.notifications_active_rounded,
                        size: 18,
                        color: Star.star,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Notifikasi & Alarm',
                            style: TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.3,
                              color: Star.ink,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Izin perangkat, nada kustom, getar, dan pengingat.',
                            style: TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 12,
                              color: Star.mut,
                            ),
                          ),
                        ],
                      ),
                    ),
                    InkWell(
                      onTap: () => Navigator.pop(context),
                      borderRadius: BorderRadius.circular(20),
                      child: const Padding(
                        padding: EdgeInsets.all(4),
                        child: Icon(
                          Icons.close_rounded,
                          size: 20,
                          color: Star.faint,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // ---- status & pintasan izin perangkat ----
                const DevicePermissionsShortcutCard(),
                const SizedBox(height: 18),

                // ---- nada notifikasi (termasuk custom dari perangkat!) ----
                const _SecLabel('Nada notifikasi & pengingat'),
                const SizedBox(height: 8),
                Container(
                  decoration: BoxDecoration(
                    color: Star.fill,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: [
                      for (var i = 0; i < builtInKeys.length; i++) ...[
                        if (i > 0)
                          const Padding(
                            padding: EdgeInsets.only(left: 46),
                            child: Divider(
                              height: 1,
                              thickness: 1,
                              color: Star.lineSoft,
                            ),
                          ),
                        _SoundRow(
                          key: Key('notif-sound-${builtInKeys[i]}'),
                          title: _soundTitle(builtInKeys[i]),
                          subtitle: _soundSub(builtInKeys[i]),
                          selected: st.notifSound == builtInKeys[i],
                          onTap: () => _pickSound(builtInKeys[i]),
                        ),
                      ],
                      const Padding(
                        padding: EdgeInsets.only(left: 46),
                        child: Divider(
                          height: 1,
                          thickness: 1,
                          color: Star.lineSoft,
                        ),
                      ),
                      _SoundRow(
                        key: const Key('notif-sound-hp'),
                        title: st.hasCustomSystemNotif
                            ? 'Nada HP: ${st.customNotifSystemName}'
                            : 'Pilih Nada dari HP',
                        subtitle: 'Ambil dari daftar nada notifikasi / dering bawaan HP',
                        selected: st.notifSound == 'hp',
                        onTap: () => _pickSound('hp'),
                        trailingAction: TextButton(
                          onPressed: _picking ? null : _pickSystemRingtone,
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: const Size(0, 30),
                          ),
                          child: const Text(
                            'Pilih',
                            style: TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Star.star,
                            ),
                          ),
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.only(left: 46),
                        child: Divider(
                          height: 1,
                          thickness: 1,
                          color: Star.lineSoft,
                        ),
                      ),
                      _SoundRow(
                        key: const Key('notif-sound-kustom'),
                        title: st.hasCustomAlarm
                            ? 'File Audio: ${st.customAlarmName}'
                            : 'Pilih File Audio Sendiri',
                        subtitle:
                            'MP3 / WAV / M4A dari perangkatmu untuk notifikasi & alarm',
                        selected: st.notifSound == 'kustom',
                        onTap: () => _pickSound('kustom'),
                        trailingAction: TextButton(
                          onPressed: _picking ? null : _pickCustomFileForNotif,
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: const Size(0, 30),
                          ),
                          child: const Text(
                            'Pilih',
                            style: TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Star.star,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 40,
                        child: OutlinedButton.icon(
                          onPressed: !TodoNotif.ready ? null : TodoNotif.showTest,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Star.star,
                            side: const BorderSide(color: Star.line, width: 1),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            textStyle: const TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          icon: const Icon(Icons.play_arrow_rounded, size: 18),
                          label: const Text('Tes notifikasi'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SizedBox(
                        height: 40,
                        child: OutlinedButton.icon(
                          onPressed: !TodoNotif.ready ? null : _testAlarm,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Star.star,
                            side: const BorderSide(color: Star.line, width: 1),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            textStyle: const TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          icon: const Icon(Icons.alarm_rounded, size: 18),
                          label: const Text('Tes alarm 10 dtk'),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const _SecLabel('Nada notifikasi sholat (terpisah dari To-Do)'),
                const SizedBox(height: 6),
                Container(
                  decoration: BoxDecoration(
                    color: Star.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Star.line, width: 1),
                  ),
                  child: Column(
                    children: [
                      _SoundRow(
                        title: 'Adzan Makkah (Maqam Rost)',
                        subtitle: 'Default · Masjidil Haram Makkah',
                        selected: st.prayerNotifSound == 'adzan_mekkah_rost',
                        onTap: () => _pickPrayerSound('adzan_mekkah_rost'),
                      ),
                      const Padding(
                        padding: EdgeInsets.only(left: 46),
                        child: Divider(
                          height: 1,
                          thickness: 1,
                          color: Star.lineSoft,
                        ),
                      ),
                      _SoundRow(
                        title: 'Adzan Madinah',
                        subtitle: 'Masjid Nabawi Madinah',
                        selected: st.prayerNotifSound == 'adzan_madinah',
                        onTap: () => _pickPrayerSound('adzan_madinah'),
                      ),
                      const Padding(
                        padding: EdgeInsets.only(left: 46),
                        child: Divider(
                          height: 1,
                          thickness: 1,
                          color: Star.lineSoft,
                        ),
                      ),
                      _SoundRow(
                        title: 'Adzan Mishary Rashid Alafasy',
                        subtitle: 'Kuwait · Lantunan merdu & syahdu',
                        selected: st.prayerNotifSound == 'adzan_alafasy',
                        onTap: () => _pickPrayerSound('adzan_alafasy'),
                      ),
                      const Padding(
                        padding: EdgeInsets.only(left: 46),
                        child: Divider(
                          height: 1,
                          thickness: 1,
                          color: Star.lineSoft,
                        ),
                      ),
                      _SoundRow(
                        title: 'Adzan Muhammad Thaha Al-Junayd',
                        subtitle: 'Suara jernih & lembut',
                        selected: st.prayerNotifSound == 'adzan_thaha',
                        onTap: () => _pickPrayerSound('adzan_thaha'),
                      ),
                      const Padding(
                        padding: EdgeInsets.only(left: 46),
                        child: Divider(
                          height: 1,
                          thickness: 1,
                          color: Star.lineSoft,
                        ),
                      ),
                      _SoundRow(
                        title: 'Adzan Masjidil Aqsa',
                        subtitle: 'Palestina · Khas Baitul Maqdis',
                        selected: st.prayerNotifSound == 'adzan_alaqsa',
                        onTap: () => _pickPrayerSound('adzan_alaqsa'),
                      ),
                      const Padding(
                        padding: EdgeInsets.only(left: 46),
                        child: Divider(
                          height: 1,
                          thickness: 1,
                          color: Star.lineSoft,
                        ),
                      ),
                      _SoundRow(
                        title: 'Nada Sistem',
                        subtitle: 'Ikut nada notifikasi bawaan HP',
                        selected: st.prayerNotifSound == 'sistem',
                        onTap: () => _pickPrayerSound('sistem'),
                      ),
                      const Padding(
                        padding: EdgeInsets.only(left: 46),
                        child: Divider(
                          height: 1,
                          thickness: 1,
                          color: Star.lineSoft,
                        ),
                      ),
                      _SoundRow(
                        title: st.prayerNotifSound == 'kustom' &&
                                st.hasPrayerCustomSound
                            ? 'Audio Adzan: ${st.prayerNotifCustomName}'
                            : 'Pilih Audio Adzan / Kustom',
                        subtitle:
                            'MP3 / WAV / M4A khusus notifikasi sholat & H-10',
                        selected: st.prayerNotifSound == 'kustom',
                        onTap: () => _pickPrayerSound('kustom'),
                        trailingAction: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (st.hasPrayerCustomSound &&
                                st.prayerNotifSound == 'kustom')
                              TextButton(
                                onPressed: () async {
                                  await AppState.I.clearPrayerCustomSound();
                                  if (mounted) setState(() {});
                                },
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                  ),
                                  minimumSize: const Size(0, 30),
                                ),
                                child: const Text(
                                  'Hapus',
                                  style: TextStyle(
                                    fontFamily: 'Manrope',
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: Star.error,
                                  ),
                                ),
                              ),
                            TextButton(
                              onPressed:
                                  _picking ? null : _pickPrayerCustomFile,
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                                minimumSize: const Size(0, 30),
                              ),
                              child: const Text(
                                'Pilih',
                                style: TextStyle(
                                  fontFamily: 'Manrope',
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: Star.star,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.only(left: 46),
                        child: Divider(
                          height: 1,
                          thickness: 1,
                          color: Star.lineSoft,
                        ),
                      ),
                      _SoundRow(
                        title: st.prayerNotifSound == 'hp' &&
                                st.hasPrayerCustomSound
                            ? 'Nada HP: ${st.prayerNotifCustomName}'
                            : 'Pilih Nada HP untuk Sholat',
                        subtitle: 'Nada dering / notifikasi bawaan HP',
                        selected: st.prayerNotifSound == 'hp',
                        onTap: () => _pickPrayerSound('hp'),
                        trailingAction: TextButton(
                          onPressed:
                              _picking ? null : _pickPrayerSystemRingtone,
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: const Size(0, 30),
                          ),
                          child: const Text(
                            'Pilih',
                            style: TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Star.star,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  height: 40,
                  child: OutlinedButton.icon(
                    onPressed: !TodoNotif.ready ? null : TodoNotif.showPrayerTest,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Star.star,
                      side: const BorderSide(color: Star.line, width: 1),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      textStyle: const TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    icon: const Icon(Icons.mosque_rounded, size: 17),
                    label: const Text('Tes notif sholat (H-10 & tepat waktu aktif)'),
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Tes alarm 10 dtk menjalankan mesin alarm penuh asli (suara looping + layar penuh otomatis).',
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 11,
                    height: 1.4,
                    color: Star.mut,
                  ),
                ),
                const SizedBox(height: 18),

                // ---- nada audio kustom dari file HP ----
                const _SecLabel('Audio kustom dari perangkat (Notifikasi & Alarm)'),
                const SizedBox(height: 8),
                const CustomAlarmCard(dense: true, activateNotifOnPick: true),
                const SizedBox(height: 18),

                // ---- getar ----
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 4, 6, 4),
                  decoration: BoxDecoration(
                    color: Star.fill,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Getar',
                              style: TextStyle(
                                fontFamily: 'Manrope',
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: Star.ink,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Ikut pola getar bawaan ponsel & getar alarm penuh.',
                              style: TextStyle(
                                fontFamily: 'Manrope',
                                fontSize: 11.5,
                                color: Star.mut,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch.adaptive(
                        value: st.notifVibrate,
                        activeThumbColor: Star.onAccent,
                        activeTrackColor: Star.star,
                        onChanged: (v) async {
                          await AppState.I.setNotifPrefs(vibrate: v);
                          if (mounted) setState(() {});
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // ---- jadwal pengingat latihan ----
                const _SecLabel('Pengingat latihan'),
                const SizedBox(height: 8),
                InkWell(
                  onTap: () => showWorkoutReminderSheet(context),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                    decoration: BoxDecoration(
                      color: Star.fill,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.fitness_center_rounded,
                          size: 18,
                          color: Star.star,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                st.workoutReminderOn
                                    ? '${st.workoutReminderDaysLabel} · ${st.workoutReminderTimeLabel}'
                                    : 'Nonaktif',
                                style: const TextStyle(
                                  fontFamily: 'Manrope',
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: Star.ink,
                                ),
                              ),
                              const SizedBox(height: 2),
                              const Text(
                                'Ubah hari & jam pengingat latihan.',
                                style: TextStyle(
                                  fontFamily: 'Manrope',
                                  fontSize: 11.5,
                                  color: Star.mut,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: Star.faint,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Pengingat To-Do otomatis aktif saat tugas diberi jam. '
                  'Setiap tugas bisa memakai nada khusus atau alarm penuh.',
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 11,
                    height: 1.4,
                    color: Star.faint,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _soundTitle(String key) => switch (key) {
    'ding' => 'Ding',
    'chime' => 'Chime',
    'lembut' => 'Lembut',
    'kristal' => 'Kristal',
    'pagi' => 'Pagi cerah',
    'tegas' => 'Tegas',
    _ => 'Nada sistem',
  };

  static String _soundSub(String key) => switch (key) {
    'ding' => 'Bel tunggal pendek, tegas',
    'chime' => 'Dua nada naik, seperti pesan masuk',
    'lembut' => 'Nada rendah hangat untuk malam',
    'kristal' => 'Arpeggio bening empat nada',
    'pagi' => 'Nada bangun pagi yang segar',
    'tegas' => 'Ketukan ganda jelas untuk tugas penting',
    _ => 'Bawaan HP — default sebelum diubah',
  };
}

class _SecLabel extends StatelessWidget {
  final String text;
  const _SecLabel(this.text);

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      fontFamily: 'Manrope',
      fontSize: 12,
      fontWeight: FontWeight.w600,
      color: Star.mut,
    ),
  );
}

class _SoundRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;
  final Widget? trailingAction;

  const _SoundRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
    this.trailingAction,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              size: 20,
              color: selected ? Star.star : Star.faint,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: Star.ink,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 11,
                      color: Star.mut,
                    ),
                  ),
                ],
              ),
            ),
            ?trailingAction,
            if (selected)
              const Icon(Icons.graphic_eq_rounded, size: 18, color: Star.star),
          ],
        ),
      ),
    );
  }
}
