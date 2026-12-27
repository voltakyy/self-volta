// Jembatan audio alarm, nada kustom, penjadwal alarm native, dan izin perangkat.
//
// Di Android asli, alarm layar penuh memakai AlarmManager.setAlarmClock() ->
// AlarmReceiver -> AlarmService (ForegroundService) agar nada alarm kustom
// langsung berbunyi looping dan layar alarm terbuka otomatis tanpa harus
// menunggu user mengetuk notifikasi. Di web/desktop semua panggilan menjadi no-op.

import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class DevicePermissionStatus {
  final bool notifications;
  final bool exactAlarm;
  final bool fullScreen;
  final bool overlay;
  final bool battery;
  final int sdk;

  const DevicePermissionStatus({
    this.notifications = true,
    this.exactAlarm = true,
    this.fullScreen = true,
    this.overlay = true,
    this.battery = true,
    this.sdk = 0,
  });

  bool get allGranted =>
      notifications && exactAlarm && fullScreen && overlay && battery;

  bool get coreAlarmGranted => notifications && exactAlarm && fullScreen;

  int get missingCount =>
      (notifications ? 0 : 1) +
      (exactAlarm ? 0 : 1) +
      (fullScreen ? 0 : 1) +
      (overlay ? 0 : 1) +
      (battery ? 0 : 1);
}

class PickedAudioResult {
  final String name;
  final String uri;

  const PickedAudioResult({required this.name, required this.uri});
}

class AlarmAudio {
  static const _channel = MethodChannel('selfvolta/alarm');

  static bool get _supported => !kIsWeb && Platform.isAndroid;

  static int _previewToken = 0;

  static void Function(String payload)? _onOpenAlarm;

  /// Pasang handler saat Android membuka alarm dari native service / intent.
  static void setOpenAlarmHandler(void Function(String payload)? handler) {
    _onOpenAlarm = handler;
    if (!_supported) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'openAlarm') {
        final payload = call.arguments as String? ?? '';
        if (payload.isNotEmpty) {
          _onOpenAlarm?.call(payload);
        }
      }
    });
  }

  /// Cek apakah ada payload alarm yang belum dibuka (mis. saat cold start).
  static Future<String?> getPendingAlarm() async {
    if (!_supported) return null;
    try {
      final res = await _channel.invokeMethod<String>('getPendingAlarm');
      if (res != null && res.isNotEmpty) return res;
    } catch (_) {}
    return null;
  }

  static Future<void> clearPendingAlarm() async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod<void>('clearPendingAlarm');
    } catch (_) {}
  }

  /// Mulai nada alarm berulang. `sound` = '', 'sistem', 'ding', 'chime',
  /// 'lembut', 'kristal', 'pagi', 'tegas', 'kustom', atau 'hp'.
  static Future<void> start({String sound = '', String customUri = ''}) async {
    if (!_supported) return;
    _previewToken++;
    try {
      await _channel.invokeMethod<void>('start', {
        'sound': sound,
        'customUri': customUri,
      });
    } catch (_) {}
  }

  static Future<void> stop() async {
    if (!_supported) return;
    _previewToken++;
    try {
      await _channel.invokeMethod<void>('stop');
    } catch (_) {}
  }

  /// Putar suara koin jatuh ("cling → krrrrr") di celengan.
  static Future<void> playCoinDrop() => playSfx('coin_drop');

  /// Putar suara hapus saat user menghapus item apa pun di aplikasi.
  static Future<void> playDelete() => playSfx('sfx_delete');

  /// Putar efek suara UI singkat dari `res/raw` (`sfx_ck`, `sfx_home`, `coin_drop`, `sfx_delete`).
  static Future<void> playSfx(String name) async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod<void>('playSfx', {'name': name});
    } catch (_) {}
  }

  /// Putar musik latar santai (BGM) secara looping; kosong = bawaan `bgm_default.wav`.
  static Future<void> startBgm({
    String customUri = '',
    double volume = 0.25,
  }) async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod<void>('startBgm', {
        'uri': customUri,
        'volume': volume.clamp(0.0, 1.0),
      });
    } catch (_) {}
  }

  static Future<void> stopBgm() async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod<void>('stopBgm');
    } catch (_) {}
  }

  static Future<void> setBgmVolume(double volume) async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod<void>('setBgmVolume', {
        'volume': volume.clamp(0.0, 1.0),
      });
    } catch (_) {}
  }

  /// Buka pemilih file audio milik user (MP3/WAV/M4A), salin ke app & MediaStore.
  ///
  /// [slot] memisahkan file per kegunaan ('' = To-Do, 'sholat', 'h10') supaya
  /// mengganti satu nada tidak menghapus file nada lain.
  static Future<PickedAudioResult?> pickCustomAudio({String slot = ''}) async {
    if (!_supported) return null;
    final res = await _channel.invokeMapMethod<String, dynamic>('pickCustom', {
      'slot': slot,
    });
    if (res == null) return null;
    final name = (res['name'] as String? ?? '').trim();
    final uri = (res['uri'] as String? ?? '').trim();
    if (name.isEmpty) return null;
    return PickedAudioResult(name: name, uri: uri);
  }

  /// Kompatibilitas lama: kembalikan nama file saja.
  static Future<String?> pickCustom() async {
    final res = await pickCustomAudio();
    return res?.name;
  }

  /// Buka pemilih nada bawaan HP (RingtoneManager) untuk notifikasi/alarm.
  static Future<PickedAudioResult?> pickSystemNotif() async {
    if (!_supported) return null;
    final res = await _channel.invokeMapMethod<String, dynamic>(
      'pickSystemNotif',
    );
    if (res == null) return null;
    final name = (res['name'] as String? ?? '').trim();
    final uri = (res['uri'] as String? ?? '').trim();
    if (uri.isEmpty) return null;
    return PickedAudioResult(
      name: name.isEmpty ? 'Nada bawaan HP' : name,
      uri: uri,
    );
  }

  /// Hapus file nada kustom dari penyimpanan app.
  static Future<void> clearCustom({String slot = ''}) async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod<void>('clearCustom', {'slot': slot});
    } catch (_) {}
  }

  /// Putar nada kustom ±6 detik sebagai contoh, lalu berhenti sendiri.
  static Future<void> previewCustom({String uri = ''}) async {
    if (!_supported) return;
    final token = ++_previewToken;
    try {
      if (uri.isNotEmpty) {
        await _channel.invokeMethod<void>('previewUri', {'uri': uri});
      } else {
        await _channel.invokeMethod<void>('start', {'sound': 'kustom'});
      }
    } catch (_) {
      return;
    }
    await Future<void>.delayed(const Duration(seconds: 6));
    if (token != _previewToken) return;
    _previewToken++;
    try {
      await _channel.invokeMethod<void>('stop');
    } catch (_) {}
  }

  /// Putar contoh nada bawaan app (nama file di `res/raw`, tanpa ekstensi).
  static Future<void> previewRaw(String resource) => previewCustom(
    uri: 'android.resource://com.selfvolta.self_volta/raw/$resource',
  );

  /// Hentikan preview nada kustom.
  static Future<void> stopPreview() async {
    if (!_supported) return;
    _previewToken++;
    try {
      await _channel.invokeMethod<void>('stop');
    } catch (_) {}
  }

  /// Jaga layar tetap menyala selama sesi latihan berjalan.
  static Future<void> keepScreenOn(bool on) async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod<void>('keepScreenOn', {'on': on});
    } catch (_) {}
  }

  /// Nyalakan/matikan mode layar alarm: tampil di atas lockscreen, bangunkan
  /// layar, dan jaga layar tetap menyala selama alarm.
  static Future<void> setAlarmMode(bool on) async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod<void>('alarmMode', {'on': on});
    } catch (_) {}
  }

  /// Jadwalkan alarm native menggunakan AlarmManager.setAlarmClock().
  static Future<bool> scheduleNativeAlarm({
    required int id,
    required DateTime triggerAt,
    required String payload,
    required String sound,
    required String customUri,
    required bool vibrate,
  }) async {
    if (!_supported) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('scheduleAlarm', {
        'id': id,
        'triggerAtMillis': triggerAt.millisecondsSinceEpoch,
        'payload': payload,
        'sound': sound,
        'customUri': customUri,
        'vibrate': vibrate,
      });
      return ok == true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> cancelNativeAlarm(int id) async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod<void>('cancelAlarm', {'id': id});
    } catch (_) {}
  }

  static Future<void> cancelAllNativeAlarms() async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod<void>('cancelAllAlarms');
    } catch (_) {}
  }

  /// Cek status lengkap semua izin Android untuk notifikasi & alarm penuh.
  static Future<DevicePermissionStatus> getPermissionStatus() async {
    if (!_supported) return const DevicePermissionStatus();
    try {
      final map = await _channel.invokeMapMethod<String, dynamic>(
        'getPermissionStatus',
      );
      if (map == null) return const DevicePermissionStatus();
      return DevicePermissionStatus(
        notifications: map['notifications'] != false,
        exactAlarm: map['exactAlarm'] != false,
        fullScreen: map['fullScreen'] != false,
        overlay: map['overlay'] != false,
        battery: map['battery'] != false,
        sdk: (map['sdk'] as num?)?.toInt() ?? 0,
      );
    } catch (_) {
      return const DevicePermissionStatus();
    }
  }

  static Future<void> openExactAlarmSettings() async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod<void>('openExactAlarmSettings');
    } catch (_) {}
  }

  static Future<void> openFullScreenSettings() async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod<void>('openFullScreenSettings');
    } catch (_) {}
  }

  static Future<void> openOverlaySettings() async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod<void>('openOverlaySettings');
    } catch (_) {}
  }

  static Future<void> openBatterySettings() async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod<void>('openBatterySettings');
    } catch (_) {}
  }

  static Future<void> openAppSettings() async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod<void>('openAppSettings');
    } catch (_) {}
  }
}
