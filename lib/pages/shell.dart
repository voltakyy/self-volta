import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../tour/tour.dart';
import '../data.dart';
import '../services/backup_service.dart';
import '../services/todo_notifications.dart';
import '../store.dart';
import '../theme.dart';
import '../ui_kit.dart';
import '../widgets.dart';
import '../widgets/permission_onboarding_sheet.dart';
import '../widgets/sv_avatar.dart';
import 'booster_page.dart';
import 'buat_page.dart';
import 'home_page.dart';
import 'tabungan_page.dart';
import 'jadwal_page.dart';
import 'keuangan_page.dart';
import 'minggu_page.dart';
import 'planning_page.dart';
import 'profile_page.dart';
import 'sharp_v_nav_bar.dart';
import 'study_page.dart';
import 'tips_page.dart';
import 'workout_page.dart';
import 'choice_plan_page.dart';
import 'panduan_page.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  String _page = 'home';
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final List<String> _history = [];
  final Set<String> _visitedPages = <String>{};
  bool _showPageSkeleton = false;
  Timer? _skeletonTimer;
  DateTime? _lastBackPressTime;
  Timer? _midnightTicker;
  late final AppLifecycleListener _lifecycle;

  // Nav order:
  // 0: workout ('Latihan')
  // 1: planning ('Makan')
  // 2: home ('Beranda') -> Center tab!
  // 3: keuangan ('Uang')
  // 4: menu ('Menu' -> Drawer)
  int _lastNav = 2;

  // ---- timer global: rollover tengah malam + fallback banner to-do ----
  bool _todoBannerOpen = false;

  @override
  void initState() {
    super.initState();
    _triggerFirstVisitSkeleton(_page);
    _midnightTicker = Timer.periodic(const Duration(seconds: 30), (_) {
      _checkMidnightAndReminders();
    });
    // Fase 1.2: saat aplikasi ditinggalkan/ditutup OS, tulis data yang masih
    // tertahan debounce supaya tidak ada perubahan yang hilang.
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        if (state == AppLifecycleState.paused ||
            state == AppLifecycleState.inactive ||
            state == AppLifecycleState.detached) {
          unawaited(AppState.I.flushNow());
        }
      },
    );
    // Fase 1.3: beri tahu pengguna bila data rusak/pulih saat load, lalu
    // cek apakah izin perangkat (alarm penuh, notifikasi, overlay, baterai)
    // perlu disetujui di awal.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (AppState.I.loadRecovery != null) {
        _showLoadRecoveryDialog();
      } else {
        unawaited(
          Future<void>.delayed(const Duration(milliseconds: 450), () {
            if (mounted) {
              unawaited(
                maybeShowDevicePermissionOnboarding(context)
                    .then((_) => _offerTour()),
              );
            }
          }),
        );
      }
    });
  }

  /// Dialog sekali-tampil setelah `load()` menemukan data rusak.
  void _showLoadRecoveryDialog() {
    final rec = AppState.I.loadRecovery;
    if (rec == null || !mounted) return;
    AppState.I.loadRecovery = null;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(
              rec.recoveredFromBackup
                  ? Icons.restore_rounded
                  : Icons.report_problem_rounded,
              color: rec.recoveredFromBackup ? Star.star : Star.error,
              size: 24,
            ),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'Data sempat rusak',
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          rec.recoveredFromBackup
              ? 'Data utama tidak bisa dibaca, tetapi berhasil dipulihkan dari '
                    'cadangan otomatis (sv_v1_bak).\n\n'
                    'Salinan data rusak disimpan sebagai "${rec.corruptKey}". '
                    'Sebaiknya lakukan Ekspor Data sekarang dari halaman Profil.'
              : 'Data utama rusak DAN cadangan otomatis juga tidak bisa dibaca. '
                    'Aplikasi dimulai dengan data kosong; data lama tidak ditimpa.\n\n'
                    'Salinan data rusak disimpan sebagai "${rec.corruptKey}". '
                    'Segera pulihkan dari file cadangan terakhir lewat '
                    'Profil → Impor Data.',
          style: const TextStyle(
            fontFamily: 'Manrope',
            fontSize: 12.5,
            height: 1.45,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              'Mengerti',
              style: TextStyle(
                fontFamily: 'Manrope',
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          FilledButton.icon(
            onPressed: () => _exportFromRecovery(ctx),
            icon: const Icon(Icons.save_alt_rounded, size: 18),
            label: const Text(
              'Ekspor sekarang',
              style: TextStyle(
                fontFamily: 'Manrope',
                fontWeight: FontWeight.w700,
              ),
            ),
            style: FilledButton.styleFrom(
              backgroundColor: Star.star,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Ekspor langsung dari dialog pemulihan: pengguna tidak perlu mencari
  /// halaman Profil saat data baru saja bermasalah.
  Future<void> _exportFromRecovery(BuildContext dialogCtx) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await AppState.I.flushNow();
      final uri = await BackupService.exportToFile(AppState.I.exportJson());
      if (uri == null) return; // dialog simpan dibatalkan, biarkan dialog tetap
      if (dialogCtx.mounted) Navigator.pop(dialogCtx);
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Cadangan tersimpan. Simpan file itu di tempat aman.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      debugPrint('[Shell] ekspor darurat gagal: $e');
      messenger.showSnackBar(
        SnackBar(
          content: Text('Gagal ekspor: $e'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: Star.error,
        ),
      );
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _midnightTicker?.cancel();
    _skeletonTimer?.cancel();
    _tourTimer?.cancel();
    super.dispose();
  }

  void _checkMidnightAndReminders() {
    if (!mounted) return;
    if (AppState.I.rolloverIfNewDay()) {
      _todoBannerOpen = false;
      ScaffoldMessenger.of(context).clearMaterialBanners();
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Tengah malam — progres latihan direset otomatis dan bonus XP harian terbuka lagi.',
            ),
            behavior: SnackBarBehavior.floating,
            backgroundColor: Star.star,
          ),
        );
    }
    _maybeShowTodoBanner();
  }

  /// Banner in-app hanya berlaku sebagai FALLBACK: bila plugin
  /// notifikasi tidak tersedia (web/desktop) atau izin belum diberikan,
  /// pengingat muncul di dalam aplikasi dengan aksi Selesai & Tunda.
  void _maybeShowTodoBanner() {
    if (!mounted) return;
    if (TodoNotif.ready && TodoNotif.granted) return; // jalur utama: OS
    if (_todoBannerOpen) return;
    final t = AppState.I.popDueTodoReminder();
    if (t == null) return;
    _todoBannerOpen = true;
    void close() {
      ScaffoldMessenger.of(context).clearMaterialBanners();
      _todoBannerOpen = false;
    }

    ScaffoldMessenger.of(context).showMaterialBanner(
      MaterialBanner(
        backgroundColor: Star.bg,
        surfaceTintColor: Colors.transparent,
        content: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              const Icon(
                Icons.notifications_active_rounded,
                color: Star.success,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Pengingat tugas',
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Star.mut,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      t.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: Star.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              close();
              await AppState.I.toggleTodo(t.id);
              // ignore: use_build_context_synchronously
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      t.xp > 0
                          ? 'Tugas selesai (+${t.xp} XP)'
                          : 'Tugas selesai',
                    ),
                    behavior: SnackBarBehavior.floating,
                    backgroundColor: Star.success,
                  ),
                );
              }
            },
            child: const Text(
              'Selesai',
              style: TextStyle(
                fontFamily: 'Manrope',
                fontWeight: FontWeight.w700,
                color: Star.success,
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              close();
              AppState.I.snoozeTodo(t.id);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Pengingat ditunda 10 menit'),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
            child: const Text(
              'Tunda 10 menit',
              style: TextStyle(
                fontFamily: 'Manrope',
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _triggerFirstVisitSkeleton(String page) {
    if (_visitedPages.contains(page)) return;
    _visitedPages.add(page);
    _skeletonTimer?.cancel();
    _showPageSkeleton = true;
    _skeletonTimer = Timer(const Duration(milliseconds: 240), () {
      if (mounted) setState(() => _showPageSkeleton = false);
    });
  }

  /// Halaman yang sudah dilebur ke halaman lain (tautan & riwayat lama).
  static String _resolve(String p) => switch (p) {
    'todo' => 'jadwal',
    'air' => 'home',
    _ => p,
  };

  void _set(String target, {bool addToHistory = true}) {
    final p = _resolve(target);
    if (_page == p) return;
    if (addToHistory) {
      _history.add(_page);
      if (_history.length > 25) _history.removeAt(0);
    }
    // Halaman turunan menyorot tab induknya di bilah bawah.
    final i = switch (p) {
      'workout' || 'choice_plan' => 0,
      'planning' ||
      'booster' ||
      'tips' ||
      'minggu1' ||
      'minggu2' ||
      'buat' => 1,
      'home' || 'jadwal' || 'study' => 2,
      'keuangan' || 'ingin' => 3,
      _ => 4,
    };
    setState(() {
      _page = p;
      _lastNav = i;
      _triggerFirstVisitSkeleton(p);
    });
    if (Tour.I.wants(p)) _queueTour(p);
  }

  @visibleForTesting
  void openPageForTest(String p) => _set(p);

  Timer? _tourTimer;

  /// Buka halamannya lalu mulai turnya, juga bila sudah pernah dilihat.
  void _startTour(String page) {
    _set(page);
    _queueTour(page, force: true);
  }

  void _queueTour(String page, {bool force = false}) {
    _tourTimer?.cancel();
    // Menunggu peralihan halaman dan kerangka kosongnya selesai.
    _tourTimer = Timer(const Duration(milliseconds: 520), () {
      if (!mounted || _page != page || Tour.I.active) return;
      if (!force && !Tour.I.wants(page)) return;
      if (_scaffoldKey.currentState?.isDrawerOpen ?? false) return;
      if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
      ScaffoldMessenger.of(context).clearSnackBars();
      Tour.I.start(context, page);
    });
  }

  Future<void> _offerTour() async {
    if (!mounted || !Tour.I.shouldAsk) return;
    final yes = await askForTour(context);
    await Tour.I.answer(yes);
    if (!mounted) return;
    if (yes) {
      _startTour('home');
    } else {
      svToast(context, 'Turnya bisa dibuka kapan saja lewat Panduan.');
    }
  }

  void _handleBackPress() {
    if (Tour.I.active) {
      Tour.I.skip();
      return;
    }
    // 1. Tutup drawer jika sedang terbuka
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
      _scaffoldKey.currentState?.closeDrawer();
      return;
    }

    // 2. Navigasi mundur sesuai riwayat
    if (_history.isNotEmpty) {
      final prev = _history.removeLast();
      _set(prev, addToHistory: false);
      return;
    }

    // 3. Jika bukan di beranda dan riwayat kosong, kembali ke beranda
    if (_page != 'home') {
      _set('home', addToHistory: false);
      return;
    }

    // 4. Double-tap to exit jika sudah berada di beranda
    final now = DateTime.now();
    if (_lastBackPressTime == null ||
        now.difference(_lastBackPressTime!) > const Duration(seconds: 2)) {
      _lastBackPressTime = now;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Row(
            children: [
              Icon(Icons.touch_app_rounded, color: Star.star, size: 20),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Tekan sekali lagi untuk keluar dari SELF VOLTA',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          backgroundColor: Star.surface2,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        ),
      );
      return;
    }

    SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    // Beranda, To-Do, dan Study memakai kanvas kertas hangat; app bar ikut
    // kanvas itu agar tidak ada sambungan dua nada abu-krem di bagian atas.
    final isPaperPage =
        _page == 'home' || _page == 'jadwal' || _page == 'study';

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _handleBackPress();
      },
      child: Scaffold(
        key: _scaffoldKey,
        appBar: PreferredSize(
          preferredSize: const Size.fromHeight(kToolbarHeight),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: AppBar(
                backgroundColor: isPaperPage ? Paper.canvas : null,
                leading: IconButton(
                  icon: const Icon(Icons.menu_rounded),
                  tooltip: 'Menu Utama',
                  onPressed: () => _scaffoldKey.currentState?.openDrawer(),
                ),
                // Gaya iOS: judul kecil di tengah, aksi berupa ikon tanpa pil warna.
                title: const Text(
                  'SELF VOLTA',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                actions: [
                  IconButton(
                    key: const Key('tur-panduan'),
                    tooltip: 'Panduan',
                    icon: const Icon(Icons.menu_book_outlined),
                    onPressed: () {
                      iosTapBuzz();
                      _set('panduan');
                    },
                  ),
                  ListenableBuilder(
                    listenable: AppState.I,
                    builder: (context, _) {
                      final isProfile = _page == 'profile';
                      return IconButton(
                        tooltip: 'Profil · Level ${AppState.I.level}',
                        onPressed: () {
                          iosTapBuzz();
                          _set('profile');
                        },
                        icon: Icon(
                          isProfile
                              ? Icons.person_rounded
                              : Icons.person_outline_rounded,
                        ),
                      );
                    },
                  ),
                  const SizedBox(width: 4),
                ],
              ),
            ),
          ),
        ),
        drawer: _drawer(),
        body: Stack(
          children: [
            _buildBody(),
            Positioned.fill(
              child: IgnorePointer(
                ignoring: !_showPageSkeleton,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  switchOutCurve: Curves.easeOut,
                  child: _showPageSkeleton
                      ? const _PageSkeletonOverlay()
                      : const SizedBox.shrink(),
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: Center(
          heightFactor: 1.0,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: SharpVBottomNavBar(
              key: const Key('tur-nav'),
              selectedIndex: _lastNav,
              onItemSelected: (i) {
                if (i == 4) {
                  _scaffoldKey.currentState?.openDrawer();
                } else {
                  const map = [
                    'workout',
                    'planning',
                    'home',
                    'keuangan',
                    'profile',
                  ];
                  if (i < map.length) {
                    _set(map[i]);
                    _scaffoldKey.currentState?.closeDrawer();
                  }
                }
              },
              items: const [
                SharpVNavItem(
                  icon: Icons.fitness_center_rounded,
                  label: 'Latihan',
                ),
                SharpVNavItem(icon: Icons.soup_kitchen_rounded, label: 'Makan'),
                SharpVNavItem(icon: Icons.home_rounded, label: 'Beranda'),
                SharpVNavItem(icon: Icons.savings_rounded, label: 'Uang'),
                SharpVNavItem(icon: Icons.menu_rounded, label: 'Menu'),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _drawer() {
    const groups = <(String, List<(String, String, IconData)>)>[
      (
        'Sehari-hari',
        [
          ('home', 'Beranda', Icons.home_rounded),
          ('jadwal', 'Jadwal Harian', Icons.event_note_rounded),
          ('study', 'Fokus belajar', Icons.school_rounded),
        ],
      ),
      (
        'Tubuh',
        [
          ('workout', 'Latihan', Icons.fitness_center_rounded),
          ('choice_plan', 'Choice Plan', Icons.tune_rounded),
        ],
      ),
      (
        'Makan',
        [
          ('planning', 'Jadwal makan & resep', Icons.soup_kitchen_rounded),
          ('buat', 'Kombinasi paket', Icons.add_circle_outline_rounded),
          ('booster', 'Booster berat badan', Icons.bolt_rounded),
          ('tips', 'Tips masak cepat', Icons.timer_outlined),
        ],
      ),
      (
        'Uang',
        [
          ('keuangan', 'Uang', Icons.account_balance_wallet_rounded),
          ('ingin', 'Tabungan', Icons.savings_rounded),
        ],
      ),
      ('Bantuan', [('panduan', 'Panduan', Icons.menu_book_rounded)]),
    ];
    void go(String k) {
      iosTapBuzz();
      _scaffoldKey.currentState?.closeDrawer();
      _set(k);
    }

    return Drawer(
      backgroundColor: Star.surface,
      child: SafeArea(
        child: ListenableBuilder(
          listenable: AppState.I,
          builder: (context, _) => ListView(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 20),
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => go('profile'),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Row(
                    children: [
                      const SvAvatar(size: 52),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppState.I.displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: sv(17, w: FontWeight.w800, ls: -.3),
                            ),
                            Text('Lihat profil', style: sv(13, c: Star.mut)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              for (final (label, items) in groups) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 16, 12, 4),
                  child: Text(
                    label,
                    style: sv(13, w: FontWeight.w700, c: Star.mut),
                  ),
                ),
                for (final (k, title, icon) in items)
                  Material(
                    color: _page == k ? Star.sunken : Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => go(k),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              icon,
                              size: 21,
                              color: _page == k ? Star.star : Star.mut,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Text(
                                title,
                                style: sv(
                                  15,
                                  w: _page == k
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 20, 12, 0),
                child: Text(
                  'SELF VOLTA $APP_VERSION. Semua data tersimpan di HP ini.',
                  style: sv(12, c: Star.faint, h: 1.5),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 140),
      reverseDuration: const Duration(milliseconds: 100),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (child, animation) {
        return FadeTransition(opacity: animation, child: child);
      },
      child: KeyedSubtree(
        key: ValueKey<String>(_page),
        child: _getPageWidget(_page),
      ),
    );
  }

  Widget _getPageWidget(String p) {
    switch (p) {
      case 'home':
        return HomePage(onNavigate: _set);
      case 'jadwal':
        return JadwalPage(onNavigate: _set);
      case 'study':
        return const StudyPage();
      case 'workout':
        return WorkoutPage(onNavigate: _set);
      case 'choice_plan':
        return ChoicePlanPage(onNavigate: _set);
      case 'panduan':
        return PanduanPage(onNavigate: _set, onTour: _startTour);
      case 'planning':
        return PlanningPage(onGo: _set);
      case 'keuangan':
        return KeuanganPage(onNavigate: _set);
      case 'profile':
        return ProfilePage(onNavigate: _set);
      case 'booster':
        return const BoosterPage();
      case 'minggu1':
        return MingguPage(m1: true, onGo: _set);
      case 'minggu2':
        return MingguPage(m1: false, onGo: _set);
      case 'tips':
        return const TipsPage();
      case 'ingin':
        return TabunganPage(onNavigate: _set);
      case 'buat':
        return const BuatPage();
      default:
        return HomePage(onNavigate: _set);
    }
  }
}

/// Overlay skeleton ringan saat pertama kali membuka sebuah halaman di sesi ini.
class _PageSkeletonOverlay extends StatelessWidget {
  const _PageSkeletonOverlay();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Star.bg,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: ListView(
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
            children: const [
              SkeletonBox(width: 140, height: 14, radius: 6),
              SizedBox(height: 8),
              SkeletonBox(width: 220, height: 26, radius: 8),
              SizedBox(height: 18),
              Row(
                children: [
                  Expanded(child: SkeletonBox(height: 148, radius: 16)),
                  SizedBox(width: 12),
                  Expanded(child: SkeletonBox(height: 148, radius: 16)),
                ],
              ),
              SizedBox(height: 18),
              SkeletonBox(height: 112, radius: 16),
              SizedBox(height: 12),
              SkeletonBox(height: 84, radius: 16),
              SizedBox(height: 12),
              SkeletonBox(height: 84, radius: 16),
            ],
          ),
        ),
      ),
    );
  }
}
