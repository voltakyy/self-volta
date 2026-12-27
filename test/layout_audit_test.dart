import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:self_volta/data.dart';
import 'package:self_volta/store.dart';
import 'package:self_volta/theme.dart';
import 'package:self_volta/services/prayer_service.dart';
import 'package:self_volta/pages/booster_page.dart';
import 'package:self_volta/pages/buat_page.dart';
import 'package:self_volta/pages/choice_plan_page.dart';
import 'package:self_volta/pages/home_page.dart';
import 'package:self_volta/pages/tabungan_page.dart';
import 'package:self_volta/pages/jadwal_page.dart';
import 'package:self_volta/pages/keuangan_page.dart';
import 'package:self_volta/pages/minggu_page.dart';
import 'package:self_volta/pages/panduan_page.dart';
import 'package:self_volta/pages/planning_page.dart';
import 'package:self_volta/pages/profile/kesehatan_page.dart';
import 'package:self_volta/pages/profile_page.dart';
import 'package:self_volta/pages/tips_page.dart';
import 'package:self_volta/pages/workout_page.dart';
import 'package:self_volta/pages/study_page.dart';

/// Audit layout: semua halaman dipompa pada lebar sempit & font scale besar.
/// Gagal bila ada RenderFlex overflow / overflow horizontal-vertikal.
void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await AppState.I.load();
    // Panaskan singleton (timer detik) di luar FakeAsync agar tidak tersisa
    // sebagai pending timer pada test pertama.
    PrayerService.instance;
    // Muat font asli agar lebar teks di test sama dengan di HP
    // (font bawaan flutter_test membuat semua glyph selebar kotak).
    final loader = FontLoader('Manrope')
      ..addFont(rootBundle.load('assets/fonts/Manrope-Variable.ttf'));
    await loader.load();
    await (FontLoader('Fredoka')
          ..addFont(rootBundle.load('assets/fonts/Fredoka-Variable.ttf')))
        .load();
  });

  final pages = <String, Widget Function()>{
    'Beranda': () => HomePage(onNavigate: (_) {}),
    'Profil': () => ProfilePage(onNavigate: (_) {}),
    'Latihan': () => const WorkoutPage(),
    'Planning': () => const PlanningPage(),
    'Keuangan': () => const KeuanganPage(),
    'Booster': () => const BoosterPage(),
    'Tips': () => const TipsPage(),
    'Panduan': () => const PanduanPage(),
    'Jadwal': () => JadwalPage(onNavigate: (_) {}),
    'Study': () => const StudyPage(),
    'Choice Plan': () => const ChoicePlanPage(),
    'Ingin': () => const TabunganPage(),
    'Buat Kombinasi': () => const BuatPage(),
    'Minggu 1-2': () => const MingguPage(m1: true, onGo: _noop),
  };

  for (final entry in pages.entries) {
    for (final size in const [Size(360, 800), Size(412, 915)]) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('${entry.key} ${size.width.toInt()}x${size.height.toInt()} '
            'scale $scale tidak overflow', (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final problems = <String>[];
          final old = FlutterError.onError;
          FlutterError.onError = (details) {
            problems.add(details.exceptionAsString());
          };

          try {
            await tester.pumpWidget(
              MaterialApp(
                theme: buildTheme(),
                home: MediaQuery(
                  data: MediaQueryData(
                    size: size,
                    textScaler: TextScaler.linear(scale),
                  ),
                  child: Scaffold(body: entry.value()),
                ),
              ),
            );
            await tester.pump(const Duration(milliseconds: 50));
            await tester.pump(const Duration(milliseconds: 300));
          } finally {
            FlutterError.onError = old;
          }
          expect(problems, isEmpty, reason: problems.join('\n'));
        });
      }
    }
  }

  // Seluruh isi halaman (viewport sangat tinggi supaya list malas ikut
  // dibangun) — menangkap overflow di bagian bawah yang tak terlihat awal.
  for (final entry in pages.entries) {
    for (final w in const [360.0, 412.0]) {
      testWidgets('${entry.key} penuh ${w.toInt()}px tidak overflow', (
        tester,
      ) async {
        tester.view.physicalSize = Size(w, 7000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final problems = <String>[];
        final old = FlutterError.onError;
        FlutterError.onError = (details) {
          problems.add(details.exceptionAsString());
        };
        try {
          await tester.pumpWidget(
            MaterialApp(
              theme: buildTheme(),
              home: Scaffold(body: entry.value()),
            ),
          );
          await tester.pump(const Duration(milliseconds: 50));
          await tester.pump(const Duration(milliseconds: 300));
        } finally {
          FlutterError.onError = old;
        }
        expect(problems, isEmpty, reason: problems.join('\n'));
      });
    }
  }

  // Sheet pengingat latihan: layar pendek + font besar tidak boleh overflow.
  for (final size in const [Size(320, 568), Size(360, 800)]) {
    for (final scale in const [1.0, 1.3]) {
      testWidgets('Sheet pengingat latihan ${size.width.toInt()}x'
          '${size.height.toInt()} scale $scale tidak overflow', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final problems = <String>[];
        final old = FlutterError.onError;
        FlutterError.onError = (details) {
          problems.add(details.exceptionAsString());
        };

        try {
          await tester.pumpWidget(
            MaterialApp(
              theme: buildTheme(),
              home: MediaQuery(
                data: MediaQueryData(
                  size: size,
                  textScaler: TextScaler.linear(scale),
                ),
                child: const Scaffold(body: WorkoutPage()),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 300));
          await tester.tap(find.byKey(const Key('workout-reminder-btn')));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
        } finally {
          FlutterError.onError = old;
        }
        expect(problems, isEmpty, reason: problems.join('\n'));
      });
    }
  }

  // Sheet anggaran Keuangan: layar pendek + font besar tidak boleh overflow.
  for (final size in const [Size(320, 568), Size(360, 800)]) {
    for (final scale in const [1.0, 1.3]) {
      testWidgets('Sheet anggaran ${size.width.toInt()}x'
          '${size.height.toInt()} scale $scale tidak overflow', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final problems = <String>[];
        final old = FlutterError.onError;
        FlutterError.onError = (details) {
          problems.add(details.exceptionAsString());
        };

        try {
          await tester.pumpWidget(
            MaterialApp(
              theme: buildTheme(),
              home: MediaQuery(
                data: MediaQueryData(
                  size: size,
                  textScaler: TextScaler.linear(scale),
                ),
                child: const Scaffold(body: KeuanganPage()),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 300));
          await tester.tap(find.byKey(const Key('uang-atur')));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
          expect(find.byKey(const Key('budget-simpan')), findsOneWidget);
        } finally {
          FlutterError.onError = old;
        }
        expect(problems, isEmpty, reason: problems.join('\n'));
      });
    }
  }

  // Sheet parameter profil: stepper berat/tinggi/usia harus muat di layar
  // sempit, termasuk saat font diperbesar.
  for (final size in const [Size(360, 800), Size(412, 915)]) {
    for (final scale in const [1.0, 1.3]) {
      testWidgets('Sheet parameter profil ${size.width.toInt()}x'
          '${size.height.toInt()} scale $scale tidak overflow', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final problems = <String>[];
        final old = FlutterError.onError;
        FlutterError.onError = (details) {
          problems.add(details.exceptionAsString());
        };

        try {
          await tester.pumpWidget(
            MaterialApp(
              theme: buildTheme(),
              home: MediaQuery(
                data: MediaQueryData(
                  size: size,
                  textScaler: TextScaler.linear(scale),
                ),
                child: const KesehatanPage(),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 300));
          final edit = find.byKey(const Key('kesehatan-ubah'));
          await tester.ensureVisible(edit);
          await tester.pump(const Duration(milliseconds: 100));
          await tester.tap(edit);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
          expect(find.byKey(const Key('tubuh-berat')), findsOneWidget);
        } finally {
          FlutterError.onError = old;
        }
        expect(problems, isEmpty, reason: problems.join('\n'));
      });
    }
  }

  // Sheet notifikasi & editor tugas: layar pendek + font besar.
  for (final sheet in const ['notif', 'editor']) {
    for (final size in const [Size(320, 568), Size(360, 800)]) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('Sheet $sheet ${size.width.toInt()}x${size.height.toInt()} '
            'scale $scale tidak overflow', (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final problems = <String>[];
          final old = FlutterError.onError;
          FlutterError.onError = (details) {
            problems.add(details.exceptionAsString());
          };

          try {
            await tester.pumpWidget(
              MaterialApp(
                theme: buildTheme(),
                home: MediaQuery(
                  data: MediaQueryData(
                    size: size,
                    textScaler: TextScaler.linear(scale),
                  ),
                  child: Scaffold(body: JadwalPage(onNavigate: (_) {})),
                ),
              ),
            );
            await tester.pump(const Duration(milliseconds: 300));
            await tester.tap(
              find.byKey(
                Key(sheet == 'notif' ? 'jadwal-notif' : 'jadwal-add'),
              ),
            );
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 500));
          } finally {
            FlutterError.onError = old;
          }
          expect(problems, isEmpty, reason: problems.join('\n'));
        });
      }
    }
  }

  // ---- Beranda hasil rebuild -------------------------------------------
  // Fokus: kartu "Hari Ini" & "Menu Makanan" tetap rapi saat data padat,
  // font scale 1.3, dan status kebiasaan berubah.

  Future<void> pumpHome(
    WidgetTester tester, {
    required Size size,
    required double scale,
    ValueChanged<String>? onNavigate,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: MediaQuery(
          data: MediaQueryData(
            size: size,
            textScaler: TextScaler.linear(scale),
          ),
          child: Scaffold(body: HomePage(onNavigate: onNavigate ?? _noop)),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('Beranda padat 360 scale 1.3 tidak overflow', (tester) async {
    tester.view.physicalSize = const Size(360, 7000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final oldTodos = List<SvTask>.from(AppState.I.todos);
    final oldEaten = Map<String, bool>.from(AppState.I.eaten);
    addTearDown(() {
      AppState.I.todos = oldTodos;
      AppState.I.eaten
        ..clear()
        ..addAll(oldEaten);
    });

    final date = AppState.todayKey;
    AppState.I.todos = [
      SvTask(
        id: 901,
        title: 'Beli galon air mineral',
        date: date,
        timeMin: 420,
        cat: 'Pribadi',
        note: 'Galon kosong di dapur',
        pri: 2,
      ),
      SvTask(
        id: 902,
        title: 'Bayar kos bulan ini',
        date: date,
        timeMin: 750,
        cat: 'Keuangan',
        done: true,
      ),
      SvTask(
        id: 903,
        title: 'Review materi kuliah yang judulnya panjang sekali',
        date: date,
        cat: 'Study',
      ),
      SvTask(
        id: 904,
        title: 'Jalan pagi',
        date: date,
        timeMin: 300,
        cat: 'Kesehatan',
        repeat: 'harian',
      ),
      SvTask(id: 905, title: 'Tugas kelima', date: date, timeMin: 1080),
      SvTask(id: 906, title: 'Tugas keenam', date: date, timeMin: 1200),
    ];

    final problems = <String>[];
    final old = FlutterError.onError;
    FlutterError.onError = (details) {
      problems.add(details.exceptionAsString());
    };
    try {
      await pumpHome(tester, size: const Size(360, 7000), scale: 1.3);
    } finally {
      FlutterError.onError = old;
    }

    expect(problems, isEmpty, reason: problems.join('\n'));
    expect(find.text('Rutinitas bulan ini'), findsOneWidget);
    // Yang tampil hanya tugas terdekat; sisanya cukup dibuka di Jadwal.
    expect(find.byKey(const Key('pilar-jadwal')), findsOneWidget);
    expect(find.text('Tugas keenam'), findsNothing);
  });

  testWidgets('Beranda: centang kebiasaan tidak menggeser baris', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final oldEaten = Map<String, bool>.from(AppState.I.eaten);
    addTearDown(() {
      AppState.I.eaten
        ..clear()
        ..addAll(oldEaten);
    });

    await pumpHome(tester, size: const Size(360, 3000), scale: 1.0);
    // Tunggu timer & animasi masuk Beranda selesai bertahap agar posisi baris stabil.
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    await tester.ensureVisible(find.text('Booster berat badan'));
    await tester.pump(const Duration(milliseconds: 100));

    final air = find.text('Makan teratur');
    final slot = find.byKey(const Key('pilar-tambah'));
    final beforeAir = tester.getRect(air);
    final beforeSlot = tester.getRect(slot);

    await tester.tap(find.text('Booster berat badan'));
    await tester.pump(const Duration(milliseconds: 500));

    expect(tester.getRect(air), beforeAir);
    expect(tester.getRect(slot), beforeSlot);

    final now = DateTime.now();
    expect(
      AppState.I.eaten['boost_${now.year}_${now.month}_${now.day}'],
      isTrue,
    );

    // Biarkan timer throttle AppState.save selesai sebelum tree dibuang.
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('Beranda: resep mengikuti paket hari ini', (tester) async {
    tester.view.physicalSize = const Size(360, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await pumpHome(tester, size: const Size(360, 3000), scale: 1.0);
    // Senin paket A sampai Minggu paket G, sama dengan halaman Makan.
    expect(paketOf(DateTime(2026, 12, 21)), 'A');
    expect(paketOf(DateTime(2026, 12, 27)), 'G');
    expect(find.byKey(const Key('home-resep')), findsOneWidget);
  });

  testWidgets('Beranda: Jadwal dan resep membuka halamannya', (tester) async {
    tester.view.physicalSize = const Size(360, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    String? nav;
    await pumpHome(
      tester,
      size: const Size(360, 3000),
      scale: 1.0,
      onNavigate: (page) => nav = page,
    );
    await tester.pump(const Duration(milliseconds: 2400));
    await tester.tap(find.byKey(const Key('pilar-jadwal')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('jadwal-semua')));
    await tester.pump(const Duration(milliseconds: 60));
    expect(nav, 'jadwal');
    await tester.tap(find.text('Semua resep'));
    await tester.pump(const Duration(milliseconds: 60));
    expect(nav, 'planning');
    await tester.pump(const Duration(milliseconds: 500));
  });

  testWidgets('Beranda: Tambah tugas membuka editor', (tester) async {
    tester.view.physicalSize = const Size(360, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await pumpHome(tester, size: const Size(360, 3000), scale: 1.0);
    await tester.pump(const Duration(milliseconds: 2400));
    await tester.tap(find.byKey(const Key('pilar-jadwal')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('pilar-tambah')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Tugas'), findsOneWidget);
    expect(find.text('Alarm'), findsOneWidget);
  });
}

void _noop(String _) {}
