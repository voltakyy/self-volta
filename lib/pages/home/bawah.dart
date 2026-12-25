// Bagian bawah Beranda: kebiasaan, resep hari ini, dan tautan lain.

import 'dart:async';

import 'package:flutter/material.dart';

import '../../data.dart';
import '../../store.dart';
import '../../theme.dart';
import '../../ui_kit.dart';
import '../../widgets.dart';
import '../recipe_detail_sheet.dart';

class HabitPanel extends StatelessWidget {
  final DateTime now;
  final int routineDays;
  final VoidCallback onOpenTracker;
  const HabitPanel({
    super.key,
    required this.now,
    required this.routineDays,
    required this.onOpenTracker,
  });

  void _toggle(String key) {
    final st = AppState.I;
    final next = !(st.eatenNow[key] ?? false);
    st.eatenNow[key] = next;
    final day = AppState.todayKey;
    if (next) {
      triumphBuzz();
      st.routineMarks.add(RoutineMark(date: day, taskId: 0, title: key));
      st.addXp(25);
    } else {
      iosTapBuzz();
      st.routineMarks.removeWhere((m) => m.date == day && m.title == key);
      st.removeXp(25);
    }
    st.recalculateStreak();
    unawaited(st.save());
  }

  @override
  Widget build(BuildContext context) {
    final d = '${now.year}_${now.month}_${now.day}';
    final done = AppState.I.eatenNow;
    return Panel(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          _row('pola_$d', 'Makan teratur', 'Sarapan, siang, dan malam',
              'assets/images/paket_a.png', done['pola_$d'] ?? false),
          _row('boost_$d', 'Booster berat badan', 'Telur, susu, pisang, madu',
              'assets/images/banana.png', done['boost_$d'] ?? false),
          NavRow(
            icon: Icons.calendar_month_rounded,
            title: 'Rutinitas bulan ini',
            subtitle: routineDays == 0
                ? 'Belum ada hari yang tercatat'
                : '$routineDays hari tercatat',
            last: true,
            onTap: onOpenTracker,
          ),
        ],
      ),
    );
  }

  Widget _row(String key, String title, String sub, String img, bool done) =>
      InkWell(
        onTap: () => _toggle(key),
        child: Container(
          margin: const EdgeInsets.only(left: 16),
          padding: const EdgeInsets.fromLTRB(0, 10, 16, 10),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: Star.lineSoft)),
          ),
          child: Row(
            children: [
              Image.asset(img, width: 34, height: 34, cacheWidth: 120),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: sv(14.5, w: FontWeight.w700, h: 1.3)),
                    Text(sub, style: sv(12.5, c: Star.mut, h: 1.35)),
                  ],
                ),
              ),
              Icon(
                done ? Icons.check_circle_rounded : Icons.circle_outlined,
                size: 27,
                color: done ? Star.star : Star.overlay,
              ),
            ],
          ),
        ),
      );
}

class MealSection extends StatelessWidget {
  final DateTime now;
  final VoidCallback onAll;
  const MealSection({super.key, required this.now, required this.onAll});

  static String _title(String raw) {
    final i = raw.indexOf('|');
    final t = (i >= 0 ? raw.substring(i + 1) : raw).trim();
    return t.replaceAll(RegExp(r'\s*\(.*?\)\s*$'), '');
  }

  @override
  Widget build(BuildContext context) {
    final key = URUTAN[(now.day - 1) % URUTAN.length];
    final pola = POLA[key];
    final macro = MACRO_PAKET[key];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle('Resep hari ini', action: 'Semua resep', onAction: onAll),
        const SizedBox(height: 4),
        Panel(
          key: const Key('home-resep'),
          padding: EdgeInsets.zero,
          onTap: pola == null
              ? null
              : () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  backgroundColor: Colors.transparent,
                  builder: (_) =>
                      RecipeDetailSheet(polaKey: key, pola: pola, macro: macro),
                ),
          child: Row(
            children: [
              Container(
                width: 104,
                height: 116 * MediaQuery.textScalerOf(context).scale(1),
                color: Star.workoutSoft,
                padding: const EdgeInsets.all(8),
                child: Image.asset(
                  'assets/images/paket_${key.toLowerCase()}.png',
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Icon(
                    Icons.restaurant_rounded,
                    size: 32,
                    color: Star.workout,
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        _title(pola?.t ?? 'Menu harian'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: sv(15, w: FontWeight.w800, h: 1.25, ls: -.2),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${rp(pola?.b ?? 20000)} sehari',
                        style: sv(13, w: FontWeight.w700, tab: true),
                      ),
                      Text(
                        '${macro?.k ?? TARGET_KKAL} kkal, ${macro?.p ?? TARGET_P} g protein',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: sv(12.5, c: Star.mut, h: 1.4, tab: true),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class QuickLinks extends StatelessWidget {
  final ValueChanged<String> onNavigate;
  const QuickLinks({super.key, required this.onNavigate});

  @override
  Widget build(BuildContext context) {
    const links = [
      ('booster', 'Booster', Icons.bolt_rounded),
      ('ingin', 'Tabungan', Icons.piano_rounded),
      ('tips', 'Tips masak', Icons.soup_kitchen_rounded),
      ('panduan', 'Panduan', Icons.menu_book_rounded),
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (page, label, icon) in links)
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () {
                iosTapBuzz();
                onNavigate(page);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: Star.surface,
                        borderRadius: BorderRadius.circular(17),
                        border: Border.all(color: Star.lineSoft),
                      ),
                      child: Icon(icon, size: 23, color: Star.ink),
                    ),
                    const SizedBox(height: 6),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(label, style: sv(12, w: FontWeight.w600)),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
