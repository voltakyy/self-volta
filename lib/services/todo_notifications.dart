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
import 'prayer_service.dart';

/// Nada satu jenis pengingat sholat. [uri] hanya dipakai saat [sound] bernilai
/// 'kustom' (file pilihan user) atau 'hp' (nada bawaan perangkat). [gen] naik
/// tiap kali sumber suara diganti supaya Android membuat kanal baru.
class PrayerTone {
  final String sound;
  final String uri;
  final int gen;
  final bool on;
  const PrayerTone({
    required this.sound,
    this.uri = '',
    this.gen = 0,
    this.on = true,
  });
}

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

  /// Dua nada sholat yang berdiri sendiri: [prayerAtTime] berbunyi tepat saat
  /// waktu sholat masuk (default adzan), [prayerBefore] berbunyi 10 menit
  /// sebelumnya (default nada pendek, tidak pernah adzan bawaan).
  static PrayerTone prayerAtTime = const PrayerTone(sound: 'adzan_mekkah_rost');
  static PrayerTone prayerBefore = const PrayerTone(sound: 'chime');

  static const prayerBuiltinSounds = [
    'adzan_mekkah_rost',
    'adzan_madinah',
    'adzan_alafasy',
    'adzan_thaha',
    'adzan_alaqsa',
  ];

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
    PrayerTone? atTime,
    PrayerTone? before,
  }) {
    TodoNotif.sound = sound;
    TodoNotif.vibrate = vibrate;
    if (customUri != null) TodoNotif.customSoundUri = customUri;
    if (channelGen != null) TodoNotif.customChannelGen = channelGen;
    if (atTime != null) TodoNotif.prayerAtTime = atTime;
    if (before != null) TodoNotif.prayerBefore = before;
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
  static const int _prayerIdBase = 720000000;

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
        repeat: repeat,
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
          repeat: repeat,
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

  /// Jadwalkan notifikasi sholat otomatis setiap hari:
  /// 10 menit sebelum waktu sholat (H-10) dan tepat waktu sholat (5 waktu wajib).
  static Future<void> syncPrayers({PrayerSchedule? schedule, String? cityName}) async {
    if (!ready) return;
    await cancelPrayers();
    final ps = PrayerService.instance;
    final sched = schedule ?? ps.getTodaySchedule();
    final city = cityName ?? ps.selectedCity.name.split(' (').first;

    final entries = <(String, String)>[
      ('Subuh', sched.subuh),
      ('Dzuhur', sched.dzuhur),
      ('Ashar', sched.ashar),
      ('Maghrib', sched.maghrib),
      ('Isya', sched.isya),
    ];

    for (var i = 0; i < entries.length; i++) {
      final (name, timeStr) = entries[i];
      final parts = timeStr.split(':');
      if (parts.length != 2) continue;
      final h = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      if (h == null || m == null) continue;

      final exactMin = h * 60 + m;
      final preMin = (exactMin - 10 + 1440) % 1440;

      final preWhen = _nextDailyTime(preMin);
      final exactWhen = _nextDailyTime(exactMin);

      final shown = timeStr.replaceAll(':', '.');
      if (preWhen != null && prayerBefore.on) {
        await _scheduleDailySafe(
          _prayerIdBase + i * 2,
          '10 menit lagi $name',
          'Masuk pukul $shown di $city. Selesaikan dulu yang dikerjakan, '
              'lalu bersiap wudhu.',
          preWhen,
          before: true,
        );
      }
      if (exactWhen != null && prayerAtTime.on) {
        await _scheduleDailySafe(
          _prayerIdBase + i * 2 + 1,
          'Waktunya sholat $name',
          'Pukul $shown di $city. Selamat menunaikan sholat.',
          exactWhen,
          before: false,
        );
      }
    }
  }

  static Future<void> cancelPrayers() async {
    if (!ready) return;
    for (var i = 0; i < 10; i++) {
      await _safeCancel(_prayerIdBase + i);
    }
  }

  /// Notifikasi sholat percobaan memakai kanal & nada yang sama persis dengan
  /// pengingat asli. [before] = contoh pengingat 10 menit sebelum.
  static Future<void> showPrayerTest({required bool before}) async {
    if (!ready) return;
    final info = PrayerService.instance.getNextPrayerInfo();
    final city = PrayerService.instance.selectedCity.name.split(' (').first;
    final shown = info.timeStr.replaceAll(':', '.');
    final title = before
        ? '10 menit lagi ${info.name}'
        : 'Waktunya sholat ${info.name}';
    final body = 'Contoh pengingat · pukul $shown di $city.';
    try {
      await _plugin.show(
        _prayerIdBase + (before ? 98 : 99),
        title,
        body,
        _prayerDetails(before: before, title: title, body: body),
      );
    } catch (_) {}
  }

  static tz.TZDateTime? _nextDailyTime(int timeMin) {
    final now = tz.TZDateTime.now(tz.local);
    var d = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      timeMin ~/ 60,
      timeMin % 60,
    );
    if (!d.isAfter(now)) {
      d = d.add(const Duration(days: 1));
    }
    return d;
  }

  static Future<void> _scheduleDailySafe(
    int nid,
    String title,
    String body,
    tz.TZDateTime when, {
    required bool before,
  }) async {
    Future<void> run(bool exact) => _plugin.zonedSchedule(
      nid,
      title,
      body,
      when,
      _prayerDetails(before: before, title: title, body: body),
      androidScheduleMode: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
    try {
      await run(true);
    } catch (_) {
      try {
        await run(false);
      } catch (_) {}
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
    String repeat = '',
    String? payload,
  }) async {
    final DateTimeComponents? match = switch (repeat) {
      'harian' => DateTimeComponents.time,
      'mingguan' => DateTimeComponents.dayOfWeekAndTime,
      'bulanan' => DateTimeComponents.dayOfMonthAndTime,
      _ => null,
    };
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
      matchDateTimeComponents: match,
      payload: payload,
    );
  }

  static const _rawTones = {
    'ding': 'notif_ding',
    'chime': 'notif_chime',
    'lembut': 'notif_lembut',
    'kristal': 'notif_kristal',
    'pagi': 'notif_pagi',
    'tegas': 'notif_tegas',
  };

  /// Nama file `res/raw` untuk nada bawaan app, null bila bukan nada bawaan.
  static String? rawToneOf(String key) =>
      prayerBuiltinSounds.contains(key) ? key : _rawTones[key];

  static AndroidNotificationSound? _soundOf(String key, String uri) {
    if (key == 'kustom' || key == 'hp') {
      return uri.isEmpty ? null : UriAndroidNotificationSound(uri);
    }
    final raw = rawToneOf(key);
    return raw == null ? null : RawResourceAndroidNotificationSound(raw);
  }

  static String _channelKey(String s, int gen) {
    final customTag = (s == 'kustom' || s == 'hp') ? '_g$gen' : '';
    return '$s${customTag}_${vibrate ? 'getar' : 'senyap'}';
  }

  static NotificationDetails _prayerDetails({
    required bool before,
    required String title,
    required String body,
  }) {
    final tone = before ? prayerBefore : prayerAtTime;
    return _build(
      channelId:
          '${before ? 'sholat_h10' : 'sholat'}_'
          '${_channelKey(tone.sound, tone.gen)}_v5',
      channelName: before ? '10 menit sebelum sholat' : 'Waktu sholat',
      channelDesc: before
          ? 'Pengingat 10 menit sebelum waktu sholat masuk'
          : 'Pengingat tepat saat waktu sholat masuk',
      sound: _soundOf(tone.sound, tone.uri),
      title: title,
      body: body,
    );
  }

  static NotificationDetails _details({
    required String kind, // 'todo' | 'latihan'
    required String channelName,
    required String channelDesc,
    String? title,
    String? body,
    String soundKey = '',
    bool alarm = false,
  }) {
    final effective = soundFor(soundKey);
    return _build(
      channelId: '${kind}_${_channelKey(effective, customChannelGen)}_v4',
      channelName: channelName,
      channelDesc: channelDesc,
      sound: _soundOf(effective, customSoundUri),
      title: title,
      body: body,
      alarm: alarm,
    );
  }

  static NotificationDetails _build({
    required String channelId,
    required String channelName,
    required String channelDesc,
    required AndroidNotificationSound? sound,
    String? title,
    String? body,
    bool alarm = false,
  }) {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        channelName,
        channelDescription: channelDesc,
        importance: Importance.high,
        priority: Priority.high,
        playSound: true,
        sound: sound,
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
        styleInformation: body == null
            ? null
            : BigTextStyleInformation(body, contentTitle: title),
      ),
    );
  }
}
