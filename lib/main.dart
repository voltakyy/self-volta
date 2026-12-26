import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'pages/alarm_page.dart';
import 'pages/shell.dart';
import 'services/activity_recorder.dart';
import 'services/alarm_audio.dart';
import 'services/prayer_service.dart';
import 'services/todo_notifications.dart';
import 'services/focus_timer.dart';
import 'store.dart';
import 'theme.dart';
import 'tour/tour.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  applySystemOverlay();
  TodoNotif.onPayload = (payload) {
    unawaited(openAlarmFromPayload(payload));
  };
  AlarmAudio.setOpenAlarmHandler((payload) {
    unawaited(openAlarmFromPayload(payload));
  });
  await AppState.I.load();
  await FocusTimer.I.load();
  await Tour.I.load();
  await PrayerService.instance.restoreCity();
  final now = DateTime.now();
  if (AppState.I.calYear != now.year || AppState.I.calMonth != now.month) {
    AppState.I.goToday();
  }
  final prefs = await SharedPreferences.getInstance();
  final showIntro = !(prefs.getBool('sv_intro_seen') ?? false);
  // Rekaman GPS yang terputus (app dibunuh sistem) dipulihkan dalam
  // keadaan jeda; user memilih Lanjut / Selesai di halaman Latihan.
  await ActivityRecorder.I.restoreCheckpoint();
  unawaited(AppState.I.syncData());
  runApp(SelfVoltaApp(showIntro: showIntro));
  // Notifikasi & alarm native: inisialisasi setelah frame pertama,
  // konfigurasikan suara kustom, lalu cek apakah app dibuka oleh alarm aktif.
  unawaited(() async {
    await TodoNotif.init();
    TodoNotif.configure(
      sound: AppState.I.notifSound,
      vibrate: AppState.I.notifVibrate,
      customUri: AppState.I.notifCustomUri,
      channelGen: AppState.I.notifChannelGen,
      atTime: AppState.I.prayerAtTimeTone,
      before: AppState.I.prayerBeforeTone,
    );
    await AppState.I.resyncNotifications();
    final pendingNative = await AlarmAudio.getPendingAlarm();
    final initial = pendingNative ?? await TodoNotif.initialPayload();
    if (initial != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(openAlarmFromPayload(initial));
      });
    }
  }());
}

class SelfVoltaApp extends StatelessWidget {
  final bool showIntro;
  const SelfVoltaApp({super.key, this.showIntro = false});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SELF VOLTA',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      // Picker tanggal/jam & teks bawaan dalam bahasa Indonesia.
      locale: const Locale('id'),
      supportedLocales: const [Locale('id'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      // Scroll memantul khas iOS di semua halaman (tanpa glow Android).
      scrollBehavior: const _IosScroll(),
      navigatorKey: appNavigatorKey,
      home: showIntro ? const _FirstLaunchIntro() : const HomeShell(),
    );
  }
}

/// Intro singkat yang hanya tampil pada pembukaan aplikasi pertama kali.
class _FirstLaunchIntro extends StatefulWidget {
  const _FirstLaunchIntro();

  @override
  State<_FirstLaunchIntro> createState() => _FirstLaunchIntroState();
}

class _FirstLaunchIntroState extends State<_FirstLaunchIntro>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _fade;
  late final Animation<double> _scale;
  Timer? _timer;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..forward();
    _fade = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic);
    _scale = Tween<double>(begin: 0.88, end: 1.0).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeOutBack),
    );
    _timer = Timer(const Duration(milliseconds: 1900), _finish);
  }

  Future<void> _finish() async {
    if (_navigated || !mounted) return;
    _navigated = true;
    _timer?.cancel();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('sv_intro_seen', true);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 520),
        pageBuilder: (_, _, _) => const HomeShell(),
        transitionsBuilder: (_, anim, secondaryAnim, child) {
          final whoosh = CurvedAnimation(
            parent: anim,
            curve: Curves.easeOutExpo,
          );
          return FadeTransition(
            opacity: whoosh,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.10),
                end: Offset.zero,
              ).animate(whoosh),
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.94, end: 1.0).animate(whoosh),
                child: child,
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _finish,
      child: Scaffold(
        backgroundColor: const Color(0xFF14213D),
        body: Center(
          child: FadeTransition(
            opacity: _fade,
            child: ScaleTransition(
              scale: _scale,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: Image.asset(
                      'assets/app_icon.png',
                      width: 116,
                      height: 116,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'SELF VOLTA',
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.8,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Pendamping Hidup Mandiri',
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Colors.white.withValues(alpha: 0.72),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// ScrollBehavior iOS: fisika memantul + tanpa overscroll-glow Android.
class _IosScroll extends MaterialScrollBehavior {
  const _IosScroll();
  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());
}
