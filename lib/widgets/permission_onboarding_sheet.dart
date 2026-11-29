// Panduan & pintasan izin perangkat agar notifikasi, alarm presisi,
// dan alarm layar penuh (lockscreen + layar menyala) bekerja penuh.

import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../services/alarm_audio.dart';
import '../services/todo_notifications.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';

class _PermItem {
  final String key;
  final String title;
  final String subtitle;
  final IconData icon;
  final bool granted;
  final Future<void> Function() openAction;

  const _PermItem({
    required this.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.granted,
    required this.openAction,
  });
}

Future<List<_PermItem>> _buildPermItems(DevicePermissionStatus s) async {
  return [
    _PermItem(
      key: 'notifications',
      title: 'Izin Notifikasi',
      subtitle: 'Menampilkan pengingat tugas & status alarm berbunyi.',
      icon: Icons.notifications_active_rounded,
      granted: s.notifications,
      openAction: () async {
        final ok = await TodoNotif.requestPermission();
        if (!ok) {
          await AlarmAudio.openAppSettings();
        }
      },
    ),
    _PermItem(
      key: 'exactAlarm',
      title: 'Alarm & Pengingat Presisi',
      subtitle: 'Menjamin alarm bangun pagi tepat waktu tanpa tertunda sistem.',
      icon: Icons.alarm_on_rounded,
      granted: s.exactAlarm,
      openAction: AlarmAudio.openExactAlarmSettings,
    ),
    _PermItem(
      key: 'fullScreen',
      title: 'Tampil Layar Penuh Saat Terkunci',
      subtitle: 'Membuka layar alarm penuh otomatis ketika HP dalam keadaan terkunci.',
      icon: Icons.screen_lock_portrait_rounded,
      granted: s.fullScreen,
      openAction: AlarmAudio.openFullScreenSettings,
    ),
    _PermItem(
      key: 'overlay',
      title: 'Tampil di Atas Aplikasi Lain',
      subtitle: 'Memunculkan alarm penuh otomatis walau layar HP sedang menyala.',
      icon: Icons.layers_rounded,
      granted: s.overlay,
      openAction: AlarmAudio.openOverlaySettings,
    ),
    _PermItem(
      key: 'battery',
      title: 'Bebas Pembatasan Baterai',
      subtitle: 'Mencegah sistem HP mematikan alarm di latar belakang saat malam.',
      icon: Icons.battery_charging_full_rounded,
      granted: s.battery,
      openAction: AlarmAudio.openBatterySettings,
    ),
  ];
}

/// Tampilkan modal persetujuan izin perangkat otomatis saat aplikasi dibuka
/// bila ada izin alarm/notifikasi penting yang belum disetujui.
Future<void> maybeShowDevicePermissionOnboarding(BuildContext context) async {
  if (kIsWeb || !Platform.isAndroid) return;
  final status = await AlarmAudio.getPermissionStatus();
  if (status.allGranted || !context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    isDismissible: false,
    enableDrag: false,
    backgroundColor: Colors.transparent,
    builder: (_) => _PermissionOnboardingSheet(initialStatus: status),
  );
}

/// Buka manual modal persetujuan izin perangkat (misal dari shortcut di setelan).
Future<void> showDevicePermissionSheet(BuildContext context) async {
  final status = await AlarmAudio.getPermissionStatus();
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _PermissionOnboardingSheet(initialStatus: status),
  );
}

class _PermissionOnboardingSheet extends StatefulWidget {
  final DevicePermissionStatus initialStatus;

  const _PermissionOnboardingSheet({required this.initialStatus});

  @override
  State<_PermissionOnboardingSheet> createState() =>
      _PermissionOnboardingSheetState();
}

class _PermissionOnboardingSheetState
    extends State<_PermissionOnboardingSheet> {
  late DevicePermissionStatus _status = widget.initialStatus;
  late final AppLifecycleListener _lifecycle;
  bool _autoGuiding = false;
  String? _lastRequestedKey;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: _onAppResumed,
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _onAppResumed() async {
    final prev = _status;
    final next = await AlarmAudio.getPermissionStatus();
    if (!mounted) return;
    setState(() {
      _status = next;
      _busy = false;
    });
    TodoNotif.granted = next.notifications;

    if (next.allGranted) {
      _autoGuiding = false;
      _lastRequestedKey = null;
      await AppState.I.resyncNotifications();
      return;
    }

    if (_autoGuiding) {
      final wasJustGranted =
          _lastRequestedKey != null &&
          _isGranted(next, _lastRequestedKey!) &&
          !_isGranted(prev, _lastRequestedKey!);
      if (wasJustGranted) {
        await Future<void>.delayed(const Duration(milliseconds: 280));
        if (!mounted || !_autoGuiding) return;
        await _openNextMissing();
      } else {
        // User kembali tanpa menyetujui item terakhir: hentikan auto-loop
        // agar tidak terjebak; user bisa ketuk ulang atau lewati.
        setState(() => _autoGuiding = false);
      }
    }
  }

  static bool _isGranted(DevicePermissionStatus s, String key) => switch (key) {
    'notifications' => s.notifications,
    'exactAlarm' => s.exactAlarm,
    'fullScreen' => s.fullScreen,
    'overlay' => s.overlay,
    'battery' => s.battery,
    _ => true,
  };

  Future<void> _openNextMissing() async {
    final items = await _buildPermItems(_status);
    final missing = items.where((e) => !e.granted).firstOrNull;
    if (missing == null) {
      if (mounted) setState(() => _autoGuiding = false);
      return;
    }
    await _triggerItem(missing, keepAutoGuiding: true);
  }

  Future<void> _triggerItem(
    _PermItem item, {
    required bool keepAutoGuiding,
  }) async {
    if (_busy) return;
    iosTapBuzz();
    setState(() {
      _busy = true;
      _autoGuiding = keepAutoGuiding;
      _lastRequestedKey = item.key;
    });
    try {
      await item.openAction();
    } finally {
      if (mounted) {
        final refreshed = await AlarmAudio.getPermissionStatus();
        if (mounted) {
          setState(() {
            _status = refreshed;
            _busy = false;
          });
          TodoNotif.granted = refreshed.notifications;
          if (keepAutoGuiding &&
              item.key == 'notifications' &&
              refreshed.notifications &&
              !refreshed.allGranted) {
            await Future<void>.delayed(const Duration(milliseconds: 260));
            if (mounted && _autoGuiding) {
              await _openNextMissing();
            }
          }
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final done = _status.allGranted;
    final missing = _status.missingCount;
    return Container(
      decoration: const BoxDecoration(
        color: Star.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.9,
      ),
      child: SafeArea(
        top: false,
        child: FutureBuilder<List<_PermItem>>(
          future: _buildPermItems(_status),
          builder: (context, snap) {
            final items = snap.data ?? const <_PermItem>[];
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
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
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: (done ? Star.success : Star.star).withValues(
                            alpha: 0.12,
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          done
                              ? Icons.verified_user_rounded
                              : Icons.security_update_good_rounded,
                          size: 22,
                          color: done ? Star.success : Star.star,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              done
                                  ? 'Semua Izin Perangkat Aktif'
                                  : 'Persetujuan Alarm & Notifikasi',
                              style: const TextStyle(
                                fontFamily: 'Manrope',
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                                color: Star.ink,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              done
                                  ? 'Alarm bangun pagi, nada kustom, dan pengingat tugas siap berjalan normal.'
                                  : 'Aktifkan $missing izin perangkat berikut supaya alarm penuh langsung berbunyi & muncul otomatis.',
                              style: const TextStyle(
                                fontFamily: 'Manrope',
                                fontSize: 12,
                                height: 1.45,
                                color: Star.mut,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  for (var i = 0; i < items.length; i++) ...[
                    if (i > 0) const SizedBox(height: 8),
                    _PermRow(
                      item: items[i],
                      onTap: items[i].granted || _busy
                          ? null
                          : () => _triggerItem(
                              items[i],
                              keepAutoGuiding: false,
                            ),
                    ),
                  ],

                  const SizedBox(height: 18),
                  if (!done) ...[
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: FilledButton.icon(
                        onPressed: _busy ? null : _openNextMissing,
                        style: FilledButton.styleFrom(
                          backgroundColor: Star.star,
                          foregroundColor: Star.onAccent,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          textStyle: const TextStyle(
                            fontFamily: 'Manrope',
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        icon: const Icon(Icons.open_in_new_rounded, size: 18),
                        label: const Text('Aktifkan Semua Izin Sekarang'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      height: 40,
                      child: TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text(
                          'Lewati dulu (bisa diaktifkan nanti di Notifikasi)',
                          style: TextStyle(
                            fontFamily: 'Manrope',
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Star.mut,
                          ),
                        ),
                      ),
                    ),
                  ] else
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: FilledButton.icon(
                        onPressed: () => Navigator.pop(context),
                        style: FilledButton.styleFrom(
                          backgroundColor: Star.success,
                          foregroundColor: Star.onAccent,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          textStyle: const TextStyle(
                            fontFamily: 'Manrope',
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        icon: const Icon(Icons.check_rounded, size: 18),
                        label: const Text('Selesai & Lanjutkan'),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _PermRow extends StatelessWidget {
  final _PermItem item;
  final VoidCallback? onTap;

  const _PermRow({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final g = item.granted;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
      decoration: BoxDecoration(
        color: g ? Star.success.withValues(alpha: 0.06) : Star.fill,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: g ? Star.success.withValues(alpha: 0.25) : Star.line,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: (g ? Star.success : Star.star).withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              item.icon,
              size: 18,
              color: g ? Star.success : Star.star,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: const TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Star.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  item.subtitle,
                  style: const TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 11,
                    height: 1.35,
                    color: Star.mut,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (g)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Star.success.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.check_rounded, size: 13, color: Star.success),
                  SizedBox(width: 3),
                  Text(
                    'Aktif',
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: Star.success,
                    ),
                  ),
                ],
              ),
            )
          else
            SizedBox(
              height: 32,
              child: FilledButton(
                onPressed: onTap,
                style: FilledButton.styleFrom(
                  backgroundColor: Star.star,
                  foregroundColor: Star.onAccent,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(9),
                  ),
                  textStyle: const TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                child: const Text('Izinkan'),
              ),
            ),
        ],
      ),
    );
  }
}

/// Kartu pintasan izin ringkas untuk disematkan di Setelan Notifikasi & Editor To-Do.
class DevicePermissionsShortcutCard extends StatefulWidget {
  const DevicePermissionsShortcutCard({super.key});

  @override
  State<DevicePermissionsShortcutCard> createState() =>
      _DevicePermissionsShortcutCardState();
}

class _DevicePermissionsShortcutCardState
    extends State<DevicePermissionsShortcutCard> {
  DevicePermissionStatus _status = const DevicePermissionStatus();
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _refresh();
    _lifecycle = AppLifecycleListener(onResume: _refresh);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final s = await AlarmAudio.getPermissionStatus();
    if (!mounted) return;
    setState(() => _status = s);
    TodoNotif.granted = s.notifications;
  }

  @override
  Widget build(BuildContext context) {
    final done = _status.allGranted;
    final missing = _status.missingCount;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: (done ? Star.success : Star.warning).withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: (done ? Star.success : Star.warning).withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                done ? Icons.verified_user_rounded : Icons.warning_amber_rounded,
                size: 19,
                color: done ? Star.success : Star.warning,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      done
                          ? 'Semua izin alarm & notifikasi aktif'
                          : '$missing izin perangkat belum aktif',
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: done ? Star.success : Star.ink,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      done
                          ? 'Alarm penuh, suara kustom, & notifikasi siap berjalan.'
                          : 'Buka pintasan izin agar alarm layar penuh muncul otomatis.',
                      style: const TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 11,
                        color: Star.mut,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                height: 32,
                child: FilledButton(
                  onPressed: () async {
                    await showDevicePermissionSheet(context);
                    await _refresh();
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: done ? Star.surface : Star.star,
                    foregroundColor: done ? Star.ink : Star.onAccent,
                    side: done ? const BorderSide(color: Star.line) : null,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
                    ),
                    textStyle: const TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: Text(done ? 'Cek' : 'Atur Izin'),
                ),
              ),
            ],
          ),
          if (!done) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (!_status.notifications)
                  _shortcutChip('Notifikasi', () async {
                    final ok = await TodoNotif.requestPermission();
                    if (!ok) await AlarmAudio.openAppSettings();
                    await _refresh();
                  }),
                if (!_status.exactAlarm)
                  _shortcutChip('Alarm Presisi', () async {
                    await AlarmAudio.openExactAlarmSettings();
                  }),
                if (!_status.fullScreen)
                  _shortcutChip('Layar Penuh', () async {
                    await AlarmAudio.openFullScreenSettings();
                  }),
                if (!_status.overlay)
                  _shortcutChip('Di Atas App', () async {
                    await AlarmAudio.openOverlaySettings();
                  }),
                if (!_status.battery)
                  _shortcutChip('Baterai', () async {
                    await AlarmAudio.openBatterySettings();
                  }),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _shortcutChip(String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: Star.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Star.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.open_in_new_rounded, size: 12, color: Star.star),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(
                fontFamily: 'Manrope',
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: Star.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
