// Layanan notifikasi sistem untuk pengingat To-Do (flutter_local_notifications)
// dan sinkronisasi alarm layar penuh native (AlarmAudio / AlarmService).

import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'alarm_audio.dart';

class TodoNotif {
  static final _plugin = FlutterLocalNotificationsPlugin();

  /// Plugin berhasil diinisialisasi (perangkat Android + binding siap).
  static bool ready = false;

  /// Izin POST_NOTIFICATIONS sudah diberikan user.
  static bool granted = false;

  /// Pilihan nada dering user:
  /// 'sistem' | 'ding' | 'chime' | 'lembut' | 'kristal' | 'pagi' | 'tegas' | 'kustom' | 'hp'
  static String sound = 'sistem';

  /// URI audio kustom / nada bawaan HP untuk notifikasi biasa.
  static String customSoundUri = '';

  /// Generasi kanal kustom: bertambah setiap kali file/URI kustom diganti
  /// supaya Android membuat kanal baru dengan suara terbaru.
  static int customChannelGen = 0;

  /// Getar saat notifikasi muncul.
  static bool vibrate = true;

  /// Dipanggil saat user mengetuk notifikasi.
  static void Function(String payload)? onPayload;

  /// Dipanggil setiap kali setelan notifikasi berubah / setelah load.
  static void configure({
    required String sound,
    required bool vibrate,
    String? customUri,
    int? channelGen,
  }) {
    TodoNotif.sound = sound;
    TodoNotif.vibrate = vibrate;
    if (customUri != null) TodoNotif.customSoundUri = customUri;
    if (channelGen != null) TodoNotif.customChannelGen = channelGen;
  }

  /// Inisialisasi: panggil satu kali di `main()`.
  static Future<void> init() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      tzdata.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation(_pickZone()));
      await _plugin.initialize(
        const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
        onDidReceiveNotificationResponse: (response) {
          final payload = response.payload;
          if (payload != null && payload.isNotEmpty) {
            onPayload?.call(payload);
          }
        },
      );
      granted =
          await _plugin
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >()
              ?.areNotificationsEnabled() ??
          false;
      ready = true;
    } catch (_) {
      ready = false;
    }
  }

  /// Payload alarm yang membuka app dari keadaan mati (cold start).
  static Future<String?> initialPayload() async {
    if (!ready) return null;
    try {
      final details = await _plugin.getNotificationAppLaunchDetails();
      if (details?.didNotificationLaunchApp ?? false) {
        return details?.notificationResponse?.payload;
      }
    } catch (_) {}
    return null;
  }

  /// Nada efektif untuk satu tugas (kosong = ikut setelan global).
  static String soundFor(String taskSound) =>
      notifSoundKeys.contains(taskSound) ? taskSound : sound;

  static const notifSoundKeys = [
    'sistem',
    'ding',
    'chime',
    'lembut',
    'kristal',
    'pagi',
    'tegas',
    'kustom',
    'hp',
  ];

  static String soundLabel(String key) => switch (key) {
    'ding' => 'Ding',
    'chime' => 'Chime',
    'lembut' => 'Lembut',
    'kristal' => 'Kristal',
    'pagi' => 'Pagi cerah',
    'tegas' => 'Tegas',
    'kustom' => 'Audio kustom',
    'hp' => 'Nada dari HP',
    _ => 'Nada sistem',
  };

  static String _pickZone() {
    const candidates = ['Asia/Jakarta', 'Asia/Makassar', 'Asia/Jayapura'];
    try {
      final name = DateTime.now().timeZoneName;
      if (name.contains('/')) {
        tz.getLocation(name);
        return name;
      }
    } catch (_) {}
    final devOffset = DateTime.now().timeZoneOffset;
    for (final c in candidates) {
      try {
        final loc = tz.getLocation(c);
        if (tz.TZDateTime.now(loc).timeZoneOffset == devOffset) return c;
      } catch (_) {}
    }
    return 'Asia/Jakarta';
  }

  /// Minta izin notifikasi & alarm presisi.
  static Future<bool> requestPermission() async {
    if (!ready) return false;
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await android?.requestNotificationsPermission();
      try {
        await android?.requestExactAlarmsPermission();
      } catch (_) {}
      granted = await android?.areNotificationsEnabled() ?? false;
    } catch (_) {
      granted = false;
    }
    return granted;
  }

  /// Minta izin Android 14+ agar alarm boleh membuka layar penuh dari lockscreen.
  static Future<bool?> requestFullScreenPermission() async {
    if (!ready) return null;
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      return await android?.requestFullScreenIntentPermission();
    } catch (_) {
      return null;
    }
  }

  /// Minta izin notifikasi SEKALI saat app pertama kali dibuka.
  static Future<bool> ensurePermissionOnce() async {
    if (!ready) return false;
    if (granted) return true;
    try {
      final sp = await SharedPreferences.getInstance();
      if (sp.getBool(_askedKey) == true) return false;
      await sp.setBool(_askedKey, true);
    } catch (_) {}
    return requestPermission();
  }

  static const _askedKey = 'notif_izin_diminta_v1';

  static const int _workoutIdBase = 700000000;

  /// Sinkronkan jadwal pengingat satu tugas:
  /// - Jika `alarm == true`, jadwalkan lewat jalur native `AlarmScheduler`
  ///   (`AlarmManager.setAlarmClock` -> `AlarmService`) agar suara looping
  ///   & layar penuh langsung tampil tanpa perlu klik notifikasi.
  /// - Jika `alarm == false`, jadwalkan notifikasi biasa via plugin dengan
  ///   nada pilihan user (termasuk audio kustom dari HP!).
  static Future<void> sync({
    required int id,
    required String title,
    required String note,
    required String dateKey, // "yyyy-MM-dd"
    required int timeMin, // menit dalam sehari, -1 = tanpa jam
    required bool reminder,
    required bool done,
    String sound = '',
    bool alarm = false,
    String repeat = '',
  }) async {
    if (!ready && !alarm) return;
    final nid = id % 2147483647;
    await _safeCancel(nid);
    await AlarmAudio.cancelNativeAlarm(nid);
    if (done || !reminder || timeMin < 0 || dateKey.length < 10) return;

    final when = _dateAt(dateKey, timeMin);
    if (when == null || !when.isAfter(tz.TZDateTime.now(tz.local))) return;

    final payload = jsonEncode({
      'id': id,
      't': title,
      'd': dateKey,
      'tm': timeMin,
      's': sound,
      'a': alarm,
      'rep': repeat,
    });

    if (alarm) {
      final effective = soundFor(sound);
      final triggerDt = DateTime(
        when.year,
        when.month,
        when.day,
        when.hour,
        when.minute,
      );
      final scheduled = await AlarmAudio.scheduleNativeAlarm(
        id: nid,
        triggerAt: triggerDt,
        payload: payload,
        sound: effective,
        customUri: customSoundUri,
        vibrate: vibrate,
      );
      if (scheduled) return;
      // Fallback ke flutter_local_notifications hanya bila native gagal.
    }

    if (!ready) return;
    final body = note.isEmpty
        ? 'Tugas to-do SELF VOLTA menunggu selesai.'
        : note;
    try {
      await _schedule(
        nid,
        'Waktunya: $title',
        body,
        when,
        exact: true,
        sound: sound,
        alarm: alarm,
        payload: payload,
      );
    } catch (_) {
      try {
        await _schedule(
          nid,
          'Waktunya: $title',
          body,
          when,
          exact: false,
          sound: sound,
          alarm: alarm,
          payload: payload,
        );
      } catch (_) {}
    }
  }

  /// Notifikasi percobaan (tombol "Tes nada"): memakai kanal yang sama
  /// dengan pengingat asli, jadi user mendengar nada yang benar-benar
  /// akan dipakai (termasuk audio kustom & nada dari HP).
  static Future<void> showTest({String sound = ''}) async {
    if (!ready) return;
    try {
      await _plugin.show(
        424242,
        'Tes nada pengingat',
        'Beginilah bunyi pengingat SELF VOLTA di perangkatmu.',
        _details(
          kind: 'todo',
          channelName: 'Pengingat To-Do',
          channelDesc: 'Pengingat tugas harian SELF VOLTA',
          soundKey: sound,
        ),
      );
    } catch (_) {}
  }

  static Future<void> cancel(int id) async {
    final nid = id % 2147483647;
    await AlarmAudio.cancelNativeAlarm(nid);
    if (!ready) return;
    await _safeCancel(nid);
  }

  static Future<void> cancelAll() async {
    await AlarmAudio.cancelAllNativeAlarms();
    if (!ready) return;
    try {
      await _plugin.cancelAll();
    } catch (_) {}
  }

  /// Pengingat latihan mingguan sesuai jadwal pilihan user.
  static Future<void> syncWorkout({
    required bool on,
    required Set<int> days,
    required int timeMin,
  }) async {
    if (!ready) return;
    await cancelWorkout();
    if (!on || days.isEmpty || timeMin < 0) return;
    const body =
        'Sesi kalistenik SELF VOLTA menunggumu. Buka app dan centang progres hari ini.';
    for (final wd in days) {
      if (wd < DateTime.monday || wd > DateTime.sunday) continue;
      final when = _nextWeekday(wd, timeMin);
      if (when == null) continue;
      final nid = _workoutIdBase + wd;
      try {
        await _scheduleWeekly(nid, 'Waktunya latihan', body, when, exact: true);
      } catch (_) {
        try {
          await _scheduleWeekly(
            nid,
            'Waktunya latihan',
            body,
            when,
            exact: false,
          );
        } catch (_) {}
      }
    }
  }

  static Future<void> cancelWorkout() async {
    if (!ready) return;
    for (var wd = DateTime.monday; wd <= DateTime.sunday; wd++) {
      await _safeCancel(_workoutIdBase + wd);
    }
  }

  static const int _testId = 710000099;

  /// Tes alarm layar penuh terjadwal (default 10 detik lagi) memakai jalur
  /// native AlarmManager.setAlarmClock -> AlarmService looping + layar penuh.
  static Future<bool> scheduleTest({int seconds = 10}) async {
    final triggerDt = DateTime.now().add(Duration(seconds: seconds));
    final payload = jsonEncode({
      'id': _testId,
      't': 'Alarm percobaan',
      'd':
          '${triggerDt.year}-${triggerDt.month.toString().padLeft(2, '0')}-'
          '${triggerDt.day.toString().padLeft(2, '0')}',
      'tm': triggerDt.hour * 60 + triggerDt.minute,
      's': sound,
      'a': true,
      'rep': '',
    });

    final nativeOk = await AlarmAudio.scheduleNativeAlarm(
      id: _testId,
      triggerAt: triggerDt,
      payload: payload,
      sound: sound,
      customUri: customSoundUri,
      vibrate: vibrate,
    );
    if (nativeOk) return true;

    if (!ready) return false;
    const title = 'Tes alarm SELF VOLTA';
    const body = 'Geser "Selesaikan" untuk menghentikan alarm percobaan ini.';
    final when = tz.TZDateTime.now(tz.local).add(Duration(seconds: seconds));
    try {
      await _plugin.zonedSchedule(
        _testId,
        title,
        body,
        when,
        _details(
          kind: 'alarm',
          channelName: 'Alarm To-Do',
          channelDesc: 'Alarm layar penuh SELF VOLTA',
          body: body,
          alarm: true,
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        payload: payload,
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  // ---- internal ----

  static tz.TZDateTime? _nextWeekday(int weekday, int timeMin) {
    final now = tz.TZDateTime.now(tz.local);
    var d = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      timeMin ~/ 60,
      timeMin % 60,
    );
    for (var i = 0; i < 8; i++) {
      if (d.weekday == weekday && d.isAfter(now)) return d;
      d = tz.TZDateTime(
        tz.local,
        d.year,
        d.month,
        d.day + 1,
        timeMin ~/ 60,
        timeMin % 60,
      );
    }
    return null;
  }

  static Future<void> _scheduleWeekly(
    int nid,
    String title,
    String body,
    tz.TZDateTime when, {
    required bool exact,
  }) async {
    await _plugin.zonedSchedule(
      nid,
      title,
      body,
      when,
      _details(
        kind: 'latihan',
        channelName: 'Pengingat Latihan',
        channelDesc: 'Pengingat jadwal latihan SELF VOLTA',
        body: body,
      ),
      androidScheduleMode: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
    );
  }

  static tz.TZDateTime? _dateAt(String dateKey, int timeMin) {
    try {
      final y = int.parse(dateKey.substring(0, 4));
      final m = int.parse(dateKey.substring(5, 7));
      final d = int.parse(dateKey.substring(8, 10));
      return tz.TZDateTime(tz.local, y, m, d, timeMin ~/ 60, timeMin % 60);
    } catch (_) {
      return null;
    }
  }

  static Future<void> _safeCancel(int nid) async {
    try {
      await _plugin.cancel(nid);
    } catch (_) {}
  }

  static Future<void> _schedule(
    int nid,
    String title,
    String body,
    tz.TZDateTime when, {
    required bool exact,
    String sound = '',
    bool alarm = false,
    String? payload,
  }) async {
    await _plugin.zonedSchedule(
      nid,
      title,
      body,
      when,
      _details(
        kind: 'todo',
        channelName: alarm ? 'Alarm To-Do' : 'Pengingat To-Do',
        channelDesc: alarm
            ? 'Alarm layar penuh SELF VOLTA'
            : 'Pengingat tugas harian SELF VOLTA',
        body: body,
        soundKey: sound,
        alarm: alarm,
      ),
      androidScheduleMode: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      payload: payload,
    );
  }

  static String _channelKey(String soundKey) {
    final s = soundFor(soundKey);
    final customTag = (s == 'kustom' || s == 'hp') ? '_g$customChannelGen' : '';
    return '$s${customTag}_${vibrate ? 'getar' : 'senyap'}';
  }

  static NotificationDetails _details({
    required String kind, // 'todo' | 'latihan'
    required String channelName,
    required String channelDesc,
    String? body,
    String soundKey = '',
    bool alarm = false,
  }) {
    final effective = soundFor(soundKey);
    AndroidNotificationSound? androidSound;
    if ((effective == 'kustom' || effective == 'hp') &&
        customSoundUri.isNotEmpty) {
      androidSound = UriAndroidNotificationSound(customSoundUri);
    } else {
      final soundRes = switch (effective) {
        'ding' => 'notif_ding',
        'chime' => 'notif_chime',
        'lembut' => 'notif_lembut',
        'kristal' => 'notif_kristal',
        'pagi' => 'notif_pagi',
        'tegas' => 'notif_tegas',
        _ => null,
      };
      if (soundRes != null) {
        androidSound = RawResourceAndroidNotificationSound(soundRes);
      }
    }

    return NotificationDetails(
      android: AndroidNotificationDetails(
        '${kind}_${_channelKey(soundKey)}_v4',
        channelName,
        channelDescription: channelDesc,
        importance: Importance.high,
        priority: Priority.high,
        playSound: true,
        sound: androidSound,
        enableVibration: vibrate,
        category: alarm
            ? AndroidNotificationCategory.alarm
            : AndroidNotificationCategory.reminder,
        fullScreenIntent: alarm,
        visibility: NotificationVisibility.public,
        audioAttributesUsage: alarm
            ? AudioAttributesUsage.alarm
            : AudioAttributesUsage.notification,
        ongoing: alarm,
        autoCancel: !alarm,
        styleInformation: body == null ? null : BigTextStyleInformation(body),
      ),
    );
  }
}
