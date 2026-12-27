// Beranda SELF VOLTA — dashboard terang bergaya editorial.
//
// Susunan mengikuti mockup_beranda.html: header sapaan + XP, hero 2x2
// (jadwal sholat & cuaca nyata), lalu Pilar Harian (home/pilar.dart) serta
// kebiasaan, resep, dan tautan lain (home/bawah.dart).
// Data tetap nyata: jadwal sholat dari PrayerService, cuaca dari Open-Meteo,
// progres latihan/air/keuangan/study dari AppState.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data.dart';
import '../services/prayer_service.dart';
import '../services/weather_service.dart';
import '../store.dart';
import '../theme.dart';
import '../ui_kit.dart';
import '../widgets.dart';
import 'home/bawah.dart';
import 'home/pilar.dart';
import 'prayer_notif_sheet.dart';

const Color _canvas = Star.bg;
const Color _border = Paper.hair;
const Color _navy = Star.ink;
const Color _navyFill = Star.star;
const Color _slate = Star.mut;
const Color _amber = Star.star;
const Color _amberDark = Paper.amberInk;

/// Mode hero Beranda: dua kartu sejajar (2×2), kartu sholat melebar penuh
/// 4×2, atau kartu cuaca melebar penuh 4×2. Kartu yang tidak aktif digeser
/// keluar layar, bukan disembunyikan mendadak.
enum HeroBentoMode { split, prayer4x2, weather4x2 }

class HomePage extends StatefulWidget {
  final ValueChanged<String> onNavigate;

  const HomePage({super.key, required this.onNavigate});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin {
  HeroBentoMode _heroMode = HeroBentoMode.split;
  double _heroDragDx = 0;
  Timer? _clockTimer;
  late final AnimationController _wushhhController;
  late final Animation<double> _wushhhAnimation;

  @override
  void initState() {
    super.initState();
    _wushhhController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );
    _wushhhAnimation = CurvedAnimation(
      parent: _wushhhController,
      curve: Curves.easeOutCubic,
    );
    _wushhhController.forward(from: 0.0);

    // Orbit matahari/bulan dan hitung mundur sholat ikut berjalan tanpa
    // menunggu interaksi lain.
    _clockTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _wushhhController.dispose();
    _clockTimer?.cancel();
    super.dispose();
  }

  String _greeting(int hour) {
    if (hour >= 4 && hour < 11) return 'Selamat Pagi';
    if (hour >= 11 && hour < 15) return 'Selamat Siang';
    if (hour >= 15 && hour < 18) return 'Selamat Sore';
    return 'Selamat Malam';
  }

  String _dateKicker(DateTime now) =>
      '${HARI_ID[now.weekday]}, ${now.day} ${BULAN_ID[now.month]} '
              '${now.year}'
          .toUpperCase();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppState.I,
      builder: (context, _) {
        final now = DateTime.now();
        final st = AppState.I;
        final today = AppState.todayKey;
        final todayTasks = st.todos.where((t) => st.dateOf(t) == today).toList()
          ..sort((a, b) {
            if (a.done != b.done) return a.done ? 1 : -1;
            if (a.timeMin < 0 && b.timeMin >= 0) return 1;
            if (b.timeMin < 0 && a.timeMin >= 0) return -1;
            if (a.timeMin != b.timeMin) {
              return a.timeMin.compareTo(b.timeMin);
            }
            return b.pri.compareTo(a.pri);
          });
        final monthKey = '${now.year}-${now.month.toString().padLeft(2, '0')}';

        return ColoredBox(
          color: _canvas,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: ListView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(0, 10, 0, 36),
                children: [
                  _HomeEnter(index: 0, child: _inset(_header(now, st))),
                  const SizedBox(height: 14),
                  _HomeEnter(
                    index: 1,
                    child: _inset(
                      ListenableBuilder(
                        listenable: PrayerService.instance,
                        builder: (_, _) => _heroBento(now),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  PilarHarian(
                    now: now,
                    tasks: todayTasks,
                    onNavigate: widget.onNavigate,
                  ),
                  const SizedBox(height: 18),
                  _HomeEnter(
                    index: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _inset(const SectionTitle('Kebiasaan')),
                        const SizedBox(height: 4),
                        _inset(
                          HabitPanel(
                            now: now,
                            routineDays: st.routineDaysIn(monthKey),
                            onOpenTracker: () =>
                                _showRoutineSheet(context, monthKey),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _HomeEnter(
                    index: 4,
                    child: _inset(
                      MealSection(
                        now: now,
                        onAll: () => widget.onNavigate('planning'),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  _HomeEnter(
                    index: 5,
                    child: _inset(const SectionTitle('Lainnya')),
                  ),
                  const SizedBox(height: 4),
                  _inset(QuickLinks(onNavigate: widget.onNavigate)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _inset(Widget child) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: child,
  );

  // ---------------------------------------------------------------- header
  Widget _header(DateTime now, AppState st) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _dateKicker(now),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontFamily: 'Manrope',
            fontSize: 10.5,
            letterSpacing: 1.0,
            fontWeight: FontWeight.w700,
            color: _slate,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          _greeting(now.hour),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontFamily: 'Manrope',
            fontSize: 26,
            height: 1.08,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.9,
            color: _navy,
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------------ hero
  /// Hero bento 2×2 ↔ 4×2. Tinggi tetap 195 (ditambah ruang saat teks
  /// diperbesar) dan posisi kartu dianimasikan, jadi kartu benar-benar
  /// bergeser keluar layar seperti mockup — bukan sekadar ditukar.
  Widget _heroBento(DateTime now) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final heroHeight = 195 + (scale - 1).clamp(0.0, 1.0) * 51;
    final atmosphere = SkyAtmosphere.forTime(now);
    final celestial = _celestialPosition(now);

    return AnimatedBuilder(
      animation: _wushhhAnimation,
      builder: (context, _) {
        final animatedCelestial = (
          t: _wushhhAnimation.value * celestial.t,
          night: celestial.night,
        );

        return LayoutBuilder(
          builder: (context, constraints) {
            final totalWidth = constraints.maxWidth;
            final halfWidth = (totalWidth - 10) / 2;
            final prayerExpanded = _heroMode == HeroBentoMode.prayer4x2;
            final weatherExpanded = _heroMode == HeroBentoMode.weather4x2;
            final prayerLeft = weatherExpanded ? -totalWidth - 30.0 : 0.0;
            final weatherLeft = prayerExpanded
                ? totalWidth + 30.0
                : weatherExpanded
                ? 0.0
                : halfWidth + 10;
            final prayerWidth = prayerExpanded ? totalWidth : halfWidth;
            final weatherWidth = weatherExpanded ? totalWidth : halfWidth;

            return GestureDetector(
              key: const Key('hero-bento'),
              behavior: HitTestBehavior.translucent,
              onHorizontalDragStart: (_) => _heroDragDx = 0,
              onHorizontalDragUpdate: (d) => _heroDragDx += d.delta.dx,
              onHorizontalDragEnd: _onHeroDragEnd,
              child: SizedBox(
                height: heroHeight,
                child: Stack(
                  clipBehavior: Clip.hardEdge,
                  children: [
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 430),
                      curve: Curves.easeOutCubic,
                      left: prayerLeft,
                      top: 0,
                      width: prayerWidth,
                      height: heroHeight,
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOut,
                        opacity: weatherExpanded ? 0 : 1,
                        child: IgnorePointer(
                          ignoring: weatherExpanded,
                          child: _HomeEnter(
                            index: 1,
                            child: _prayerHero(
                              now,
                              heroHeight,
                              expanded: prayerExpanded,
                              celestial: animatedCelestial,
                              atmosphere: atmosphere,
                            ),
                          ),
                        ),
                      ),
                    ),
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 430),
                      curve: Curves.easeOutCubic,
                      left: weatherLeft,
                      top: 0,
                      width: weatherWidth,
                      height: heroHeight,
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOut,
                        opacity: prayerExpanded ? 0 : 1,
                        child: IgnorePointer(
                          ignoring: prayerExpanded,
                          child: _HomeEnter(
                            index: 2,
                            child: _WeatherHero(
                              height: heroHeight,
                              city: PrayerService.instance.selectedCity,
                              expanded: weatherExpanded,
                              celestial: animatedCelestial,
                              atmosphere: atmosphere,
                              onToggleMode: _toggleWeatherMode,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _togglePrayerMode() {
    iosTapBuzz();
    _setHeroMode(
      _heroMode == HeroBentoMode.prayer4x2
          ? HeroBentoMode.split
          : HeroBentoMode.prayer4x2,
    );
  }

  void _toggleWeatherMode() {
    iosTapBuzz();
    _setHeroMode(
      _heroMode == HeroBentoMode.weather4x2
          ? HeroBentoMode.split
          : HeroBentoMode.weather4x2,
    );
  }

  void _setHeroMode(HeroBentoMode mode) {
    if (_heroMode == mode) return;
    setState(() => _heroMode = mode);
    _wushhhController.forward(from: 0.0);
  }

  /// Swipe kiri menarik kartu cuaca (kanan) melebar; swipe kanan menarik
  /// kartu sholat (kiri) melebar. Saat sudah melebar, swipe apa pun menutup.
  void _onHeroDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    final dx = _heroDragDx;
    _heroDragDx = 0;
    if (_heroMode != HeroBentoMode.split) {
      if (dx.abs() > 36 || velocity.abs() > 240) {
        _setHeroMode(HeroBentoMode.split);
      }
      return;
    }
    if (dx < -56 || velocity < -380) {
      _setHeroMode(HeroBentoMode.weather4x2);
    } else if (dx > 56 || velocity > 380) {
      _setHeroMode(HeroBentoMode.prayer4x2);
    }
  }

  /// Posisi 0..1 siklus langit + status malam mengikuti siklus astronomis presisi
  /// dari mockup_beranda.html (Terbit ~05.07, Terbenam ~17.37, Isya ~18.51).
  ({double t, bool night}) _celestialPosition(DateTime now) {
    final minutes = now.hour * 60 + now.minute;
    const sunrise = 307; // 05:07
    const sunset = 1057; // 17:37
    const isya = 1131; // 18:51

    if (minutes >= sunrise && minutes <= sunset) {
      return (
        t: ((minutes - sunrise) / (sunset - sunrise)).clamp(0.0, 1.0),
        night: false,
      );
    } else {
      final nightMinutes = minutes >= isya
          ? minutes - isya
          : 1440 - isya + minutes;
      return (
        t: (nightMinutes / 616.0).clamp(0.0, 1.0),
        night: true,
      );
    }
  }

  Widget _prayerHero(
    DateTime now,
    double height, {
    required bool expanded,
    required ({double t, bool night}) celestial,
    required SkyAtmosphere atmosphere,
  }) {
    final ps = PrayerService.instance;
    final sched = ps.getTodaySchedule();
    final current = ps.now;
    final city = ps.selectedCity.name.split(' (').first.split(' /').first;
    final next = _nextWajib(sched, current);
    final prev = _previousWajib(sched, next, current);
    final totalSec = next.at.difference(prev.at).inSeconds;
    final elapsedSec = current.difference(prev.at).inSeconds;
    final progress = totalSec <= 0
        ? 0.0
        : (elapsedSec / totalSec).clamp(0.0, 1.0);
    final rem = next.at.difference(current);
    final remText = rem.isNegative
        ? 'sekarang'
        : rem.inHours > 0
        ? '${rem.inHours}j ${rem.inMinutes % 60}m'
        : '${rem.inMinutes} mnt';
    final wajib = _wajibList(sched);
    final activeIndex = wajib.indexWhere((p) => p.name == next.name);

    return Container(
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: atmosphere.borderColor),
        gradient: atmosphere.gradient,
        boxShadow: [
          BoxShadow(
            color: atmosphere.gradient.colors.first.withValues(alpha: .25),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(
            painter: _SkyPainter(t: celestial.t, atmosphere: atmosphere),
          ),
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.5,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 10, 11),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                switchInCurve: Curves.easeOut,
                switchOutCurve: Curves.easeIn,
                child: expanded
                    ? _prayerExpandedBody(
                        city: city,
                        sched: sched,
                        next: next,
                        progress: progress,
                        wajib: wajib,
                      )
                    : _prayerCompactBody(
                        city: city,
                        next: next,
                        remText: remText,
                        progress: progress,
                        wajib: wajib,
                        activeIndex: activeIndex,
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _prayerTopBar(String city, {required bool expanded}) {
    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: () => _showCitySelector(context),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  const Icon(
                    Icons.location_on_rounded,
                    size: 11,
                    color: Color(0xCCFFFFFF),
                  ),
                  const SizedBox(width: 3),
                  Flexible(
                    child: Text(
                      city,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        color: Color(0xE6FFFFFF),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        _heroCircleButton(
          Icons.notifications_none_rounded,
          'Pengingat sholat',
          () {
            iosTapBuzz();
            showPrayerNotifSheet(context);
          },
        ),
        const SizedBox(width: 4),
        _heroCircleButton(
          expanded ? Icons.close_rounded : Icons.chevron_right_rounded,
          expanded ? 'Tutup jadwal sholat' : 'Perluas jadwal sholat',
          _togglePrayerMode,
          key: const Key('hero-prayer-mode'),
        ),
      ],
    );
  }

  Widget _prayerCompactBody({
    required String city,
    required _PrayerPoint next,
    required String remText,
    required double progress,
    required List<_PrayerPoint> wajib,
    required int activeIndex,
  }) {
    return Column(
      key: const ValueKey('prayer-compact'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _prayerTopBar(city, expanded: false),
        const Spacer(),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _showPrayerScheduleSheet,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        next.name,
                        maxLines: 1,
                        style: const TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 15,
                          height: 1.1,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.3,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        next.time,
                        maxLines: 1,
                        style: const TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 25,
                          height: 1.0,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.8,
                          color: Colors.white,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(999),
                      border:
                          Border.all(color: Colors.white.withValues(alpha: 0.22)),
                    ),
                    child: Text(
                      '$remText lagi',
                      maxLines: 1,
                      style: const TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 8.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const Spacer(),
        Container(
          padding: const EdgeInsets.only(top: 4),
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: Colors.white.withValues(alpha: 0.15)),
            ),
          ),
          child: Row(
            children: [
              for (var i = 0; i < wajib.length; i++) ...[
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  width: i == activeIndex ? 7.5 : 5,
                  height: i == activeIndex ? 7.5 : 5,
                  decoration: BoxDecoration(
                    color: i == activeIndex
                        ? const Color(0xFFFBBF24)
                        : Colors.white.withValues(alpha: 0.4),
                    shape: BoxShape.circle,
                    border: i == activeIndex
                        ? Border.all(
                            color: const Color(0xFFFDE68A),
                            width: 1.5,
                          )
                        : null,
                    boxShadow: i == activeIndex
                        ? [
                            BoxShadow(
                              color: const Color(0xFFFBBF24)
                                  .withValues(alpha: 0.6),
                              blurRadius: 4,
                            ),
                          ]
                        : null,
                  ),
                ),
                if (i < wajib.length - 1) const SizedBox(width: 4),
              ],
              const Spacer(),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    'Jadwal Sholat',
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 8,
                      fontWeight: FontWeight.w600,
                      color: Colors.white.withValues(alpha: 0.75),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _prayerExpandedBody({
    required String city,
    required PrayerSchedule sched,
    required _PrayerPoint next,
    required double progress,
    required List<_PrayerPoint> wajib,
  }) {
    return Column(
      key: const ValueKey('prayer-expanded'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _prayerTopBar(city, expanded: true),
        const SizedBox(height: 7),
        Row(
          children: [
            for (var i = 0; i < wajib.length; i++) ...[
              Expanded(
                child: _prayerGridCell(
                  wajib[i],
                  active: wajib[i].name == next.name,
                ),
              ),
              if (i < wajib.length - 1) const SizedBox(width: 3),
            ],
          ],
        ),
        const Spacer(),
        Center(child: _prayerSunnahPill(sched)),
        const SizedBox(height: 7),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 3,
            backgroundColor: Colors.white.withValues(alpha: .24),
            valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
          ),
        ),
      ],
    );
  }

  Widget _prayerGridCell(_PrayerPoint p, {required bool active}) {
    return Container(
      padding: const EdgeInsets.fromLTRB(2, 5, 2, 5),
      decoration: BoxDecoration(
        color: active ? const Color(0x73000000) : const Color(0x33000000),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(
          color: active ? const Color(0xCCFBBF24) : const Color(0x1FFFFFFF),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (active) ...[
                  Container(
                    width: 3,
                    height: 3,
                    decoration: const BoxDecoration(
                      color: Star.workoutBright,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 3),
                ],
                Text(
                  p.name,
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 8.5,
                    fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                    color: active
                        ? const Color(0xFFFDE68A)
                        : const Color(0xCCFFFFFF),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              p.time,
              maxLines: 1,
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 11.5,
                height: 1.0,
                fontWeight: FontWeight.w800,
                color: active ? const Color(0xFFFDE68A) : Colors.white,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _prayerSunnahPill(PrayerSchedule sched) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0x59000000),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0x1FFFFFFF)),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _sunnahText('Imsak', sched.imsak, const Color(0xFFE2E8F0)),
            const Text(
              '  ·  ',
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 8.5,
                color: Color(0x4DFFFFFF),
              ),
            ),
            _sunnahText('Terbit', sched.terbit, const Color(0xFFFDE68A)),
            const Text(
              '  ·  ',
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 8.5,
                color: Color(0x4DFFFFFF),
              ),
            ),
            _sunnahText('Dhuha', sched.dhuha, const Color(0xFFBAE6FD)),
          ],
        ),
      ),
    );
  }

  Widget _sunnahText(String label, String time, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$label ',
          style: const TextStyle(
            fontFamily: 'Manrope',
            fontSize: 8.5,
            fontWeight: FontWeight.w500,
            color: Color(0xB3FFFFFF),
          ),
        ),
        Text(
          time,
          style: TextStyle(
            fontFamily: 'Manrope',
            fontSize: 8.5,
            fontWeight: FontWeight.w800,
            color: color,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  Widget _heroCircleButton(
    IconData icon,
    String tooltip,
    VoidCallback onTap, {
    Key? key,
    double size = 24,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        key: key,
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .16),
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0x33FFFFFF)),
          ),
          child: Icon(icon, size: size * .58, color: Colors.white),
        ),
      ),
    );
  }

  void _showPrayerScheduleSheet() {
    iosTapBuzz();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
          decoration: const BoxDecoration(
            color: Star.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
          ),
          child: SafeArea(
            top: false,
            child: ListenableBuilder(
              listenable: PrayerService.instance,
              builder: (_, _) {
                final ps = PrayerService.instance;
                final sched = ps.getTodaySchedule();
                final city = ps.selectedCity.name
                    .split(' (')
                    .first
                    .split(' /')
                    .first;
                final next = _nextWajib(sched, ps.now);
                final rows = [
                  ('Imsak', sched.imsak),
                  ('Subuh', sched.subuh),
                  ('Terbit', sched.terbit),
                  ('Dhuha', sched.dhuha),
                  ('Dzuhur', sched.dzuhur),
                  ('Ashar', sched.ashar),
                  ('Maghrib', sched.maghrib),
                  ('Isya', sched.isya),
                ];
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: _border,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Jadwal sholat hari ini',
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                        color: _navy,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$city · dihitung astronomis (Kemenag RI)',
                      style: const TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 11.5,
                        color: _slate,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Star.waterSoft,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFA5F3FC)),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.mosque_rounded,
                            size: 20,
                            color: Star.water,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Berikutnya: ${next.name} ${next.time}',
                              style: const TextStyle(
                                fontFamily: 'Manrope',
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF155E75),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    for (var i = 0; i < rows.length; i += 2)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          children: [
                            Expanded(
                              child: _prayerSheetCell(
                                rows[i].$1,
                                rows[i].$2,
                                active: rows[i].$1 == next.name,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: i + 1 < rows.length
                                  ? _prayerSheetCell(
                                      rows[i + 1].$1,
                                      rows[i + 1].$2,
                                      active: rows[i + 1].$1 == next.name,
                                    )
                                  : const SizedBox.shrink(),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          iosTapBuzz();
                          Navigator.pop(ctx);
                          showPrayerNotifSheet(context);
                        },
                        icon: const Icon(
                          Icons.notifications_active_outlined,
                          size: 18,
                        ),
                        label: const Text('Atur pengingat sholat'),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _prayerSheetCell(String label, String time, {required bool active}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: active ? Star.workoutSoft : Star.fill,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: active ? const Color(0xFFFDE68A) : Star.lineSoft,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 11,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: active ? const Color(0xFF92400E) : _slate,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            time,
            style: TextStyle(
              fontFamily: 'Manrope',
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: active ? const Color(0xFF92400E) : _navy,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------------------- sheets
  void _showCitySelector(BuildContext context) {
    iosTapBuzz();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.76,
          ),
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 22),
          decoration: const BoxDecoration(
            color: Star.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: _border,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Pilih kota sholat',
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: _navy,
                ),
              ),
              const SizedBox(height: 3),
              const Text(
                'Jadwal dihitung astronomis, standar Kemenag RI.',
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 11.5,
                  color: _slate,
                ),
              ),
              const SizedBox(height: 10),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: kIndonesianCities.length,
                  itemBuilder: (_, i) {
                    final city = kIndonesianCities[i];
                    final selected =
                        city.name == PrayerService.instance.selectedCity.name;
                    return ListTile(
                      dense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                      leading: Icon(
                        selected
                            ? Icons.check_circle_rounded
                            : Icons.location_on_outlined,
                        size: 19,
                        color: selected ? _navy : _slate,
                      ),
                      title: Text(
                        city.name,
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 13,
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: _navy,
                        ),
                      ),
                      onTap: () {
                        iosTapBuzz();
                        PrayerService.instance.setCity(city);
                        Navigator.pop(ctx);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showRoutineSheet(BuildContext context, String monthKey) {
    iosTapBuzz();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _RoutineSheet(initialMonth: monthKey),
    );
  }
}

// ---------------------------------------------------------------- data kecil
class _PrayerPoint {
  final String name;
  final String time;
  final DateTime at;

  const _PrayerPoint({
    required this.name,
    required this.time,
    required this.at,
  });
}

List<_PrayerPoint> _wajibList(PrayerSchedule s) => [
  _PrayerPoint(name: 'Subuh', time: s.subuh, at: s.subuhTime),
  _PrayerPoint(name: 'Dzuhur', time: s.dzuhur, at: s.dzuhurTime),
  _PrayerPoint(name: 'Ashar', time: s.ashar, at: s.asharTime),
  _PrayerPoint(name: 'Maghrib', time: s.maghrib, at: s.maghribTime),
  _PrayerPoint(name: 'Isya', time: s.isya, at: s.isyaTime),
];

_PrayerPoint _nextWajib(PrayerSchedule s, DateTime now) {
  for (final p in _wajibList(s)) {
    if (p.at.isAfter(now)) return p;
  }
  final tomorrow = PrayerService.instance.getTodaySchedule(
    now.add(const Duration(days: 1)),
  );
  return _PrayerPoint(
    name: 'Subuh',
    time: tomorrow.subuh,
    at: tomorrow.subuhTime,
  );
}

_PrayerPoint _previousWajib(PrayerSchedule s, _PrayerPoint next, DateTime now) {
  if (next.name == 'Subuh' && next.at.day != now.day) {
    return _PrayerPoint(name: 'Isya', time: s.isya, at: s.isyaTime);
  }
  final list = _wajibList(s);
  final i = list.indexWhere((p) => p.name == next.name);
  if (i <= 0) {
    final yesterday = PrayerService.instance.getTodaySchedule(
      now.subtract(const Duration(days: 1)),
    );
    return _PrayerPoint(
      name: 'Isya',
      time: yesterday.isya,
      at: yesterday.isyaTime,
    );
  }
  return list[i - 1];
}

// ------------------------------------------------------------- routine sheet
class _RoutineSheet extends StatefulWidget {
  final String initialMonth; // yyyy-MM

  const _RoutineSheet({required this.initialMonth});

  @override
  State<_RoutineSheet> createState() => _RoutineSheetState();
}

class _RoutineSheetState extends State<_RoutineSheet> {
  late int _year;
  late int _month;
  int? _selectedDay;

  static const _bulan = [
    '',
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  static const _hari = ['', 'Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];

  @override
  void initState() {
    super.initState();
    final parts = widget.initialMonth.split('-');
    _year = int.tryParse(parts[0]) ?? DateTime.now().year;
    _month =
        int.tryParse(parts.length > 1 ? parts[1] : '') ?? DateTime.now().month;
  }

  void _go(int delta) {
    setState(() {
      _month += delta;
      if (_month < 1) {
        _month = 12;
        _year--;
      } else if (_month > 12) {
        _month = 1;
        _year++;
      }
      _selectedDay = null;
    });
  }

  String get _key => '$_year-${_month.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final marks = AppState.I.routineMarksIn(_key);
    final days = <int, List<RoutineMark>>{};
    for (final m in marks) {
      final d = int.tryParse(m.date.substring(8, 10)) ?? 0;
      if (d > 0) (days[d] ??= []).add(m);
    }
    final totalDays = DateTime(_year, _month + 1, 0).day;
    final firstWeekday = DateTime(_year, _month, 1).weekday; // 1=Senin
    final selectedMarks = _selectedDay == null
        ? const <RoutineMark>[]
        : (days[_selectedDay!] ?? const <RoutineMark>[]);

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.88,
      ),
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
      decoration: const BoxDecoration(
        color: Star.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: _border,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Rutinitas bulanan',
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                  color: _navy,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${marks.length} catatan · ${days.length} hari tuntas',
                style: const TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 11.5,
                  color: _slate,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  IconButton(
                    onPressed: () => _go(-1),
                    icon: const Icon(Icons.chevron_left_rounded, color: _navy),
                  ),
                  Expanded(
                    child: Text(
                      '${_bulan[_month]} $_year',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: _navy,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => _go(1),
                    icon: const Icon(Icons.chevron_right_rounded, color: _navy),
                  ),
                ],
              ),
              Row(
                children: [
                  for (final h in _hari.skip(1))
                    Expanded(
                      child: Text(
                        h,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                          color: _slate,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: (firstWeekday - 1) + totalDays,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisExtent:
                      38 + (MediaQuery.textScalerOf(context).scale(1) - 1) * 12,
                ),
                itemBuilder: (_, i) {
                  final day = i - (firstWeekday - 1) + 1;
                  if (day < 1 || day > totalDays) {
                    return const SizedBox.shrink();
                  }
                  final done = days.containsKey(day);
                  final selected = _selectedDay == day;
                  return InkWell(
                    onTap: done
                        ? () => setState(
                            () => _selectedDay = selected ? null : day,
                          )
                        : null,
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      margin: const EdgeInsets.all(2),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: selected
                            ? _navyFill
                            : done
                            ? _amber.withValues(alpha: 0.16)
                            : null,
                        borderRadius: BorderRadius.circular(8),
                        border: selected
                            ? null
                            : done
                            ? Border.all(color: _amber)
                            : null,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '$day',
                            style: TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 11,
                              fontWeight: done
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: selected
                                  ? Star.onAccent
                                  : done
                                  ? _navy
                                  : _slate,
                            ),
                          ),
                          if (done)
                            Container(
                              width: 3,
                              height: 3,
                              margin: const EdgeInsets.only(top: 1),
                              decoration: BoxDecoration(
                                color: selected ? Star.surface : _amberDark,
                                shape: BoxShape.circle,
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
              if (_selectedDay != null && selectedMarks.isNotEmpty) ...[
                Text(
                  '$_selectedDay ${_bulan[_month]} $_year',
                  style: const TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: _slate,
                  ),
                ),
                const SizedBox(height: 4),
                for (final m in selectedMarks)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.check_circle_rounded,
                          size: 15,
                          color: _amberDark,
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            m.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 12.5,
                              color: _navy,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 8),
              ],
              if (marks.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: Neu.raised(r: 12, d: 3),
                  child: const Text(
                    'Tandai tugas sebagai rutinitas atau selesaikan alarm untuk mulai mencatat bulan ini.',
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 12,
                      height: 1.4,
                      color: _slate,
                    ),
                  ),
                ),
              const SizedBox(height: 6),
              const Text(
                'Rutinitas bulanan: aktifkan di editor tugas. Alarm layar penuh otomatis mencatatnya saat tugas selesai.',
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 11.5,
                  height: 1.5,
                  color: _slate,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kartu cuaca hero. Memuat data nyata dari Open-Meteo sesuai kota sholat.
class _WeatherHero extends StatefulWidget {
  final double height;
  final CityLocation city;
  final bool expanded;
  final ({double t, bool night}) celestial;
  final SkyAtmosphere atmosphere;
  final VoidCallback onToggleMode;

  const _WeatherHero({
    required this.height,
    required this.city,
    required this.expanded,
    required this.celestial,
    required this.atmosphere,
    required this.onToggleMode,
  });

  @override
  State<_WeatherHero> createState() => _WeatherHeroState();
}

class _WeatherHeroState extends State<_WeatherHero> {
  WeatherSnapshot? _data;
  bool _loading = true;
  String? _error;
  String _cityKey = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant _WeatherHero oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.city.name != widget.city.name) _load();
  }

  Future<void> _load() async {
    final key = widget.city.name;
    setState(() {
      _cityKey = key;
      _loading = true;
      _error = null;
    });
    try {
      final data = await WeatherService.fetch(widget.city);
      if (!mounted || _cityKey != key) return;
      setState(() {
        _data = data;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || _cityKey != key) return;
      setState(() {
        _loading = false;
        _error = 'Cuaca tidak tersedia';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final city = widget.city.name.split(' (').first.split(' /').first;
    return Container(
      height: widget.height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: widget.atmosphere.borderColor),
        gradient: widget.atmosphere.gradient,
        boxShadow: [
          BoxShadow(
            color: widget.atmosphere.gradient.colors.first.withValues(alpha: .25),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(
            painter: _SkyPainter(
              t: widget.celestial.t,
              atmosphere: widget.atmosphere,
            ),
          ),
          const ColoredBox(color: Color(0x73020617)),
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.5,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 10, 11),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _weatherTopBar(city),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      switchInCurve: Curves.easeOut,
                      switchOutCurve: Curves.easeIn,
                      child: widget.expanded
                          ? _weatherExpandedBody()
                          : _weatherCompactBody(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _weatherTopBar(String city) {
    return Row(
      children: [
        const Icon(
          Icons.wb_sunny_outlined,
          size: 12,
          color: Color(0xFFFFE08A),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            widget.expanded ? 'CUACA · ${city.toUpperCase()}' : 'CUACA',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Manrope',
              fontSize: 8,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w800,
              color: Color(0xCCFFFFFF),
            ),
          ),
        ),
        if (!_loading)
          Tooltip(
            message: 'Muat ulang cuaca',
            child: InkWell(
              onTap: _load,
              borderRadius: BorderRadius.circular(999),
              child: Padding(
                padding: const EdgeInsets.all(3),
                child: Icon(
                  Icons.refresh_rounded,
                  size: 13,
                  color: Colors.white.withValues(alpha: .78),
                ),
              ),
            ),
          ),
        const SizedBox(width: 3),
        Tooltip(
          message: widget.expanded ? 'Tutup cuaca' : 'Perluas cuaca',
          child: InkWell(
            key: const Key('hero-weather-mode'),
            onTap: widget.onToggleMode,
            borderRadius: BorderRadius.circular(999),
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .16),
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0x33FFFFFF)),
              ),
              child: Icon(
                widget.expanded
                    ? Icons.close_rounded
                    : Icons.chevron_left_rounded,
                size: 14,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _weatherCompactBody() {
    return Column(
      key: const ValueKey('weather-compact'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Spacer(),
        if (_loading)
          _weatherLoading()
        else if (_error != null)
          _weatherError()
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '${_data!.temperatureC.round()}°C',
                style: const TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 26,
                  height: 1.0,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -1.0,
                  color: Colors.white,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  WeatherService.label(_data!.code, rainChance: _data!.rainChance),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFFBAE6FD),
                  ),
                ),
              ),
            ],
          ),
        const Spacer(),
        if (_data != null) ...[
          Row(
            children: [
              Expanded(
                child: _weatherPill(
                  'Lembap',
                  '${_data!.humidity}%',
                  emoji: '💧',
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: _weatherPill(
                  'Hujan',
                  '${_data!.rainChance}%',
                  emoji: '🌧️',
                  labelColor: const Color(0xFF67E8F9),
                  valueColor: const Color(0xFFA5F3FC),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: _weatherPill(
                  'Angin',
                  '${_data!.windKph.round()}km/j',
                  emoji: '💨',
                  labelColor: const Color(0xFF6EE7B7),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: _weatherPill(
                  'UV',
                  '${_data!.uvIndex.round()}',
                  emoji: '☀️',
                  labelColor: const Color(0xFFFCD34D),
                  valueColor: const Color(0xFFFCD34D),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Container(
            padding: const EdgeInsets.only(top: 4),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: Colors.white.withValues(alpha: 0.15)),
              ),
            ),
            child: Row(
              children: [
                if (_data!.hours.length >= 2) ...[
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text:
                                  '${_data!.hours[0].at.hour.toString().padLeft(2, '0')}:00 ',
                            ),
                            TextSpan(
                              text: '${_data!.hours[0].temperatureC.round()}°',
                              style: const TextStyle(
                                color: Color(0xFFFDE68A),
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const TextSpan(text: ' · '),
                            TextSpan(
                              text:
                                  '${_data!.hours[1].at.hour.toString().padLeft(2, '0')}:00 ',
                            ),
                            TextSpan(
                              text: '${_data!.hours[1].temperatureC.round()}°',
                              style: const TextStyle(
                                color: Color(0xFFFDBA74),
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        style: const TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 8.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                ],
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      'Perkiraan Cuaca',
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 8,
                        fontWeight: FontWeight.w500,
                        color: Colors.white.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _weatherPill(
    String label,
    String value, {
    String? emoji,
    Color? labelColor,
    Color? valueColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.32),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (emoji != null) ...[
              Text(
                emoji,
                style: const TextStyle(fontSize: 8.5),
              ),
              const SizedBox(width: 3),
            ],
            Text(
              label,
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 8.5,
                fontWeight: FontWeight.w700,
                color: labelColor ?? Colors.white.withValues(alpha: 0.75),
              ),
            ),
            const SizedBox(width: 5),
            Text(
              value,
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 8.5,
                fontWeight: FontWeight.w800,
                color: valueColor ?? Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _weatherExpandedBody() {
    return Column(
      key: const ValueKey('weather-expanded'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Spacer(),
        if (_loading)
          _weatherLoading()
        else if (_error != null)
          _weatherError()
        else ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        '${_data!.temperatureC.round()}°',
                        style: const TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 24,
                          height: 1.0,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.8,
                          color: Colors.white,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        WeatherService.label(_data!.code, rainChance: _data!.rainChance),
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 8.5,
                          fontWeight: FontWeight.w800,
                          color: Colors.white.withValues(alpha: .84),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: const Color(0x26FFFFFF),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: const Color(0x1FFFFFFF)),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'Terasa ${_data!.feelsLikeC.round()}°C',
                    maxLines: 1,
                    style: const TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 8,
                      fontWeight: FontWeight.w800,
                      color: Color(0xE6FFFFFF),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: _weatherMetric(
                  'Lembap',
                  '${_data!.humidity}%',
                  dense: true,
                ),
              ),
              const SizedBox(width: 3),
              Expanded(
                child: _weatherMetric(
                  'Hujan',
                  '${_data!.rainChance}%',
                  dense: true,
                ),
              ),
              const SizedBox(width: 3),
              Expanded(
                child: _weatherMetric(
                  'Angin',
                  '${_data!.windKph.round()} km/j',
                  dense: true,
                ),
              ),
              const SizedBox(width: 3),
              Expanded(
                child: _weatherMetric(
                  'UV',
                  '${_data!.uvIndex.round()}',
                  dense: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          if (_data!.hours.isNotEmpty)
            Row(
              children: [
                for (var i = 0; i < _data!.hours.take(6).length; i++) ...[
                  Expanded(
                    child: _weatherHourCell(
                      _data!.hours[i],
                      highlighted: i == 0,
                    ),
                  ),
                  if (i < _data!.hours.take(6).length - 1)
                    const SizedBox(width: 2),
                ],
              ],
            ),
          const Spacer(),
          Center(child: _weatherExtraPill()),
        ],
      ],
    );
  }

  Widget _weatherLoading() {
    final skColor = Colors.white.withValues(alpha: .28);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SkeletonBox(width: 64, height: 24, radius: 7, color: skColor),
        const SizedBox(height: 6),
        SkeletonBox(width: 96, height: 10, radius: 5, color: skColor),
        const SizedBox(height: 10),
        Row(
          children: [
            SkeletonBox(width: 28, height: 18, radius: 5, color: skColor),
            const SizedBox(width: 6),
            SkeletonBox(width: 28, height: 18, radius: 5, color: skColor),
            const SizedBox(width: 6),
            SkeletonBox(width: 28, height: 18, radius: 5, color: skColor),
          ],
        ),
      ],
    );
  }

  Widget _weatherError() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            _error!,
            style: const TextStyle(
              fontFamily: 'Manrope',
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          'Ketuk ikon segarkan untuk coba lagi',
          style: TextStyle(
            fontFamily: 'Manrope',
            fontSize: 8.5,
            color: Colors.white.withValues(alpha: .7),
          ),
        ),
      ],
    );
  }

  Widget _weatherHourCell(WeatherHour h, {required bool highlighted}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 1, vertical: 4),
      decoration: BoxDecoration(
        color: highlighted ? const Color(0x6622D3EE) : const Color(0x1FFFFFFF),
        borderRadius: BorderRadius.circular(8),
        border: highlighted
            ? Border.all(color: const Color(0x6638BDF8))
            : null,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${h.at.hour.toString().padLeft(2, '0')}.00',
              maxLines: 1,
              style: const TextStyle(
                fontFamily: 'Manrope',
                fontSize: 7.5,
                fontWeight: FontWeight.w600,
                color: Color(0xB3FFFFFF),
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 2),
          Icon(_weatherIcon(h.code), size: 12, color: _weatherIconColor(h.code)),
          const SizedBox(height: 1),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${h.temperatureC.round()}°',
              maxLines: 1,
              style: const TextStyle(
                fontFamily: 'Manrope',
                fontSize: 9.5,
                height: 1.0,
                fontWeight: FontWeight.w800,
                color: Color(0xFFFDE68A),
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _weatherExtraPill() {
    final data = _data!;
    final aqi = data.aqi;
    final pressure = data.pressureHpa > 0
        ? '${data.pressureHpa.round()} hPa'
        : '—';
    final aqiText = aqi == null
        ? '—'
        : '$aqi ${WeatherService.aqiLabel(aqi)}';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0x59000000),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0x1FFFFFFF)),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Tekanan ',
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 8.5,
                fontWeight: FontWeight.w500,
                color: Color(0xB3FFFFFF),
              ),
            ),
            Text(
              pressure,
              style: const TextStyle(
                fontFamily: 'Manrope',
                fontSize: 8.5,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            const Text(
              '  ·  ',
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 8.5,
                color: Color(0x4DFFFFFF),
              ),
            ),
            const Text(
              'AQI ',
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 8.5,
                fontWeight: FontWeight.w500,
                color: Color(0xB3FFFFFF),
              ),
            ),
            Text(
              aqiText,
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 8.5,
                fontWeight: FontWeight.w800,
                color: _aqiColor(aqi),
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _aqiColor(int? aqi) {
    if (aqi == null) return const Color(0xB3FFFFFF);
    if (aqi <= 50) return const Color(0xFF6EE7B7);
    if (aqi <= 100) return const Color(0xFFFDE68A);
    if (aqi <= 150) return const Color(0xFFFDBA74);
    return const Color(0xFFFCA5A5);
  }

  IconData _weatherIcon(int code) => switch (code) {
    0 || 1 => Icons.wb_sunny_rounded,
    2 => Icons.wb_cloudy_rounded,
    3 => Icons.cloud_rounded,
    45 || 48 => Icons.foggy,
    51 || 53 || 55 || 56 || 57 => Icons.grain_rounded,
    61 || 63 || 65 || 66 || 67 => Icons.water_drop_rounded,
    71 || 73 || 75 || 77 || 85 || 86 => Icons.ac_unit_rounded,
    80 || 81 || 82 => Icons.umbrella_rounded,
    95 || 96 || 99 => Icons.thunderstorm_rounded,
    _ => Icons.cloud_rounded,
  };

  Color _weatherIconColor(int code) => switch (code) {
    0 || 1 => const Color(0xFFFFE08A),
    51 || 53 || 55 || 56 || 57 || 61 || 63 || 65 ||
    80 || 81 || 82 =>
      const Color(0xFFA5F3FC),
    71 || 73 || 75 || 77 || 85 || 86 => const Color(0xFFE0F2FE),
    95 || 96 || 99 => const Color(0xFFFDE68A),
    _ => const Color(0xE6FFFFFF),
  };

  Widget _weatherMetric(String label, String value, {bool dense = false}) {
    if (dense) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0x33000000),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0x1FFFFFFF)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 7,
                  fontWeight: FontWeight.w600,
                  color: Colors.white.withValues(alpha: .65),
                ),
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                maxLines: 1,
                style: const TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0x33000000),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0x1FFFFFFF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Manrope',
              fontSize: 7,
              fontWeight: FontWeight.w600,
              color: Colors.white.withValues(alpha: .65),
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: const TextStyle(
                fontFamily: 'Manrope',
                fontSize: 9,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Model atmosfer siklus langit 24 jam (Fajar, Siang, Sore, Malam)
/// diselaraskan 100% dengan mockup_beranda.html.
class SkyAtmosphere {
  final LinearGradient gradient;
  final Color borderColor;
  final Color backHill;
  final Color frontHill;
  final double starsOpacity;
  final bool isNight;
  final List<Color> celestialColors;
  final Color celestialHalo;
  final String conditionName;
  final String iconEmoji;

  const SkyAtmosphere({
    required this.gradient,
    required this.borderColor,
    required this.backHill,
    required this.frontHill,
    required this.starsOpacity,
    required this.isNight,
    required this.celestialColors,
    required this.celestialHalo,
    required this.conditionName,
    required this.iconEmoji,
  });

  static SkyAtmosphere forTime(DateTime now) {
    final minutes = now.hour * 60 + now.minute;
    // Fajar / Subuh (04.00–06.00, 240–360 min)
    if (minutes >= 240 && minutes < 360) {
      return const SkyAtmosphere(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF1E1B4B),
            Color(0xFF312E81),
            Color(0xFF4C1D95),
            Color(0xFF701A75),
          ],
        ),
        borderColor: Color(0x66A78BFA),
        backHill: Color(0x99312E81),
        frontHill: Color(0xD91E1B4B),
        starsOpacity: 0.6,
        isNight: false,
        celestialColors: [
          Color(0xFFFDE047),
          Color(0xFFF59E0B),
          Color(0xFFD97706),
        ],
        celestialHalo: Color(0x66F59E0B),
        conditionName: 'Udara Sejuk',
        iconEmoji: '🌅',
      );
    }
    // Pagi & Siang (06.00–15.00, 360–900 min)
    else if (minutes >= 360 && minutes < 900) {
      return const SkyAtmosphere(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF0284C7),
            Color(0xFF38BDF8),
            Color(0xFF7DD3FC),
            Color(0xFFBAE6FD),
          ],
        ),
        borderColor: Color(0x8CBAE6FD),
        backHill: Color(0x8C0E7490),
        frontHill: Color(0xC70F5064),
        starsOpacity: 0.0,
        isNight: false,
        celestialColors: [
          Color(0xFFFFF7ED),
          Color(0xFFFEF08A),
          Color(0xFFFBBF24),
          Color(0xFFF59E0B),
          Color(0xFFD97706),
        ],
        celestialHalo: Color(0x8CFBBF24),
        conditionName: 'Cerah Hangat',
        iconEmoji: '☀️',
      );
    }
    // Sore (15.00–18.00, 900–1080 min)
    else if (minutes >= 900 && minutes < 1080) {
      return const SkyAtmosphere(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF7C2D12),
            Color(0xFFC2410C),
            Color(0xFFEA580C),
            Color(0xFFFB923C),
          ],
        ),
        borderColor: Color(0x80FB923C),
        backHill: Color(0xA6431407),
        frontHill: Color(0xE0260A03),
        starsOpacity: 0.2,
        isNight: false,
        celestialColors: [
          Color(0xFFFFFBEB),
          Color(0xFFFEF08A),
          Color(0xFFFB923C),
          Color(0xFFEA580C),
          Color(0xFFC2410C),
        ],
        celestialHalo: Color(0x99FB923C),
        conditionName: 'Sore Hangat',
        iconEmoji: '🌤️',
      );
    }
    // Malam (18.00–04.00, >= 1080 atau < 240 min)
    else {
      return const SkyAtmosphere(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF090D16),
            Color(0xFF0F172A),
            Color(0xFF1E293B),
            Color(0xFF0B1120),
          ],
        ),
        borderColor: Color(0x4794A3B8),
        backHill: Color(0xCC0F172A),
        frontHill: Color(0xF2020617),
        starsOpacity: 0.9,
        isNight: true,
        celestialColors: [
          Color(0xFFFFFFFF),
          Color(0xFFF1F5F9),
          Color(0xFFE2E8F0),
          Color(0xFF94A3B8),
        ],
        celestialHalo: Color(0x66E2E8F0),
        conditionName: 'Malam Tenang',
        iconEmoji: '🌙',
      );
    }
  }
}

/// Latar hero: busur orbit putus-putus, matahari/bulan dinamis, bintang berkerlip
/// saat malam, lalu dua lapis bukit.
/// ZERO GEPENG: Semua lingkaran matahari/bulan digambar memakai canvas.drawCircle
/// dengan radius piksel tetap, sehingga bentuknya selalu 100% bulat sempurna baik
/// saat bento berukuran 2x2 maupun melebar 4x2.
class _SkyPainter extends CustomPainter {
  final double t;
  final SkyAtmosphere atmosphere;

  const _SkyPainter({
    required this.t,
    required this.atmosphere,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final startX = w * .08;
    final endX = w * .92;
    final baseY = h * .60;
    final arcHeight = h * .40;

    // 1. Stars (Malam / Fajar)
    if (atmosphere.starsOpacity > 0.05) {
      final starPaint = Paint()
        ..color = Colors.white.withValues(alpha: atmosphere.starsOpacity * .85);
      final warmStarPaint = Paint()
        ..color = const Color(0xFFFFFBEB).withValues(alpha: atmosphere.starsOpacity);
      for (final (fx, fy, r, warm) in const [
        (.09, .17, 1.2, false),
        (.22, .32, 1.4, true),
        (.35, .15, 1.3, false),
        (.48, .26, 1.5, true),
        (.63, .18, 1.2, false),
        (.77, .33, 1.4, true),
        (.89, .17, 1.3, false),
        (.52, .38, 1.0, false),
        (.15, .42, 1.1, true),
        (.84, .45, 1.0, false),
      ]) {
        canvas.drawCircle(Offset(w * fx, h * fy), r, warm ? warmStarPaint : starPaint);
      }
    }

    // 2. Busur Orbit Kurva Putus-putus
    final arc = Path()..moveTo(startX, baseY);
    const steps = 48;
    for (var i = 1; i <= steps; i++) {
      final u = i / steps;
      arc.lineTo(
        startX + (endX - startX) * u,
        baseY - math.sin(u * math.pi) * arcHeight,
      );
    }
    final dashPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: .28);
    for (final metric in arc.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final end = math.min(distance + 3.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, end), dashPaint);
        distance = end + 3.0;
      }
    }

    // 3. Siluet Bukit (Belakang & Depan dengan warna adaptif)
    final back = Path()
      ..moveTo(0, h * 0.72)
      ..quadraticBezierTo(w * .30, h * .56, w * .60, h * .68)
      ..quadraticBezierTo(w * .82, h * .76, w, h * .66)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(back, Paint()..color = atmosphere.backHill);

    final front = Path()
      ..moveTo(0, h * 0.82)
      ..quadraticBezierTo(w * .34, h * .70, w * .66, h * .80)
      ..quadraticBezierTo(w * .86, h * .88, w, h * .78)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(front, Paint()..color = atmosphere.frontHill);

    // 4. CELESTIAL ORB (Matahari / Bulan) - ZERO GEPENG
    // Semua digambar dengan canvas.drawCircle memakai radius piksel murni
    final u = t.clamp(0.0, 1.0);
    final orb = Offset(
      startX + (endX - startX) * u,
      baseY - math.sin(u * math.pi) * arcHeight,
    );

    // Outer Ambient Bloom (w-12 h-12 halo)
    final bloomRect = Rect.fromCircle(center: orb, radius: 32.0);
    canvas.drawCircle(
      orb,
      32.0,
      Paint()
        ..shader = RadialGradient(
          colors: [
            atmosphere.celestialHalo.withValues(alpha: .75),
            atmosphere.celestialHalo.withValues(alpha: .28),
            atmosphere.celestialHalo.withValues(alpha: .0),
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(bloomRect),
    );

    // Mid Glow Halo
    final midRect = Rect.fromCircle(center: orb, radius: 18.0);
    canvas.drawCircle(
      orb,
      18.0,
      Paint()
        ..shader = RadialGradient(
          colors: [
            atmosphere.celestialColors.first.withValues(alpha: .90),
            atmosphere.celestialColors.last.withValues(alpha: .0),
          ],
        ).createShader(midRect),
    );

    // Core Disc (100% Round Pure Circle - w-6 h-6 disc)
    final coreRect = Rect.fromCircle(center: orb, radius: 12.0);
    canvas.drawCircle(
      orb,
      12.0,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.35),
          colors: atmosphere.celestialColors,
        ).createShader(coreRect),
    );

    // Ciri khas Bulan (Bercak kawah halus saat malam)
    if (atmosphere.isNight) {
      canvas.drawCircle(
        orb.translate(1.9, -1.6),
        1.5,
        Paint()..color = const Color(0x3894A3B8),
      );
      canvas.drawCircle(
        orb.translate(-1.1, 2.1),
        1.2,
        Paint()..color = const Color(0x2894A3B8),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SkyPainter oldDelegate) =>
      oldDelegate.t != t || oldDelegate.atmosphere != atmosphere;
}

/// Animasi masuk berurutan yang ringan (GPU-only) untuk tiap bagian Beranda.
class _HomeEnter extends StatefulWidget {
  final int index;
  final Widget child;
  const _HomeEnter({required this.index, required this.child});

  @override
  State<_HomeEnter> createState() => _HomeEnterState();
}

class _HomeEnterState extends State<_HomeEnter>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;
  Timer? _timer;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    final curve = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic);
    _fade = curve;
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.05),
      end: Offset.zero,
    ).animate(curve);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (still) {
      _ctrl.value = 1;
      return;
    }
    final delayMs = (widget.index * 55).clamp(0, 330);
    if (delayMs == 0) {
      _ctrl.forward();
    } else {
      _timer = Timer(Duration(milliseconds: delayMs), () {
        if (mounted) _ctrl.forward();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _fade,
    child: SlideTransition(position: _slide, child: widget.child),
  );
}
