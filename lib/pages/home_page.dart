// Beranda SELF VOLTA — dashboard terang bergaya editorial.
//
// Susunan mengikuti mockup_beranda.html: header sapaan + XP, hero 2x2
// (jadwal sholat & cuaca nyata), Pilar Harian 2x2 dengan trek progres
// tersegmentasi, kebiasaan, tugas, resep hemat, lalu menu cepat.
// Data tetap nyata: jadwal sholat dari PrayerService, cuaca dari Open-Meteo,
// progres latihan/air/keuangan/study dari AppState.

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../data.dart';
import '../services/prayer_service.dart';
import '../services/weather_service.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'notif_settings_sheet.dart';
import 'recipe_detail_sheet.dart';
import 'todo_page.dart';

const Color _canvas = Star.bg;
const Color _card = Star.surface;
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
  String _mealCategory = 'semua';
  HeroBentoMode _heroMode = HeroBentoMode.split;
  double _heroDragDx = 0;
  Timer? _clockTimer;
  late final AnimationController _wushhhController;
  late final Animation<double> _wushhhAnimation;
  final _WaterSloshController _waterScrollImpulse = _WaterSloshController();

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
    _waterScrollImpulse.dispose();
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
        final habits = <_Habit>[
          _Habit(
            title: 'Makan teratur',
            subtitle: 'Sarapan, siang, malam',
            icon: Icons.restaurant_outlined,
            done: st.eaten['pola_${now.year}_${now.month}_${now.day}'] ?? false,
            onTap: () =>
                _toggleHabit('pola_${now.year}_${now.month}_${now.day}'),
          ),
          _Habit(
            title: 'Booster BB',
            subtitle: 'Telur, susu, pisang, madu',
            icon: Icons.bolt_outlined,
            done:
                st.eaten['boost_${now.year}_${now.month}_${now.day}'] ?? false,
            onTap: () =>
                _toggleHabit('boost_${now.year}_${now.month}_${now.day}'),
          ),
          _Habit(
            title: 'Air 2,5–3 L',
            subtitle: 'Galon isi ulang',
            icon: Icons.water_drop_outlined,
            done:
                st.eaten['water_${now.year}_${now.month}_${now.day}'] ?? false,
            onTap: () =>
                _toggleHabit('water_${now.year}_${now.month}_${now.day}'),
          ),
        ];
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
        final doneTasks = todayTasks.where((t) => t.done).length;
        final monthKey = '${now.year}-${now.month.toString().padLeft(2, '0')}';
        final routineDays = st.routineDaysIn(monthKey);

        return ColoredBox(
          color: _canvas,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: NotificationListener<ScrollUpdateNotification>(
                onNotification: (n) {
                  final dy = n.scrollDelta;
                  if (dy != null && dy.abs() > 0.4) {
                    _waterScrollImpulse.impulse(dy);
                  }
                  return false;
                },
                child: ListView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 36),
                  children: [
                    _header(now, st),
                    const SizedBox(height: 14),
                    ListenableBuilder(
                      listenable: PrayerService.instance,
                      builder: (_, _) => _heroBento(now),
                    ),
                    const SizedBox(height: 18),
                    _sectionLabel('Pilar Harian'),
                    const SizedBox(height: 10),
                    _pilarGrid(now, st, todayTasks),
                    const SizedBox(height: 16),
                    _habitStrip(habits),
                    const SizedBox(height: 18),
                    _tasksSection(now, todayTasks, doneTasks),
                    const SizedBox(height: 18),
                    _mealCard(now),
                    const SizedBox(height: 12),
                    _routineStrip(routineDays, monthKey),
                    const SizedBox(height: 16),
                    _quickMenu(),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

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
        const SizedBox(height: 9),
        // Streak & XP selalu terlihat dan terhubung langsung ke AppState.
        // Wrap supaya dua chip turun baris di layar sempit / skala teks 2.0.
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            _headerChip('🔥 ${st.streak} Hari Aktif'),
            _headerChip('⚡ Level ${st.level} · ${st.xp} XP'),
          ],
        ),
      ],
    );
  }

  Widget _headerChip(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _border),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: .04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Text(
        text,
        maxLines: 1,
        style: const TextStyle(
          fontFamily: 'Manrope',
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: _navy,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
      ),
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
          'Setelan alarm & notifikasi',
          () {
            iosTapBuzz();
            showNotifSettingsSheet(context);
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

  // ------------------------------------------------------- pilar harian
  Widget _pilarGrid(DateTime now, AppState st, List<SvTask> todayTasks) {
    return Column(
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 2, child: _jadwalCard(now, todayTasks)),
              const SizedBox(width: 10),
              Expanded(flex: 1, child: _airCard(now, st)),
            ],
          ),
        ),
        const SizedBox(height: 10),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 1, child: _studyCard(st)),
              const SizedBox(width: 10),
              Expanded(flex: 2, child: _financeCard(now, st)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _jadwalCard(DateTime now, List<SvTask> todayTasks) {
    final nowMin = now.hour * 60 + now.minute;
    final open = todayTasks.where((t) => !t.done).toList();
    SvTask? next;
    for (final t in open) {
      if (t.timeMin >= nowMin) {
        next = t;
        break;
      }
    }
    next ??= open.isNotEmpty ? open.first : null;

    final total = todayTasks.length;
    final done = todayTasks.where((t) => t.done).length;
    final timeStr = (next != null && next.timeMin >= 0)
        ? '${(next.timeMin ~/ 60).toString().padLeft(2, '0')}.${(next.timeMin % 60).toString().padLeft(2, '0')}'
        : null;
    final title = next?.title ?? (total == 0 ? 'Hari kosong' : 'Semua selesai');
    final subtitle = next != null
        ? '${timeStr != null ? '$timeStr · ' : ''}${open.length} agenda tersisa'
        : (total == 0 ? 'Belum ada jadwal hari ini' : '$done/$total agenda tuntas');

    const sharpAll = BorderRadius.zero;
    const cardBg = Color(0xFFEFF6FF);
    const cardBorder = Color(0xFFBFDBFE);
    const inkNavy = Color(0xFF14213D);
    const royalBlue = Color(0xFF1D4ED8);
    const subSlate = Color(0xFF475569);
    final noteDesc = (next != null && next.note.trim().isNotEmpty)
        ? next.note
              .split('\n')
              .map((l) => l.trim())
              .where((l) => l.isNotEmpty)
              .join(' · ')
        : subtitle;

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFDBEAFE), cardBg],
              ),
              borderRadius: sharpAll,
              border: Border.all(color: cardBorder, width: 0.7),
              boxShadow: [
                BoxShadow(
                  color: inkNavy.withValues(alpha: 0.08),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: sharpAll,
              child: _AnimatedSkyBackdrop(
                child: Material(
                  color: Colors.transparent,
                  borderRadius: sharpAll,
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () {
                      iosTapBuzz();
                      widget.onNavigate('jadwal');
                    },
                    borderRadius: sharpAll,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(13, 16, 13, 11),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  'JADWAL',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'Manrope',
                                    fontSize: 10,
                                    letterSpacing: 0.9,
                                    fontWeight: FontWeight.w800,
                                    color: royalBlue,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2.5,
                                ),
                                decoration: BoxDecoration(
                                  color: next != null ? royalBlue : Star.success,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  timeStr ?? (total == 0 ? 'Kosong' : 'Tuntas'),
                                  style: const TextStyle(
                                    fontFamily: 'Manrope',
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.94),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: cardBorder,
                                width: 0.6,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontFamily: 'Manrope',
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.3,
                                    color: inkNavy,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  noteDesc,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontFamily: 'Manrope',
                                    fontSize: 11,
                                    height: 1.25,
                                    color: subSlate,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),
                          const SizedBox(height: 10),
                          SegmentTrack(
                            count: total == 0 ? 4 : total.clamp(1, 6),
                            active: total == 0
                                ? 0
                                : ((done / total) * total.clamp(1, 6)).round(),
                            color: royalBlue,
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Text(
                                total == 0
                                    ? 'Belum ada jadwal'
                                    : '$done/$total tuntas',
                                style: const TextStyle(
                                  fontFamily: 'Manrope',
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: inkNavy,
                                ),
                              ),
                              const Spacer(),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: inkNavy,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: const Text(
                                  'Buka',
                                  style: TextStyle(
                                    fontFamily: 'Manrope',
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          // Elemen unik melayang di pojok atas kiri membungkus kata NEXT
          Positioned(
            top: -11,
            left: 10,
            child: Transform.rotate(
              angle: -0.04,
              child: CustomPaint(
                painter: _FloatingTagPainter(
                  fill: inkNavy,
                  accent: royalBlue,
                  shadow: inkNavy.withValues(alpha: 0.22),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 4, 13, 5),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: next != null
                              ? const Color(0xFF60A5FA)
                              : const Color(0xFF34D399),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        next != null ? 'NEXT' : 'DONE',
                        style: const TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.0,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _airCard(DateTime now, AppState st) {
    final waterMl = st.waterMlToday;
    final targetMl = st.dailyWaterMl;
    final waterDone =
        waterMl >= targetMl ||
        (st.eaten['water_${now.year}_${now.month}_${now.day}'] == true);
    final liters = targetMl / 1000.0;
    final nowHr = now.hour + now.minute / 60.0;
    final paceFrac = ((nowHr - 6.0) / 16.0).clamp(0.1, 1.0);
    final fillFraction = targetMl <= 0
        ? 0.0
        : (waterMl / targetMl).clamp(0.0, 1.0);
    final shownLiters = (waterMl / 1000.0).toStringAsFixed(1).replaceAll(
      '.',
      ',',
    );
    final targetStr = liters.toStringAsFixed(1).replaceAll('.', ',');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _BeakerWaterWidget(
            fillFraction: fillFraction,
            paceFraction: paceFrac,
            targetLiters: liters,
            scrollImpulse: _waterScrollImpulse,
          ),
          const SizedBox(height: 6),
          GestureDetector(
            onTap: () {
              iosTapBuzz();
              widget.onNavigate('air');
            },
            behavior: HitTestBehavior.opaque,
            child: Column(
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        shownLiters,
                        style: const TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 17,
                          height: 1.05,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                          color: _navy,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Text(
                        'L',
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: _navy,
                        ),
                      ),
                    ],
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    waterDone ? 'Tuntas $targetStr L' : 'Target $targetStr L',
                    maxLines: 1,
                    style: const TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: _slate,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Material(
            color: const Color(0xFF0A6C8F),
            borderRadius: BorderRadius.circular(999),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () {
                iosTapBuzz();
                widget.onNavigate('air');
              },
              borderRadius: BorderRadius.circular(999),
              child: const SizedBox(
                width: double.infinity,
                height: 36,
                child: Icon(Icons.add_rounded, size: 20, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _financeCard(DateTime now, AppState st) {
    final monthKey = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    final monthOut = st.txns
        .where((t) => t.bln == monthKey && t.kat != 'masuk')
        .fold<int>(0, (a, t) => a + t.jml);
    final budget = st.budget;
    final sisa = budget - monthOut;
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final daysLeft = (daysInMonth - now.day + 1).clamp(1, 31);
    final jatah = sisa <= 0 ? 0 : (sisa / daysLeft).floor();
    final dailyLimit = (budget / daysInMonth).round().clamp(1, 100000000);
    final over = sisa < 0 || (budget > 0 && monthOut > budget);

    const sharpRight = BorderRadius.only(
      topLeft: Radius.circular(20),
      bottomLeft: Radius.circular(20),
    );
    return Container(
      decoration: Neu.raised(r: 20, d: 4).copyWith(
        borderRadius: sharpRight,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF8FAFC), Color(0xFFEEF2F7)],
        ),
      ),
      child: ClipRRect(
        borderRadius: sharpRight,
        child: _AnimatedPsShapesBackdrop(
          child: Material(
            color: Colors.transparent,
            borderRadius: sharpRight,
            clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            iosTapBuzz();
            widget.onNavigate('keuangan');
          },
          borderRadius: sharpRight,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(13, 12, 13, 11),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'KEUANGAN',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 10,
                    letterSpacing: 0.7,
                    fontWeight: FontWeight.w800,
                    color: Star.mut,
                  ),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: over ? Star.error : Star.finance,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    over ? 'Lewat jatah' : 'Jatah aman',
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: over ? Star.error : Star.finance,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Jatah hari ini',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Manrope',
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: _navy,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              rp(jatah),
              maxLines: 1,
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 21,
                height: 1.05,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
                color: over ? Star.error : _navy,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const Spacer(),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Saldo bulan',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 10.5,
                        color: _slate,
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        rp(sisa),
                        maxLines: 1,
                        style: const TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: _navy,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              _FinanceMiniBars(now: now, st: st, dailyLimit: dailyLimit),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Material(
                  color: Paper.coralSoft,
                  borderRadius: BorderRadius.circular(999),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _showQuickExpense(context),
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      height: 36,
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '− Keluar',
                          maxLines: 1,
                          style: TextStyle(
                            fontFamily: 'Manrope',
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Paper.coralInk,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Material(
                  color: Star.financeSoft,
                  borderRadius: BorderRadius.circular(999),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () =>
                        _showQuickExpense(context, initialIncome: true),
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      height: 36,
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '+ Masuk',
                          maxLines: 1,
                          style: TextStyle(
                            fontFamily: 'Manrope',
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF065F46),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
              ],
            ),
          ),
        ),
      ),
    ),
    ),
    );
  }

  // _studyCard follows

  Widget _studyCard(AppState st) {
    final todayMin = _studyMinutesToday(st);
    const target = 50;
    final progress = (todayMin / target).clamp(0.0, 1.0);
    const sharpLeft = BorderRadius.only(
      topRight: Radius.circular(20),
      bottomRight: Radius.circular(20),
    );
    return Container(
      decoration: BoxDecoration(
        color: _navy,
        borderRadius: sharpLeft,
        boxShadow: [
          BoxShadow(
            color: _navy.withValues(alpha: 0.22),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: sharpLeft,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            iosTapBuzz();
            widget.onNavigate('study');
          },
          borderRadius: sharpLeft,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(11, 12, 11, 11),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'STUDY',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 10,
                      letterSpacing: 0.7,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFFC6D8DC),
                    ),
                  ),
                ),
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.chevron_right_rounded,
                    size: 14,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: 54,
              height: 64,
              child: Image.asset(
                'assets/images/stopwatch.png',
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '$todayMin mnt',
                maxLines: 1,
                style: const TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 17,
                  height: 1.05,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: SizedBox(
                height: 3,
                child: LinearProgressIndicator(
                  value: progress == 0 ? 0.08 : progress,
                  backgroundColor: Colors.white.withValues(alpha: 0.18),
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    Color(0xFFF7BD4F),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '${st.studySessionsToday} sesi · /$target m',
                maxLines: 1,
                style: const TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFC6D8DC),
                ),
              ),
            ),
            const Spacer(),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(999),
              ),
              child: const FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  'Fokus',
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: _navy,
                  ),
                ),
              ),
            ),
          ],
            ),
          ),
        ),
      ),
    );
  }

  int _studyMinutesToday(AppState st) {
    final now = DateTime.now();
    final key =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
    return st.studySessions
        .where((s) => s.date == key)
        .fold<int>(0, (a, s) => a + s.minutes);
  }

  // ------------------------------------------------------------- kebiasaan
  Widget _habitStrip(List<_Habit> habits) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionLabel('Kebiasaan'),
        const SizedBox(height: 8),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < habits.length; i++) ...[
                Expanded(child: _habitChip(habits[i])),
                if (i < habits.length - 1) const SizedBox(width: 8),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _habitChip(_Habit h) {
    final (color, bg, assetPath) = switch (h.icon) {
      Icons.restaurant_outlined => (
        Star.workout,
        const Color(0xFFEDF7F2),
        'assets/images/paket_a.png',
      ),
      Icons.bolt_outlined => (
        Star.finance,
        const Color(0xFFFEF5E6),
        'assets/images/banana.png',
      ),
      _ => (
        Star.water,
        const Color(0xFFEAF6FB),
        'assets/images/beaker_glass.png',
      ),
    };
    return InkWell(
      onTap: h.onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 9, 9, 9),
        decoration: Neu.raised(r: 14, d: 3),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Image.asset(assetPath, fit: BoxFit.contain),
                ),
                const Spacer(),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: h.done ? color : Colors.transparent,
                    border: Border.all(
                      color: h.done ? color : Star.overlay,
                      width: 1.4,
                    ),
                  ),
                  child: h.done
                      ? const Icon(
                          Icons.check_rounded,
                          size: 13,
                          color: Colors.white,
                        )
                      : null,
                ),
              ],
            ),
            const SizedBox(height: 7),
            Text(
              h.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 11,
                height: 1.25,
                fontWeight: FontWeight.w700,
                color: h.done ? _slate : _navy,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              h.done ? 'Selesai' : 'Belum',
              maxLines: 1,
              style: const TextStyle(
                fontFamily: 'Manrope',
                fontSize: 9,
                fontWeight: FontWeight.w600,
                color: Star.faint,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ----------------------------------------------------------------- tugas
  Widget _tasksSection(DateTime now, List<SvTask> tasks, int doneTasks) {
    final nowMin = now.hour * 60 + now.minute;
    final visible = tasks.take(4).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Wrap, bukan Row: pada skala teks 2.0 judul + badge + tautan tidak
        // muat satu baris, jadi badge/tautan turun baris tanpa terpotong.
        Wrap(
          spacing: 8,
          runSpacing: 0,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Tugas hari ini',
              style: const TextStyle(
                fontFamily: 'Manrope',
                fontSize: 17,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
                color: _navy,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: Star.studySoft,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: const Color(0xFFCCFBF1)),
              ),
              child: Text(
                '$doneTasks / ${tasks.length} selesai',
                maxLines: 1,
                style: const TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF115E59),
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
            _textLink('Lihat semua', () {
              iosTapBuzz();
              widget.onNavigate('jadwal');
            }),
          ],
        ),
        const SizedBox(height: 8),
        if (tasks.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: Neu.raised(r: 16, d: 4),
            child: const Text(
              'Belum ada tugas hari ini.',
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 11.5,
                height: 1.4,
                color: _slate,
              ),
            ),
          )
        else
          for (final t in visible) _taskCard(t, nowMin),
        const SizedBox(height: 2),
        DashedSlot(
          label: 'Tambah tugas',
          onTap: () {
            iosTapBuzz();
            showTodoEditor(context);
          },
        ),
      ],
    );
  }

  Widget _taskCard(SvTask t, int nowMin) {
    final overdue = !t.done && t.timeMin >= 0 && t.timeMin < nowMin;
    final time = t.timeMin < 0 ? '' : timeLabel(t.timeMin);
    final meta = [
      if (time.isNotEmpty) time,
      if (t.cat.isNotEmpty) t.cat,
      if (t.repeat.isNotEmpty) _repeatLabel(t.repeat),
    ].join(' · ');
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(11, 9, 4, 9),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Star.lineSoft),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: .035),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          InkWell(
            onTap: () {
              iosTapBuzz();
              AppState.I.toggleTodo(t.id);
            },
            borderRadius: BorderRadius.circular(999),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: _checkCircle(t.done),
            ),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: InkWell(
              onTap: () {
                iosTapBuzz();
                AppState.I.toggleTodo(t.id);
              },
              borderRadius: BorderRadius.circular(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 13,
                      height: 1.25,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.1,
                      color: t.done ? Star.faint : _navy,
                      decoration: t.done
                          ? TextDecoration.lineThrough
                          : TextDecoration.none,
                      decorationColor: Star.faint,
                    ),
                  ),
                  if (meta.isNotEmpty || overdue) ...[
                    const SizedBox(height: 2),
                    Text(
                      overdue ? 'Terlewat · $meta' : meta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 10.5,
                        height: 1.3,
                        fontWeight: overdue ? FontWeight.w700 : FontWeight.w500,
                        color: overdue ? Paper.coralInk : _slate,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          IconButton(
            onPressed: () {
              iosTapBuzz();
              showTodoEditor(context, existing: t);
            },
            tooltip: 'Edit tugas',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            icon: const Icon(
              Icons.more_vert_rounded,
              size: 18,
              color: Star.faint,
            ),
          ),
        ],
      ),
    );
  }

  Widget _checkCircle(bool done) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done ? _navyFill : Colors.transparent,
        border: Border.all(color: done ? _navyFill : Star.overlay, width: 1.5),
      ),
      child: done
          ? const Icon(Icons.check_rounded, size: 14, color: Colors.white)
          : null,
    );
  }

  // --------------------------------------------------------------- resep
  Widget _mealCard(DateTime now) {
    final key = switch (_mealCategory) {
      'protein' => 'D',
      'hemat' => 'A',
      'sayur' => 'F',
      'booster' => 'G',
      _ => URUTAN[(now.day - 1) % URUTAN.length],
    };
    final pola = POLA[key];
    final macro = MACRO_PAKET[key];
    final title = _menuTitle(pola?.t ?? 'Menu harian');
    final snippet = _menuSnippet(pola?.cara ?? '');
    final kcal = macro?.k ?? TARGET_KKAL;
    final protein = macro?.p ?? TARGET_P;
    final budget = pola?.b ?? 20000;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionLabel(
          'Resep Makanan Hemat',
          trailing: _textLink('Lihat semua', () {
            iosTapBuzz();
            widget.onNavigate('planning');
          }),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: Neu.raised(r: 16, d: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    for (final c in const {
                      'semua': 'Hari ini',
                      'protein': 'Protein',
                      'hemat': 'Telur & tempe',
                      'sayur': 'Sayur',
                      'booster': 'Booster',
                    }.entries)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: _mealPill(c.key, c.value),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              InkWell(
                onTap: () => _showRecipeDetail(key, pola, macro),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: Star.workoutSoft,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFFFDE68A)),
                          ),
                          child: Image.asset(
                            'assets/images/paket_${key.toLowerCase()}.png',
                            width: 64,
                            height: 64,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) =>
                                FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Padding(
                                padding: const EdgeInsets.all(5),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Text(
                                      'PAKET',
                                      style: TextStyle(
                                        fontFamily: 'Manrope',
                                        fontSize: 8,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.6,
                                        color: Color(0xFF92400E),
                                      ),
                                    ),
                                    Text(
                                      key,
                                      style: const TextStyle(
                                        fontFamily: 'Manrope',
                                        fontSize: 23,
                                        height: 1.0,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFFB45309),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'PAKET $key · MENU HARIAN',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: 'Manrope',
                                fontSize: 9.5,
                                letterSpacing: 0.6,
                                fontWeight: FontWeight.w700,
                                color: Star.faint,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: 'Manrope',
                                fontSize: 14,
                                height: 1.22,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.2,
                                color: _navy,
                              ),
                            ),
                            if (snippet.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Text(
                                snippet,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'Manrope',
                                  fontSize: 10.5,
                                  height: 1.4,
                                  color: _slate,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 9),
              Wrap(
                spacing: 6,
                runSpacing: 5,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _mealTag(
                    '$kcal kkal',
                    bg: const Color(0xFFF1F5F9),
                    fg: _navy,
                  ),
                  _mealTag(
                    '$protein g protein',
                    bg: Star.workoutSoft,
                    fg: const Color(0xFF92400E),
                  ),
                  Text(
                    rp(budget),
                    style: const TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: _navy,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const Divider(height: 18, color: Star.lineSoft),
              Row(
                children: [
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: rp(budget),
                            style: const TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: _navy,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          const TextSpan(
                            text: ' /hari',
                            style: TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 9.5,
                              fontWeight: FontWeight.w500,
                              color: _slate,
                            ),
                          ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  InkWell(
                    onTap: () => _showRecipeDetail(key, pola, macro),
                    borderRadius: BorderRadius.circular(8),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 6, vertical: 7),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Lihat resep',
                            style: TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: _navy,
                            ),
                          ),
                          SizedBox(width: 3),
                          Icon(
                            Icons.arrow_forward_rounded,
                            size: 13,
                            color: _navy,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _showRecipeDetail(String key, Pola? pola, Macro? macro) {
    if (pola == null) return;
    iosTapBuzz();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => RecipeDetailSheet(
        polaKey: key,
        pola: pola,
        macro: macro,
      ),
    );
  }

  Widget _mealTag(String text, {required Color bg, required Color fg}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        maxLines: 1,
        style: TextStyle(
          fontFamily: 'Manrope',
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
          color: fg,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }

  Widget _mealPill(String key, String label) {
    final selected = _mealCategory == key;
    return InkWell(
      onTap: () {
        iosTapBuzz();
        setState(() => _mealCategory = key);
      },
      borderRadius: BorderRadius.circular(999),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? _navyFill : _canvas,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: selected ? _navyFill : _border),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'Manrope',
            fontSize: 10.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? Star.onAccent : _slate,
          ),
        ),
      ),
    );
  }

  /// Judul paket disimpan dengan prefiks "F | ..." dan tag "(otot)".
  /// Kartu Beranda hanya butuh nama menunya.
  String _menuTitle(String raw) {
    var text = raw;
    final bar = text.indexOf('|');
    if (bar >= 0) text = text.substring(bar + 1);
    text = text.replaceAll(RegExp(r'\s*\([^)]*\)\s*$'), '');
    return text.trim();
  }

  /// Cuplikan 2 baris: langkah masak pertama tanpa penanda [MC]/[PL].
  String _menuSnippet(String cara) {
    final clean = cara.replaceAll('[MC]', '').replaceAll('[PL]', '').trim();
    if (clean.isEmpty) return '';
    final dot = clean.indexOf('. ');
    return (dot > 0 ? clean.substring(0, dot) : clean).trim();
  }

  // -------------------------------------------------------------- rutinitas
  Widget _routineStrip(int days, String monthKey) {
    return InkWell(
      onTap: () => _showRoutineSheet(context, monthKey),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        decoration: Neu.raised(r: 16, d: 4),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Star.surface2,
                shape: BoxShape.circle,
                border: Border.all(color: _border),
              ),
              child: const Icon(
                Icons.calendar_month_outlined,
                size: 17,
                color: _navy,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Rutinitas bulan ini',
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                      color: _navy,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    days == 0
                        ? 'Belum ada hari yang tercatat.'
                        : '$days hari tuntas · lihat tracker',
                    style: const TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 11,
                      color: _slate,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, size: 19, color: _slate),
          ],
        ),
      ),
    );
  }

  // -------------------------------------------------------------- menu cepat
  Widget _quickMenu() {
    final shortcuts = <({String title, IconData icon, String page})>[
      (title: 'Cari Menu', icon: Icons.restaurant_outlined, page: 'planning'),
      (title: 'Latihan', icon: Icons.fitness_center_outlined, page: 'workout'),
      (
        title: 'Uang',
        icon: Icons.account_balance_wallet_outlined,
        page: 'keuangan',
      ),
      (title: 'To-Do', icon: Icons.checklist_outlined, page: 'todo'),
      (title: 'Air', icon: Icons.water_drop_outlined, page: 'air'),
      (title: 'Booster', icon: Icons.bolt_outlined, page: 'booster'),
      (title: 'Piano', icon: Icons.piano_outlined, page: 'ingin'),
      (title: 'Panduan', icon: Icons.menu_book_outlined, page: 'panduan'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionLabel('Menu Cepat'),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            children: [
              for (final s in shortcuts)
                Padding(
                  padding: const EdgeInsets.only(right: 7),
                  child: InkWell(
                    onTap: () {
                      iosTapBuzz();
                      widget.onNavigate(s.page);
                    },
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: _card,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: _border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(s.icon, size: 14, color: _navy),
                          const SizedBox(width: 5),
                          Text(
                            s.title,
                            maxLines: 1,
                            style: const TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: _navy,
                            ),
                          ),
                        ],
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

  Widget _nextUpCard(DateTime now, List<SvTask> todayTasks) {
    final nowMin = now.hour * 60 + now.minute;
    final open = todayTasks.where((t) => !t.done).toList();
    SvTask? next;
    for (final t in open) {
      if (t.timeMin >= nowMin) {
        next = t;
        break;
      }
    }
    next ??= open.isNotEmpty ? open.first : null;

    final hasNext = next != null;
    final timeStr = hasNext && next.timeMin >= 0
        ? '${(next.timeMin ~/ 60).toString().padLeft(2, '0')}.${(next.timeMin % 60).toString().padLeft(2, '0')}'
        : null;
    final diffMin = (hasNext && next.timeMin >= nowMin)
        ? next.timeMin - nowMin
        : -1;
    final countdown = diffMin >= 60
        ? '${diffMin ~/ 60}j ${diffMin % 60}m lagi'
        : diffMin > 0
            ? '$diffMin mnt lagi'
            : diffMin == 0
                ? 'Sekarang'
                : 'Hari ini';

    return PopTap(
      onTap: () => widget.onNavigate('jadwal'),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: _card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: hasNext
                ? _navyFill.withValues(alpha: .28)
                : _border,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: (hasNext ? _navyFill : Star.success).withValues(alpha: .12),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(
                hasNext ? Icons.schedule_rounded : Icons.check_circle_rounded,
                color: hasNext ? _navyFill : Star.success,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hasNext ? 'AGENDA BERIKUTNYA · $countdown' : 'AGENDA HARI INI',
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                      color: hasNext ? _navyFill : Star.success,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    hasNext ? next.title : 'Semua agenda hari ini selesai!',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: _navy,
                    ),
                  ),
                ],
              ),
            ),
            if (timeStr != null) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: _navyFill.withValues(alpha: .10),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  timeStr,
                  style: const TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: _navyFill,
                  ),
                ),
              ),
            ],
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, size: 18, color: _slate),
          ],
        ),
      ),
    );
  }

  // --------------------------------------------------------------- helpers
  Widget _sectionLabel(String text, {Widget? trailing}) {
    return Row(
      children: [
        Expanded(
          child: Text(
            text.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Manrope',
              fontSize: 10.5,
              letterSpacing: 0.9,
              fontWeight: FontWeight.w800,
              color: _slate,
            ),
          ),
        ),
        ?trailing,
      ],
    );
  }

  Widget _textLink(String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 36),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                maxLines: 1,
                style: const TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: _slate,
                ),
              ),
              const SizedBox(width: 1),
              const Icon(
                Icons.chevron_right_rounded,
                size: 15,
                color: Star.faint,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _toggleHabit(String key) {
    iosTapBuzz();
    final now = DateTime.now();
    final next = !(AppState.I.eaten[key] ?? false);
    AppState.I.eaten[key] = next;
    if (next) {
      final todayStr = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      AppState.I.routineMarks.add(RoutineMark(date: todayStr, taskId: 0, title: key));
      AppState.I.addXp(25);
      AppState.I.recalculateStreak();
    } else {
      AppState.I.removeXp(25);
      AppState.I.recalculateStreak();
    }
    unawaited(AppState.I.save());
  }

  String _repeatLabel(String r) => switch (r) {
    'harian' => 'Harian',
    'mingguan' => 'Mingguan',
    'bulanan' => 'Bulanan',
    _ => '',
  };

  // ----------------------------------------------------------- sheet cepat
  void _showQuickExpense(BuildContext context, {bool initialIncome = false}) {
    iosTapBuzz();
    final amount = TextEditingController();
    final note = TextEditingController();
    var cat = initialIncome ? 'masuk' : 'protein';
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheet) {
            final inset = MediaQuery.viewInsetsOf(ctx).bottom;
            return Container(
              padding: EdgeInsets.fromLTRB(18, 14, 18, 18 + inset),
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
                  Text(
                    cat == 'masuk' ? 'Catat pemasukan' : 'Catat pengeluaran',
                    style: const TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: _navy,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: amount,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      ThousandsSeparatorInputFormatter(),
                    ],
                    style: const TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: _navy,
                    ),
                    decoration: _expenseField('Nominal', prefix: 'Rp '),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: note,
                    style: const TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 13,
                      color: _navy,
                    ),
                    decoration: _expenseField('Keterangan (Opsional)'),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final c in const {
                        'protein': 'Protein',
                        'bumbu': 'Sayur & bumbu',
                        'galon': 'Galon',
                        'lain': 'Lain-lain',
                        'masuk': 'Pemasukan',
                      }.entries)
                        ChoiceChip(
                          label: Text(c.value),
                          selected: cat == c.key,
                          onSelected: (_) => setSheet(() => cat = c.key),
                          selectedColor: _navyFill,
                          backgroundColor: _canvas,
                          side: const BorderSide(color: _border),
                          labelStyle: TextStyle(
                            fontFamily: 'Manrope',
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: cat == c.key ? Star.onAccent : _slate,
                          ),
                          showCheckmark: false,
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: FilledButton(
                      onPressed: () async {
                        final raw = amount.text.replaceAll('.', '').trim();
                        final value = int.tryParse(raw) ?? 0;
                        if (value <= 0) {
                          if (ctx.mounted) {
                            ScaffoldMessenger.of(ctx)
                              ..clearSnackBars()
                              ..showSnackBar(
                                const SnackBar(
                                  content: Text('Isi nominal lebih dari 0.'),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                          }
                          return;
                        }
                        final n = DateTime.now();
                        final desc = note.text.trim().isEmpty
                            ? (cat == 'masuk'
                                  ? 'Pemasukan'
                                  : 'Pengeluaran harian')
                            : note.text.trim();
                        final nowMonth =
                            '${n.year}-${n.month.toString().padLeft(2, '0')}';
                        await AppState.I.addTxn(
                          desc,
                          value,
                          hari: n.day,
                          kat: cat,
                          bln: nowMonth,
                        );
                        AppState.I.addXp(15);
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context)
                            ..clearSnackBars()
                            ..showSnackBar(
                              SnackBar(
                                content: Text('Tercatat ${rp(value)} · $desc'),
                                behavior: SnackBarBehavior.floating,
                                backgroundColor: _navyFill,
                              ),
                            );
                        }
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: _navyFill,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        textStyle: const TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      child: const Text('Simpan'),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  InputDecoration _expenseField(String hint, {String? prefix}) =>
      InputDecoration(
        hintText: hint,
        prefixText: prefix,
        prefixStyle: const TextStyle(
          fontFamily: 'Manrope',
          fontWeight: FontWeight.w700,
          color: _navy,
        ),
        hintStyle: const TextStyle(
          fontFamily: 'Manrope',
          color: _slate,
          fontSize: 13,
        ),
        filled: true,
        fillColor: _canvas,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 13,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: _border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: _border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: _navyFill, width: 1.5),
        ),
      );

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
                          showNotifSettingsSheet(context);
                        },
                        icon: const Icon(
                          Icons.notifications_active_outlined,
                          size: 18,
                        ),
                        label: const Text('Atur alarm & notifikasi'),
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
class _AnimatedSkyBackdrop extends StatefulWidget {
  final Widget child;
  const _AnimatedSkyBackdrop({required this.child});

  @override
  State<_AnimatedSkyBackdrop> createState() => _AnimatedSkyBackdropState();
}

class _AnimatedSkyBackdropState extends State<_AnimatedSkyBackdrop> {
  Timer? _timer;
  double _t = 0.0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 33), (_) {
      if (!mounted) return;
      setState(() {
        _t = (_t + 0.0028) % 1.0;
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        painter: _SkyBackdropPainter(t: _t),
        child: widget.child,
      ),
    );
  }
}

class _SkyBackdropPainter extends CustomPainter {
  final double t;
  const _SkyBackdropPainter({required this.t});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    void drawCloud(double cx, double cy, double scale, double alpha) {
      final p = Paint()..color = Colors.white.withValues(alpha: alpha);
      canvas.drawCircle(Offset(cx, cy), 18 * scale, p);
      canvas.drawCircle(Offset(cx - 14 * scale, cy + 4 * scale), 13 * scale, p);
      canvas.drawCircle(Offset(cx + 15 * scale, cy + 4 * scale), 14 * scale, p);
    }

    // 3 awan di posisi berbeda yang melayang pelan dari kiri ke kanan
    final c1x = ((t * 0.6 + 0.72) % 1.35) * w - w * 0.15;
    final c2x = ((t * 0.9 + 0.18) % 1.35) * w - w * 0.15;
    final c3x = ((t * 0.45 + 0.45) % 1.35) * w - w * 0.15;
    drawCloud(c1x, h * 0.17, 1.05, 0.56);
    drawCloud(c2x, h * 0.48, 0.80, 0.40);
    drawCloud(c3x, h * 0.84, 0.95, 0.42);

    // Garis angin tipis bergaya 3-lajur dengan ujung spiral (seperti referensi)
    final windPaint = Paint()
      ..color = const Color(0xFF60A5FA).withValues(alpha: 0.62)
      ..strokeWidth = 0.95
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    void drawWindGust(double phase, double baseY, double scale) {
      final gx = phase * (w + 130) - 95;
      final gy = h * baseY + math.sin(phase * math.pi * 2) * 3.0;
      // Panjang garis memanjang saat masuk & memendek halus saat keluar
      final vis = math.sin(phase * math.pi).clamp(0.0, 1.0);
      if (vis < 0.05) return;

      final p = Paint()
        ..color = windPaint.color.withValues(alpha: 0.25 + 0.45 * vis)
        ..strokeWidth = 0.95
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;

      final curl = math.pow(vis, 1.4).toDouble();

      void drawSpiral(double sx, double sy, double len, bool up) {
        final dir = up ? -1.0 : 1.0;
        if (curl < 0.08) {
          // Masuk & keluar: garis lurus bersih
          canvas.drawLine(
            Offset(sx, sy),
            Offset(sx + len + 10 * scale, sy),
            p,
          );
          return;
        }
        final c = curl;
        final path = Path()
          ..moveTo(sx, sy)
          ..lineTo(sx + len, sy)
          ..cubicTo(
            sx + len + 11 * scale,
            sy,
            sx + len + (14 * c + (1 - c) * 14) * scale,
            sy + dir * 13 * scale * c,
            sx + len + (4 * c + (1 - c) * 14) * scale,
            sy + dir * 13 * scale * c,
          )
          ..cubicTo(
            sx + len + (-2 * c + (1 - c) * 14) * scale,
            sy + dir * 13 * scale * c,
            sx + len + (-2 * c + (1 - c) * 16) * scale,
            sy + dir * 6 * scale * c,
            sx + len + (4 * c + (1 - c) * 16) * scale,
            sy + dir * 6 * scale * c,
          );
        canvas.drawPath(path, p);
      }

      // Garis putus-putus ekor di kiri (lajur 1 & 2)
      canvas.drawLine(
        Offset(gx - 14 * scale, gy - 6 * scale),
        Offset(gx - 3 * scale, gy - 6 * scale),
        p,
      );
      canvas.drawLine(
        Offset(gx - 19 * scale, gy),
        Offset(gx - 6 * scale, gy),
        p,
      );

      // 3 lajur spiral: atas ke atas, tengah ke atas, bawah ke bawah
      drawSpiral(gx + 2 * scale, gy - 6 * scale, 18 * scale, true);
      drawSpiral(gx - 1 * scale, gy, 28 * scale, true);
      drawSpiral(gx - 12 * scale, gy + 6 * scale, 24 * scale, false);
    }

    // 3 kelompok angin bergantian di posisi berbeda biar terasa ramai & hidup
    drawWindGust((t * 1.45) % 1.0, 0.22, 0.85);
    drawWindGust((t * 1.45 + 0.34) % 1.0, 0.56, 0.72);
    drawWindGust((t * 1.45 + 0.68) % 1.0, 0.83, 0.90);

    // Daun dinamis: berayun, berputar 3D (flutter), dan mengikuti embusan angin
    void drawLeaf(double phase, double baseY, double speedBias, double scale, Color col, double seed) {
      final p = (phase + seed) % 1.0;
      // Percepatan halus saat terkena hembusan angin di tengah
      final gust = math.sin(p * math.pi);
      final x = (p + gust * 0.04 * speedBias) * (w + 36) - 18;
      final y = h * baseY +
          math.sin(p * math.pi * 5 + seed * 8) * (7.0 + gust * 4.0) +
          math.cos(p * math.pi * 2.5) * 3.0;
      final angle = math.sin(p * math.pi * 7 + seed * 6) * 0.85 + p * 2.4 * speedBias;
      // Efek membalik 3D saat tertiup angin
      final tiltY = (0.45 + 0.55 * math.cos(p * math.pi * 9 + seed * 10)).abs().clamp(0.32, 1.0);

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(angle);
      canvas.scale(1.0, tiltY);
      final leaf = Path()
        ..moveTo(-7 * scale, 0)
        ..quadraticBezierTo(-1 * scale, -5.2 * scale, 7.5 * scale, 0)
        ..quadraticBezierTo(-1 * scale, 5.2 * scale, -7 * scale, 0)
        ..close();
      canvas.drawPath(leaf, Paint()..color = col);
      // Tangkai & tulang daun tipis agar arah putarnya terlihat jelas
      canvas.drawLine(
        Offset(-8.5 * scale, 0),
        Offset(5.5 * scale, 0),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.45)
          ..strokeWidth = 0.9 * scale
          ..strokeCap = StrokeCap.round,
      );
      canvas.restore();
    }

    // 3 sesi daun berbeda yang terus bergantian
    final lBase = t * 1.15;
    drawLeaf(lBase, 0.22, 1.0, 1.05, const Color(0xFF34D399).withValues(alpha: 0.78), 0.00);
    drawLeaf(lBase, 0.70, -1.0, 0.88, const Color(0xFF60A5FA).withValues(alpha: 0.70), 0.14);

    drawLeaf(lBase, 0.36, 1.1, 0.96, const Color(0xFF10B981).withValues(alpha: 0.68), 0.36);
    drawLeaf(lBase, 0.84, -0.9, 0.80, const Color(0xFF93C5FD).withValues(alpha: 0.78), 0.50);

    drawLeaf(lBase, 0.52, 0.85, 0.92, const Color(0xFF059669).withValues(alpha: 0.62), 0.72);
    drawLeaf(lBase, 0.16, -1.1, 0.76, const Color(0xFF38BDF8).withValues(alpha: 0.68), 0.86);
  }

  @override
  bool shouldRepaint(covariant _SkyBackdropPainter oldDelegate) =>
      oldDelegate.t != t;
}

class _PsShapeBody {
  final int kind; // 0: △, 1: ○, 2: □, 3: ×
  final Color color;
  final double radius;
  double x;
  double y;
  double vx;
  double vy;
  double angle;
  double vAngle;

  _PsShapeBody({
    required this.kind,
    required this.color,
    required this.radius,
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.angle,
    required this.vAngle,
  });
}

/// Latar PlayStation (△ ○ □ ×) tipis yang berputar, memantul dinding, dan
/// saling bertumbukan elastis satu sama lain.
class _AnimatedPsShapesBackdrop extends StatefulWidget {
  final Widget child;
  const _AnimatedPsShapesBackdrop({required this.child});

  @override
  State<_AnimatedPsShapesBackdrop> createState() =>
      _AnimatedPsShapesBackdropState();
}

class _AnimatedPsShapesBackdropState extends State<_AnimatedPsShapesBackdrop> {
  Timer? _timer;
  Size _bounds = const Size(220, 180);
  late final List<_PsShapeBody> _shapes;
  int _tick = 0;

  @override
  void initState() {
    super.initState();
    final rng = math.Random();
    final defs = <(int, Color, double)>[
      (0, const Color(0xFF059669), 18.5), // △ emerald
      (1, const Color(0xFFEF4444), 17.5), // ○ coral
      (2, const Color(0xFF2563EB), 17.5), // □ cobalt
      (3, const Color(0xFF64748B), 17.0), // × slate
    ];
    _shapes = List.generate(defs.length, (i) {
      final (kind, color, rad) = defs[i];
      final dir = rng.nextDouble() * math.pi * 2;
      final speed = 0.55 + rng.nextDouble() * 0.45;
      return _PsShapeBody(
        kind: kind,
        color: color,
        radius: rad,
        x: 24.0 + i * 44.0 + rng.nextDouble() * 14.0,
        y: 26.0 + (i % 2) * 74.0 + rng.nextDouble() * 20.0,
        vx: math.cos(dir) * speed,
        vy: math.sin(dir) * speed,
        angle: rng.nextDouble() * math.pi * 2,
        vAngle: (rng.nextBool() ? 1 : -1) * (0.018 + rng.nextDouble() * 0.022),
      );
    });

    _timer = Timer.periodic(const Duration(milliseconds: 33), (_) {
      if (!mounted) return;
      _stepPhysics();
      setState(() => _tick++);
    });
  }

  void _stepPhysics() {
    final w = _bounds.width;
    final h = _bounds.height;
    if (w < 40 || h < 40) return;

    // 1. Gerak & pantulan dinding
    for (final s in _shapes) {
      s.x += s.vx;
      s.y += s.vy;
      s.angle += s.vAngle;

      if (s.x - s.radius < 2) {
        s.x = s.radius + 2;
        s.vx = s.vx.abs();
        s.vAngle = -s.vAngle;
      } else if (s.x + s.radius > w - 2) {
        s.x = w - 2 - s.radius;
        s.vx = -s.vx.abs();
        s.vAngle = -s.vAngle;
      }

      if (s.y - s.radius < 2) {
        s.y = s.radius + 2;
        s.vy = s.vy.abs();
        s.vAngle = -s.vAngle;
      } else if (s.y + s.radius > h - 2) {
        s.y = h - 2 - s.radius;
        s.vy = -s.vy.abs();
        s.vAngle = -s.vAngle;
      }
    }

    // 2. Tumbukan elastis antar shape (saling mental saat bertemu)
    for (var i = 0; i < _shapes.length; i++) {
      for (var j = i + 1; j < _shapes.length; j++) {
        final a = _shapes[i];
        final b = _shapes[j];
        final dx = b.x - a.x;
        final dy = b.y - a.y;
        final distSq = dx * dx + dy * dy;
        final minDist = a.radius + b.radius + 2;
        if (distSq > 0.0001 && distSq < minDist * minDist) {
          final dist = math.sqrt(distSq);
          final nx = dx / dist;
          final ny = dy / dist;

          // Pisahkan agar tidak menempel
          final overlap = (minDist - dist) * 0.5;
          a.x -= nx * overlap;
          a.y -= ny * overlap;
          b.x += nx * overlap;
          b.y += ny * overlap;

          // Pantulan kecepatan sepanjang garis normal tumbukan
          final rvx = b.vx - a.vx;
          final rvy = b.vy - a.vy;
          final velAlongNormal = rvx * nx + rvy * ny;
          if (velAlongNormal < 0) {
            final impulse = velAlongNormal;
            a.vx += impulse * nx;
            a.vy += impulse * ny;
            b.vx -= impulse * nx;
            b.vy -= impulse * ny;
            a.vAngle = -a.vAngle;
            b.vAngle = -b.vAngle;
          }
        }
      }
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        painter: _PsShapesPainter(
          shapes: _shapes,
          tick: _tick,
          onSize: (s) => _bounds = s,
        ),
        child: widget.child,
      ),
    );
  }
}

class _PsShapesPainter extends CustomPainter {
  final List<_PsShapeBody> shapes;
  final int tick;
  final ValueChanged<Size> onSize;
  const _PsShapesPainter({
    required this.shapes,
    required this.tick,
    required this.onSize,
  });

  @override
  void paint(Canvas canvas, Size size) {
    onSize(size);
    for (final s in shapes) {
      canvas.save();
      canvas.translate(s.x, s.y);
      canvas.rotate(s.angle);
      final p = Paint()
        ..color = s.color.withValues(alpha: 0.22)
        ..strokeWidth = 1.55
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;

      final r = s.radius * 0.78;
      switch (s.kind) {
        case 0: // Segitiga (△)
          final tri = Path()
            ..moveTo(0, -r)
            ..lineTo(r * 0.92, r * 0.78)
            ..lineTo(-r * 0.92, r * 0.78)
            ..close();
          canvas.drawPath(tri, p);
          break;
        case 1: // Bulat (○)
          canvas.drawCircle(Offset.zero, r * 0.88, p);
          break;
        case 2: // Kotak (□)
          canvas.drawRect(
            Rect.fromCenter(center: Offset.zero, width: r * 1.6, height: r * 1.6),
            p,
          );
          break;
        default: // Silang (×)
          final d = r * 0.76;
          canvas.drawLine(Offset(-d, -d), Offset(d, d), p);
          canvas.drawLine(Offset(d, -d), Offset(-d, d), p);
          break;
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _PsShapesPainter oldDelegate) =>
      oldDelegate.tick != tick;
}

class _FloatingTagPainter extends CustomPainter {
  final Color fill;
  final Color accent;
  final Color shadow;

  const _FloatingTagPainter({
    required this.fill,
    required this.accent,
    required this.shadow,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    const cut = 7.0;

    // Bentuk tag miring/terpotong di sudut kanan bawah (gaya sticker/ribbon melayang)
    final path = Path()
      ..moveTo(0, 3)
      ..lineTo(3, 0)
      ..lineTo(w - 2, 0)
      ..lineTo(w, 2)
      ..lineTo(w - cut, h)
      ..lineTo(0, h)
      ..close();

    canvas.drawShadow(path, shadow, 5.0, false);
    canvas.drawPath(
      path,
      Paint()
        ..color = fill
        ..style = PaintingStyle.fill,
    );
    // Garis aksen tipis di sisi bawah tag agar tampak timbul
    canvas.drawLine(
      Offset(0, h),
      Offset(w - cut, h),
      Paint()
        ..color = accent
        ..strokeWidth = 2.0,
    );
  }

  @override
  bool shouldRepaint(covariant _FloatingTagPainter old) =>
      old.fill != fill || old.accent != accent || old.shadow != shadow;
}

class _Habit {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool done;
  final VoidCallback onTap;

  const _Habit({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.done,
    required this.onTap,
  });
}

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

/// Kartu dasar Pilar Harian: label, badge semantik, isi, dan aksi bawah.
class _PilarCard extends StatelessWidget {
  final String label;
  final String badge;
  final Color badgeBg;
  final Color badgeFg;
  final Color badgeBorder;
  final Color accent;
  final String action;
  final VoidCallback onTap;
  final Widget child;

  const _PilarCard({
    required this.label,
    required this.badge,
    required this.badgeBg,
    required this.badgeFg,
    required this.badgeBorder,
    required this.accent,
    required this.action,
    required this.onTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 10),
      decoration: Neu.raised(r: 16, d: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 5,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                label.toUpperCase(),
                maxLines: 1,
                style: const TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 9.5,
                  letterSpacing: 0.7,
                  fontWeight: FontWeight.w800,
                  color: Star.mut,
                ),
              ),
              Container(
                constraints: const BoxConstraints(maxWidth: 66),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: badgeBorder),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    badge,
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      color: badgeFg,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Expanded(child: child),
          const SizedBox(height: 8),
          InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(9),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
              decoration: BoxDecoration(
                color: Star.fill,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: Star.line),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        action,
                        maxLines: 1,
                        style: const TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: Star.ink,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 3),
                  Icon(Icons.arrow_forward_rounded, size: 12, color: accent),
                ],
              ),
            ),
          ),
        ],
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

/// Penyalur impuls scroll ke gelas takar air tanpa memicu rebuild seluruh Beranda.
class _WaterSloshController extends ChangeNotifier {
  double pendingDy = 0;

  void impulse(double dy) {
    pendingDy = dy;
    notifyListeners();
  }
}

/// Gelas takar kaca nyata dengan cairan air reaktif scroll & tap.
class _BeakerWaterWidget extends StatefulWidget {
  final double fillFraction;
  final double paceFraction;
  final double targetLiters;
  final _WaterSloshController scrollImpulse;

  const _BeakerWaterWidget({
    required this.fillFraction,
    required this.paceFraction,
    required this.targetLiters,
    required this.scrollImpulse,
  });

  @override
  State<_BeakerWaterWidget> createState() => _BeakerWaterWidgetState();
}

class _BeakerWaterWidgetState extends State<_BeakerWaterWidget>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  ui.Image? _maskImage;
  late double _waterLevel;
  double _tilt = 0;
  double _tiltVel = 0;
  double _bobY = 0;
  double _bobVel = 0;
  double _waveEnergy = 0;
  double _phase = 0;
  int _scrollBias = 1;
  int _lastScrollDir = 1;
  Duration? _lastElapsed;
  int _lastImpulseMs = 0;

  @override
  void initState() {
    super.initState();
    _waterLevel = widget.fillFraction;
    _ticker = createTicker(_onTick);
    widget.scrollImpulse.addListener(_onScrollImpulse);
    _loadMask();
  }

  Future<void> _loadMask() async {
    try {
      final data = await rootBundle.load('assets/images/beaker_mask.png');
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final frame = await codec.getNextFrame();
      if (mounted) {
        setState(() => _maskImage = frame.image);
      } else {
        frame.image.dispose();
      }
    } catch (_) {
      // Fallback aman bila aset belum tersedia di unit test tanpa bundle penuh.
    }
  }

  @override
  void didUpdateWidget(covariant _BeakerWaterWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((oldWidget.fillFraction - widget.fillFraction).abs() > 0.01) {
      _splash(1, 5.5);
    }
  }

  @override
  void dispose() {
    widget.scrollImpulse.removeListener(_onScrollImpulse);
    _ticker.dispose();
    _maskImage?.dispose();
    super.dispose();
  }

  void _onScrollImpulse() {
    final dy = widget.scrollImpulse.pendingDy;
    final mag = (dy.abs() * 0.30).clamp(0.0, 18.0);
    if (mag < 0.25) return;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final dir = dy >= 0 ? 1 : -1;
    if (nowMs - _lastImpulseMs > 115 || dir != _lastScrollDir) {
      _scrollBias = -_scrollBias;
      _lastImpulseMs = nowMs;
    }
    _lastScrollDir = dir;
    _tiltVel = (_tiltVel + _scrollBias * math.min(2.8, mag * 0.28)).clamp(-7.5, 7.5);
    _bobVel = (_bobVel - dir * math.min(2.0, mag * 0.14)).clamp(-3.2, 3.2);
    _waveEnergy = math.min(12.5, _waveEnergy + math.min(4.6, mag * 0.36));
    _ensureTicker();
  }

  void _splash(int dir, [double strength = 6.5]) {
    _tiltVel += (dir >= 0 ? 1 : -1) * math.min(7.5, strength * 0.65);
    _bobVel += math.min(3.5, strength * 0.25);
    _waveEnergy = math.min(13.0, math.max(_waveEnergy, strength));
    _ensureTicker();
  }

  void _ensureTicker() {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _waterLevel = widget.fillFraction;
      _tilt = 0;
      _tiltVel = 0;
      _bobY = 0;
      _bobVel = 0;
      _waveEnergy = 0;
      setState(() {});
      return;
    }
    if (!_ticker.isActive) {
      _lastElapsed = null;
      _ticker.start();
    }
  }

  void _onTick(Duration elapsed) {
    final dtMs = _lastElapsed == null
        ? 16.0
        : (elapsed - _lastElapsed!).inMicroseconds / 1000.0;
    _lastElapsed = elapsed;
    final dtNorm = (dtMs / 16.6667).clamp(0.4, 2.5);

    _phase += 0.056 * dtNorm;
    _waterLevel +=
        (widget.fillFraction - _waterLevel) * math.min(0.4, 0.12 * dtNorm);
    _tiltVel += (-0.068 * _tilt - 0.056 * _tiltVel) * dtNorm;
    _tilt += _tiltVel * dtNorm;
    _bobVel += (-0.095 * _bobY - 0.14 * _bobVel) * dtNorm;
    _bobY += _bobVel * dtNorm;
    _waveEnergy *= math.pow(0.955, dtNorm).toDouble();
    if (_waveEnergy < 0.02) _waveEnergy = 0;

    setState(() {});

    final settled = _waveEnergy == 0 &&
        _tilt.abs() < 0.03 &&
        _tiltVel.abs() < 0.03 &&
        _bobY.abs() < 0.03 &&
        (widget.fillFraction - _waterLevel).abs() < 0.004;
    if (settled && _ticker.isActive) {
      _waterLevel = widget.fillFraction;
      _ticker.stop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final paceBottomFrac = 0.205 + widget.paceFraction * 0.655;
    return GestureDetector(
      onTap: () {
        iosTapBuzz();
        _splash(1, 7.0);
      },
      child: SizedBox(
        width: 96,
        height: 114,
        child: LayoutBuilder(
          builder: (context, box) {
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _BeakerWaterPainter(
                      maskImage: _maskImage,
                      waterLevel: _waterLevel,
                      tilt: _tilt,
                      bobY: _bobY,
                      waveEnergy: _waveEnergy,
                      phase: _phase,
                    ),
                  ),
                ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: Image.asset(
                      'assets/images/beaker_glass.png',
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
                Positioned(
                  left: box.maxWidth * 0.12,
                  right: box.maxWidth * 0.20,
                  bottom: box.maxHeight * paceBottomFrac,
                  child: IgnorePointer(
                    child: Container(
                      height: 1.2,
                      color: _navy.withValues(alpha: 0.35),
                    ),
                  ),
                ),
                Positioned(
                  right: -2,
                  bottom: box.maxHeight * 0.68,
                  child: const IgnorePointer(
                    child: Text(
                      '2,0',
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 8.5,
                        fontWeight: FontWeight.w700,
                        color: _slate,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: -2,
                  bottom: box.maxHeight * 0.44,
                  child: const IgnorePointer(
                    child: Text(
                      '1,0',
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 8.5,
                        fontWeight: FontWeight.w700,
                        color: _slate,
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _BeakerWaterPainter extends CustomPainter {
  final ui.Image? maskImage;
  final double waterLevel;
  final double tilt;
  final double bobY;
  final double waveEnergy;
  final double phase;

  const _BeakerWaterPainter({
    required this.maskImage,
    required this.waterLevel,
    required this.tilt,
    required this.bobY,
    required this.waveEnergy,
    required this.phase,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final clamped = waterLevel.clamp(0.0, 1.0);
    if (clamped <= 0.002) return;

    final yBase = (h * (0.795 - clamped * 0.655) + bobY)
        .clamp(h * 0.14, h * 0.795);
    final headroom = math.min(yBase - h * 0.12, h * 0.82 - yBase);
    final maxTilt = math.max(2.0, math.min(20.0, headroom * 1.1));
    final safeTilt = tilt.clamp(-maxTilt, maxTilt);

    final rect = Offset.zero & size;
    if (maskImage != null) {
      canvas.saveLayer(rect, Paint());
    }

    // Back wave
    final backPath = Path()..moveTo(0, h);
    for (double x = 0; x <= w; x += 3) {
      final u = x / w - 0.5;
      final b1 = math.sin(x * 0.065 - phase * 1.15 + 0.9) *
          (0.9 + waveEnergy * 0.35);
      final y = (yBase - (1.5 + waveEnergy * 0.14) + u * (-safeTilt * 0.42) + b1)
          .clamp(h * 0.14, h * 0.88);
      backPath.lineTo(x, y);
    }
    backPath.lineTo(w, h);
    backPath.close();
    canvas.drawPath(
      backPath,
      Paint()..color = const Color(0x521A98C4),
    );

    // Front wave body
    final frontPath = Path()..moveTo(0, h);
    final surfacePath = Path();
    var minY = h;
    for (double x = 0; x <= w; x += 3) {
      final u = x / w - 0.5;
      final w1 = math.sin(x * 0.06 + phase * 1.04) * (1.0 + waveEnergy * 0.48);
      final w2 = math.sin(x * 0.13 - phase * 1.64 + 1.2) *
          (0.5 + waveEnergy * 0.28);
      final y = (yBase + u * safeTilt + w1 + w2).clamp(h * 0.14, h * 0.88);
      if (y < minY) minY = y;
      frontPath.lineTo(x, y);
      if (x == 0) {
        surfacePath.moveTo(x, y);
      } else {
        surfacePath.lineTo(x, y);
      }
    }
    frontPath.lineTo(w, h);
    frontPath.close();

    final bodyRect = Rect.fromLTWH(0, math.max(0, minY - 4), w, h - minY + 8);
    canvas.drawPath(
      frontPath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xDB6CCCE8),
            Color(0xE6268EB4),
            Color(0xF0146284),
            Color(0xF70D405A),
          ],
          stops: [0.0, 0.28, 0.72, 1.0],
        ).createShader(bodyRect),
    );

    // Glossy top meniscus stroke
    canvas.drawPath(
      surfacePath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xE0FFFFFF),
    );

    if (maskImage != null) {
      final src = Rect.fromLTWH(
        0,
        0,
        maskImage!.width.toDouble(),
        maskImage!.height.toDouble(),
      );
      canvas.drawImageRect(
        maskImage!,
        src,
        rect,
        Paint()..blendMode = BlendMode.dstIn,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _BeakerWaterPainter old) =>
      old.maskImage != maskImage ||
      old.waterLevel != waterLevel ||
      old.tilt != tilt ||
      old.bobY != bobY ||
      old.waveEnergy != waveEnergy ||
      old.phase != phase;
}

/// Grafik batang mini pengeluaran 7 hari terakhir dengan garis batas jatah harian.
class _FinanceMiniBars extends StatelessWidget {
  final DateTime now;
  final AppState st;
  final int dailyLimit;

  const _FinanceMiniBars({
    required this.now,
    required this.st,
    required this.dailyLimit,
  });

  @override
  Widget build(BuildContext context) {
    const labels = ['S', 'S', 'R', 'K', 'J', 'S', 'M'];
    final vals = List<int>.generate(7, (idx) {
      final d = now.subtract(Duration(days: 6 - idx));
      if (d.month != now.month || d.year != now.year) return 0;
      return st.txnByDay(d.day);
    });
    final maxVal = math.max(
      dailyLimit * 1.35,
      vals.fold<int>(0, math.max).toDouble(),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 32,
          child: Stack(
            alignment: Alignment.bottomCenter,
            children: [
              Positioned(
                left: 0,
                right: 0,
                bottom: (dailyLimit / maxVal) * 28,
                child: Container(
                  height: 1,
                  color: _slate.withValues(alpha: 0.35),
                ),
              ),
              Container(
                padding: const EdgeInsets.only(bottom: 2),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: _navy.withValues(alpha: 0.14),
                    ),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (var i = 0; i < 7; i++) ...[
                      Container(
                        width: 6,
                        height: ((vals[i] / maxVal) * 28).clamp(4.0, 28.0),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(3),
                          color: vals[i] > dailyLimit
                              ? Star.error
                              : (i == 6
                                    ? _navy
                                    : _navy.withValues(alpha: 0.18)),
                        ),
                      ),
                      if (i < 6) const SizedBox(width: 3),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 3),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 7; i++) ...[
              SizedBox(
                width: 6,
                child: Text(
                  labels[(now.subtract(Duration(days: 6 - i)).weekday - 1) % 7],
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Manrope',
                    fontSize: 8.5,
                    fontWeight: i == 6 ? FontWeight.w800 : FontWeight.w600,
                    color: i == 6 ? _navy : _slate,
                  ),
                ),
              ),
              if (i < 6) const SizedBox(width: 3),
            ],
          ],
        ),
      ],
    );
  }
}
