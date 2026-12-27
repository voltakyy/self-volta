import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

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
  // Rekaman GPS yang terputus (app dibunuh sistem) dipulihkan dalam
  // keadaan jeda; user memilih Lanjut / Selesai di halaman Latihan.
  await ActivityRecorder.I.restoreCheckpoint();
  unawaited(AppState.I.syncData());
  runApp(const SelfVoltaApp());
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
  const SelfVoltaApp({super.key});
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
      home: const _IntroGate(child: HomeShell()),
    );
  }
}

/// Membungkus aplikasi agar intro vector V + petir 4,5 detik tampil
/// saat cold launch (dibuka dari keadaan mati / tidak tersimpan di RAM).
/// Saat dibuka kembali dari RAM/Recent Apps, langsung lanjut tanpa mengulang intro.
class _IntroGate extends StatefulWidget {
  final Widget child;
  const _IntroGate({required this.child});

  @override
  State<_IntroGate> createState() => _IntroGateState();
}

class _IntroGateState extends State<_IntroGate> with WidgetsBindingObserver {
  bool _show = true;
  bool _mountApp = false;
  Timer? _bgmDelay;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  void _syncBgm(bool active) {
    final st = AppState.I;
    if (active && st.bgmEnabled && !_show) {
      unawaited(
        AlarmAudio.startBgm(
          customUri: st.bgmCustomUri,
          volume: st.bgmVolume,
        ),
      );
    } else {
      unawaited(AlarmAudio.stopBgm());
    }
  }

  void _scheduleBgmAfterBeranda() {
    _bgmDelay?.cancel();
    // Tunggu seluruh animasi masuk Beranda (~2,4 dtk setelah tirai terbuka)
    // selesai dulu baru BGM mulai mengalun agar tidak tabrakan dengan SFX intro.
    _bgmDelay = Timer(const Duration(milliseconds: 2400), () {
      if (mounted && !_show) _syncBgm(true);
    });
  }

  @override
  void dispose() {
    _bgmDelay?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    unawaited(AlarmAudio.stopBgm());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _bgmDelay?.cancel();
      _syncBgm(false);
    } else if (state == AppLifecycleState.resumed) {
      if (!_show) _syncBgm(true);
    }
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      if (_mountApp || !_show)
        widget.child
      else
        const ColoredBox(color: Color(0xFF10203C)),
      if (_show)
        RepaintBoundary(
          child: _VectorLogoIntro(
            onRevealStart: () {
              if (mounted && !_mountApp) setState(() => _mountApp = true);
            },
            onDone: () {
              if (mounted) {
                setState(() {
                  _mountApp = true;
                  _show = false;
                });
                _scheduleBgmAfterBeranda();
              }
            },
          ),
        ),
    ],
  );
}

/// Intro sinematik 4,5 detik: vector huruf V menggambar diri → petir menyambar
/// ke tengah → terisi warna logo asli, bersinar & berdenyut → tirai terbelah.
/// Tanpa tombol skip & tanpa tap-to-skip.
class _VectorLogoIntro extends StatefulWidget {
  final VoidCallback onRevealStart;
  final VoidCallback onDone;
  const _VectorLogoIntro({
    required this.onRevealStart,
    required this.onDone,
  });

  @override
  State<_VectorLogoIntro> createState() => _VectorLogoIntroState();
}

class _VectorLogoIntroState extends State<_VectorLogoIntro>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  bool _revealed = false;
  bool _vPlayed = false;
  bool _boltPlayed = false;
  bool _curtainPlayed = false;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4500),
    )
      ..addListener(() {
        if (!_vPlayed && _ctrl.value >= 0.01) {
          _vPlayed = true;
          AlarmAudio.playSfx('sfx_intro_v');
        }
        if (!_boltPlayed && _ctrl.value >= 0.28) {
          _boltPlayed = true;
          AlarmAudio.playSfx('sfx_intro_bolt');
        }
        if (!_revealed && _ctrl.value >= 0.83) {
          _revealed = true;
          widget.onRevealStart();
        }
        if (!_curtainPlayed && _ctrl.value >= 0.85) {
          _curtainPlayed = true;
          AlarmAudio.playSfx('sfx_intro_curtain');
        }
      })
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed && !_done) {
          _done = true;
          widget.onDone();
        }
      })
      ..forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AbsorbPointer(
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (_, _) {
          final v = _ctrl.value;
          // 0.00 -> 0.34: garis energi huruf V menggambar diri
          final vDraw = Curves.easeInOutCubic.transform(
            (v / 0.34).clamp(0.0, 1.0),
          );
          // 0.28 -> 0.50: petir menyambar & menggambar dirinya di lengan kanan V
          final boltDraw = Curves.easeOutCubic.transform(
            ((v - 0.28) / 0.22).clamp(0.0, 1.0),
          );
          // 0.46 -> 0.62: isi warna penuh (fill) + flash kilatan petir
          final fillT = Curves.easeOutCubic.transform(
            ((v - 0.46) / 0.16).clamp(0.0, 1.0),
          );
          final flash = v >= 0.44 && v <= 0.58
              ? math.sin((v - 0.44) / 0.14 * math.pi)
              : 0.0;
          // 0.52 -> 0.88: glow + denyut organik 2x
          final pulseT = ((v - 0.52) / 0.36).clamp(0.0, 1.0);
          final breath = pulseT > 0
              ? math.sin(pulseT * math.pi * 4) *
                    math.pow(1.0 - pulseT * 0.3, 0.8)
              : 0.0;
          final logoScale = 1.0 + 0.06 * breath;
          final aura = (fillT * 0.30 + breath.abs() * 0.24).clamp(0.0, 0.56);
          // 0.52 -> 0.72: teks SELF VOLTA muncul halus
          final titleT = Curves.easeOutCubic.transform(
            ((v - 0.52) / 0.20).clamp(0.0, 1.0),
          );
          // 0.85 -> 1.00: tirai (curtain) terbelah membuka aplikasi di belakang
          final curtainT = Curves.easeInOutCubic.transform(
            ((v - 0.85) / 0.15).clamp(0.0, 1.0),
          );
          final contentOpacity = (1.0 - curtainT * 1.45).clamp(0.0, 1.0);

          return Stack(
            fit: StackFit.expand,
            children: [
              // Tirai kiri
              Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: 0.5,
                  heightFactor: 1.0,
                  child: SlideTransition(
                    position: AlwaysStoppedAnimation(
                      Offset(-1.02 * curtainT, 0.0),
                    ),
                    child: const ColoredBox(color: Color(0xFF10203C)),
                  ),
                ),
              ),
              // Tirai kanan
              Align(
                alignment: Alignment.centerRight,
                child: FractionallySizedBox(
                  widthFactor: 0.5,
                  heightFactor: 1.0,
                  child: SlideTransition(
                    position: AlwaysStoppedAnimation(
                      Offset(1.02 * curtainT, 0.0),
                    ),
                    child: const ColoredBox(color: Color(0xFF10203C)),
                  ),
                ),
              ),
              // Logo vector V + Petir + Aura + Judul
              Center(
                child: Opacity(
                  opacity: contentOpacity,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 240,
                        height: 240,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            if (aura > 0.01)
                              Container(
                                width: 220 * (0.86 + 0.20 * breath.abs()),
                                height: 220 * (0.86 + 0.20 * breath.abs()),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: RadialGradient(
                                    colors: [
                                      const Color(0xFFE9AF3A).withValues(
                                        alpha: (aura * 0.85 + flash * 0.35)
                                            .clamp(0.0, 0.85),
                                      ),
                                      const Color(0xFF14928B).withValues(
                                        alpha: aura * 0.55,
                                      ),
                                      const Color(0x00000000),
                                    ],
                                  ),
                                ),
                              ),
                            Transform.scale(
                              scale: logoScale,
                              child: SizedBox(
                                width: 176,
                                height: 176,
                                child: CustomPaint(
                                  painter: _VoltaLogoPainter(
                                    vDraw: vDraw,
                                    boltDraw: boltDraw,
                                    fillT: fillT,
                                    flash: flash,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Opacity(
                        opacity: titleT,
                        child: Transform.translate(
                          offset: Offset(0, 14 * (1 - titleT)),
                          child: Column(
                            children: [
                              const Text(
                                'SELF VOLTA',
                                style: TextStyle(
                                  fontFamily: 'Manrope',
                                  fontSize: 23,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 2.8,
                                  color: Colors.white,
                                  decoration: TextDecoration.none,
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
                                  decoration: TextDecoration.none,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Painter vector logo asli Self Volta (huruf V + petir kanan atas).
class _VoltaLogoPainter extends CustomPainter {
  final double vDraw;
  final double boltDraw;
  final double fillT;
  final double flash;
  const _VoltaLogoPainter({
    required this.vDraw,
    required this.boltDraw,
    required this.fillT,
    required this.flash,
  });

  Path _vPath(Size s) {
    final w = s.width, h = s.height;
    return Path()
      ..moveTo(w * 0.228, h * 0.330)
      ..lineTo(w * 0.495, h * 0.785)
      ..lineTo(w * 0.628, h * 0.562)
      ..lineTo(w * 0.580, h * 0.525)
      ..lineTo(w * 0.495, h * 0.665)
      ..lineTo(w * 0.305, h * 0.330)
      ..close();
  }

  Path _boltPath(Size s) {
    final w = s.width, h = s.height;
    return Path()
      ..moveTo(w * 0.688, h * 0.200)
      ..lineTo(w * 0.502, h * 0.482)
      ..lineTo(w * 0.585, h * 0.482)
      ..lineTo(w * 0.630, h * 0.556)
      ..lineTo(w * 0.745, h * 0.388)
      ..lineTo(w * 0.665, h * 0.388)
      ..close();
  }

  void _drawTrace(Canvas c, Path path, double t, Color color) {
    if (t <= 0) return;
    final metric = path.computeMetrics().first;
    final len = metric.length * t.clamp(0.0, 1.0);
    final sub = metric.extractPath(0, len);
    c
      ..drawPath(
        sub,
        Paint()
          ..color = color.withValues(alpha: 0.16)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 11.0
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      )
      ..drawPath(
        sub,
        Paint()
          ..color = color.withValues(alpha: 0.34)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6.2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      )
      ..drawPath(
        sub,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.0
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    // Titik energi di ujung goresan selama menggambar
    if (t < 0.99) {
      final tan = metric.getTangentForOffset(len);
      if (tan != null) {
        c
          ..drawCircle(
            tan.position,
            10,
            Paint()..color = Colors.white.withValues(alpha: 0.22),
          )
          ..drawCircle(
            tan.position,
            5.6,
            Paint()..color = Colors.white.withValues(alpha: 0.50),
          )
          ..drawCircle(tan.position, 3.0, Paint()..color = Colors.white);
      }
    }
  }

  @override
  void paint(Canvas c, Size s) {
    final v = _vPath(s);
    final b = _boltPath(s);
    const vColor = Color(0xFF14928B);
    const boltColor = Color(0xFFE9AF3A);

    // 1. Trace outline V & Petir
    if (fillT < 0.98) {
      _drawTrace(c, v, vDraw, vColor);
      _drawTrace(c, b, boltDraw, boltColor);
    }

    // 2. Fill warna logo asli secara halus setelah outline selesai
    if (fillT > 0) {
      c
        ..drawPath(v, Paint()..color = vColor.withValues(alpha: fillT))
        ..drawPath(b, Paint()..color = boltColor.withValues(alpha: fillT));
    }

    // 3. Kilatan petir putih singkat saat logo terkunci
    if (flash > 0.01) {
      c
        ..drawPath(
          b,
          Paint()..color = Colors.white.withValues(alpha: flash * 0.72),
        )
        ..drawPath(
          v,
          Paint()..color = Colors.white.withValues(alpha: flash * 0.25),
        );
    }
  }

  @override
  bool shouldRepaint(_VoltaLogoPainter o) =>
      o.vDraw != vDraw ||
      o.boltDraw != boltDraw ||
      o.fillT != fillT ||
      o.flash != flash;
}

/// ScrollBehavior iOS: fisika memantul + tanpa overscroll-glow Android.
class _IosScroll extends MaterialScrollBehavior {
  const _IosScroll();
  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());
}
