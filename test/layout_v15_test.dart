// Layar dan lembar v1.5 pada layar kecil dan teks besar: tidak ada yang
// terpotong, dan sesi latihan bisa dijalankan sampai selesai.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:self_volta/pages/home/streak.dart';
import 'package:self_volta/pages/home/water_sheet.dart';
import 'package:self_volta/pages/money_calc.dart';
import 'package:self_volta/pages/money_day_sheet.dart';
import 'package:self_volta/pages/money_sheets.dart';
import 'package:self_volta/pages/notif_settings_sheet.dart';
import 'package:self_volta/pages/prayer_notif_sheet.dart';
import 'package:self_volta/pages/workout_reminder_sheet.dart';
import 'package:self_volta/store.dart';
import 'package:self_volta/theme.dart';
import 'package:self_volta/widgets/sv_avatar.dart';
import 'package:self_volta/workout/move_widgets.dart';
import 'package:self_volta/workout/session_page.dart';
import 'package:self_volta/workout/workout_data.dart';

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await AppState.I.load();
    final loader = FontLoader('Manrope')
      ..addFont(rootBundle.load('assets/fonts/Manrope-Variable.ttf'));
    await loader.load();
    await (FontLoader('Fredoka')
          ..addFont(rootBundle.load('assets/fonts/Fredoka-Variable.ttf')))
        .load();
  });

  final plan = kProgram.first;
  final open = <String, void Function(BuildContext)>{
    'nada sholat': showPrayerNotifSheet,
    'hari beruntun': showStreakSheet,
    'air minum': showWaterSheet,
    'catat uang': (c) => showMoneyEntry(c, kind: MoneyKind.keluar),
    'kalkulator': showMoneyCalc,
    'uang per hari': (c) => showMoneyDay(c, 1),
    'nada tugas': showNotifSettingsSheet,
    'pengingat latihan': showWorkoutReminderSheet,
    'foto profil': showAvatarSheet,
    'isi program': (c) => showPlanSheet(c, plan),
    'cara gerakan': (c) => showMoveGuide(c, plan.items.first),
    'sesi latihan': (c) => startWorkout(c, plan),
  };

  Future<void> show(
    WidgetTester t,
    void Function(BuildContext) go,
    Size size,
    double scale,
  ) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        builder: (c, child) => MediaQuery(
          data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (c) => TextButton(
              onPressed: () => go(c),
              child: const Text('buka'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('buka'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
  }

  for (final e in open.entries) {
    for (final (size, scale) in const [
      (Size(320, 568), 1.0),
      (Size(320, 640), 1.6),
      (Size(360, 800), 2.0),
      (Size(800, 360), 1.3),
    ]) {
      testWidgets('${e.key} ${size.width.toInt()}x${size.height.toInt()} '
          'teks $scale', (t) async {
        await show(t, e.value, size, scale);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 1));
      });
    }
  }

  testWidgets('sesi latihan: selesai semua set, tercatat dan dapat XP', (
    t,
  ) async {
    final st = AppState.I;
    st.workoutLogs.clear();
    await show(t, (c) => startWorkout(c, plan), const Size(360, 800), 1);
    final sets = plan.items.fold(0, (a, e) => a + e.sets);
    final done = find.byKey(const Key('sesi-selesai-set'));
    final skip = find.byKey(const Key('sesi-lanjut'));
    for (var i = 0; i < 400 && st.workoutLogs.isEmpty; i++) {
      if (done.evaluate().isNotEmpty) {
        await t.tap(done);
      } else if (skip.evaluate().isNotEmpty) {
        await t.tap(skip);
      }
      await t.pump(const Duration(seconds: 1));
    }
    expect(st.workoutLogs, hasLength(1));
    expect(st.workoutLogs.single.totalSets, sets);
    expect(st.workoutLogs.single.sets, sets);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });
}
