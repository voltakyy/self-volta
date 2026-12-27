// Halaman Latihan.
//
// Urutannya mengikuti pertanyaan user saat membuka halaman: "hari ini latihan
// apa?" (sesi hari ini + satu tombol mulai), "minggu ini sudah berapa kali?"
// (strip tujuh hari), baru setelah itu pilihan lain: rencana sendiri, fokus
// otot, peregangan, dan rekam lari/jalan/sepeda.

import 'package:flutter/material.dart';

import '../tour/tour.dart';
import '../data.dart';
import '../store.dart';
import '../theme.dart';
import '../ui_kit.dart';
import '../widgets.dart';
import '../workout/move_figure.dart';
import '../workout/move_widgets.dart';
import '../workout/session_page.dart';
import '../workout/workout_data.dart';
import 'aktivitas_page.dart';
import 'choice_plan_page.dart';
import 'workout_reminder_sheet.dart';

class WorkoutPage extends StatelessWidget {
  final void Function(String)? onNavigate;
  const WorkoutPage({super.key, this.onNavigate});

  static String _key(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AppState.I,
    builder: (_, _) {
      final st = AppState.I;
      final now = DateTime.now();
      final days = st.workoutReminderDays;
      final plan = programFor(now.weekday, days);
      final logs = st.workoutLogsOn(AppState.todayKey);
      final done = logs.where((l) => !l.isStretch).toList();
      return ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 92),
        children: [
          PageHead(
            'Latihan',
            subtitle: 'Kalistenik di kamar, tanpa alat.',
            actions: [
              RoundIcon(
                key: const Key('workout-reminder-btn'),
                icon: st.workoutReminderOn
                    ? Icons.notifications_none_rounded
                    : Icons.notifications_off_outlined,
                tooltip: 'Jadwal dan pengingat latihan',
                onTap: () => showWorkoutReminderSheet(context),
              ),
            ],
          ),
          TourSpot(
            'tur-minggu',
            child: _WeekStrip(now: now, days: days),
          ),
          const SizedBox(height: 14),
          if (done.isNotEmpty)
            TourSpot(
              'tur-sesi',
              child: _DoneHero(log: done.first, now: now, days: days),
            )
          else if (plan != null)
            TourSpot(
              'tur-sesi',
              child: _TodayHero(plan: plan, time: st.workoutReminderTimeLabel),
            )
          else
            TourSpot(
              'tur-sesi',
              child: _RestHero(now: now, days: days),
            ),
          if (plan != null && done.isEmpty) ...[
            const SizedBox(height: 10),
            Panel(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < plan.items.length; i++)
                    MoveRow(
                      plan.items[i],
                      last: i == plan.items.length - 1,
                      onTap: () {
                        iosTapBuzz();
                        showMoveGuide(context, plan.items[i]);
                      },
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 18),
          const SectionTitle('Susun sendiri'),
          const SizedBox(height: 4),
          _ChoiceTeaser(onNavigate: onNavigate),
          const SizedBox(height: 18),
          const SectionTitle('Program mingguan'),
          const SizedBox(height: 4),
          TourSpot('tur-program', child: _ProgramList(days: days)),
          const SizedBox(height: 18),
          const SectionTitle('Fokus satu bagian'),
          const SizedBox(height: 4),
          const _FocusGrid(),
          const SizedBox(height: 18),
          const SectionTitle('Peregangan'),
          const SizedBox(height: 4),
          const _StretchRow(),
          const SizedBox(height: 18),
          const SectionTitle('Lari, jalan, sepeda'),
          const SizedBox(height: 4),
          const AktivitasCard(),
          const SizedBox(height: 18),
          const _SafetyNote(),
          if (st.workoutLogs.isNotEmpty) ...[
            const SizedBox(height: 18),
            const SectionTitle('Riwayat'),
            const SizedBox(height: 4),
            _History(logs: st.workoutLogs.take(5).toList()),
          ],
        ],
      );
    },
  );
}

/// Tujuh hari minggu ini: hari latihan berlingkar, yang selesai terisi.
class _WeekStrip extends StatelessWidget {
  final DateTime now;
  final Set<int> days;
  const _WeekStrip({required this.now, required this.days});

  @override
  Widget build(BuildContext context) {
    final monday = DateTime(now.year, now.month, now.day - now.weekday + 1);
    const names = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
    return Row(
      children: [
        for (var i = 0; i < 7; i++)
          Expanded(
            child: Builder(
              builder: (_) {
                final d = DateTime(monday.year, monday.month, monday.day + i);
                final logs = AppState.I.workoutLogsOn(WorkoutPage._key(d));
                final trained = logs.any((l) => !l.isStretch);
                final planned = days.contains(i + 1);
                final today = i + 1 == now.weekday;
                final missed = planned && !trained && i + 1 < now.weekday;
                return Semantics(
                  label:
                      '${names[i]}: ${trained
                          ? 'selesai'
                          : missed
                          ? 'terlewat'
                          : planned
                          ? 'hari latihan'
                          : 'istirahat'}',
                  child: ExcludeSemantics(
                    child: Column(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: trained
                                ? Star.star
                                : today && planned
                                ? Star.workoutBright
                                : planned
                                ? Star.surface
                                : Colors.transparent,
                            border: planned && !trained && !today
                                ? Border.all(color: Star.line, width: 1.5)
                                : null,
                          ),
                          child: trained
                              ? const Icon(
                                  Icons.check_rounded,
                                  size: 20,
                                  color: Colors.white,
                                )
                              : planned
                              ? Icon(
                                  missed
                                      ? Icons.remove_rounded
                                      : Icons.fitness_center_rounded,
                                  size: 16,
                                  color: today ? Star.ink : Star.faint,
                                )
                              : Container(
                                  width: 6,
                                  height: 6,
                                  decoration: const BoxDecoration(
                                    color: Star.overlay,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                        ),
                        const SizedBox(height: 4),
                        FittedBox(
                          child: Text(
                            names[i],
                            style: sv(
                              12,
                              w: today ? FontWeight.w800 : FontWeight.w500,
                              c: today ? Star.ink : Star.mut,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

class _HeroShell extends StatelessWidget {
  final String art;
  final String title;
  final String line;
  final String button;
  final VoidCallback onTap;
  final Key? buttonKey;
  final bool quiet;
  const _HeroShell({
    required this.art,
    required this.title,
    required this.line,
    required this.button,
    required this.onTap,
    this.buttonKey,
    this.quiet = false,
  });

  @override
  Widget build(BuildContext context) => HillPanel(
    padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
    horizon: .62,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: sv(25, w: FontWeight.w800, c: Colors.white, h: 1.15, ls: -.8),
        ),
        const SizedBox(height: 4),
        Text(line, style: sv(14, c: const Color(0xE6FFFFFF), h: 1.4)),
        Align(
          alignment: Alignment.center,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 250),
            child: MoveFigure(
              art,
              animate: true,
              reps: 6,
              body: const Color(0xFFF1F7F7),
              prop: const Color(0x66FFFFFF),
            ),
          ),
        ),
        const SizedBox(height: 14),
        FilledButton(
          key: buttonKey,
          onPressed: onTap,
          style: FilledButton.styleFrom(
            backgroundColor: quiet ? Colors.white : Star.workoutBright,
            foregroundColor: const Color(0xFF14223F),
            minimumSize: const Size(0, 54),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          child: FittedBox(
            child: Text(
              button,
              style: sv(16, w: FontWeight.w800, c: const Color(0xFF14223F)),
            ),
          ),
        ),
      ],
    ),
  );
}

class _TodayHero extends StatelessWidget {
  final WorkoutPlan plan;
  final String time;
  const _TodayHero({required this.plan, required this.time});

  @override
  Widget build(BuildContext context) => _HeroShell(
    art: plan.art,
    title: plan.title,
    line:
        '${plan.items.length} gerakan, sekitar ${plan.minutes} menit. Dijadwalkan pukul $time.',
    button: 'Mulai latihan',
    buttonKey: const Key('latihan-mulai'),
    onTap: () => startWorkout(context, plan),
  );
}

class _DoneHero extends StatelessWidget {
  final WorkoutLog log;
  final DateTime now;
  final Set<int> days;
  const _DoneHero({required this.log, required this.now, required this.days});

  @override
  Widget build(BuildContext context) {
    final cool = kStretchPlans.first;
    return _HeroShell(
      art: 'child',
      quiet: true,
      title: 'Latihan hari ini selesai',
      line:
          '${log.title}: ${log.sets} set dalam ${(log.seconds / 60).round().clamp(1, 999)} menit. '
          '${_nextLabel(now, days)}',
      button: 'Pendinginan ${cool.minutes} menit',
      onTap: () => startWorkout(context, cool),
    );
  }
}

class _RestHero extends StatelessWidget {
  final DateTime now;
  final Set<int> days;
  const _RestHero({required this.now, required this.days});

  @override
  Widget build(BuildContext context) {
    final p = kStretchPlans.first;
    return _HeroShell(
      art: p.art,
      quiet: true,
      title: 'Hari pemulihan',
      line: 'Otot tumbuh saat istirahat. ${_nextLabel(now, days)}',
      button: 'Peregangan ${p.minutes} menit',
      onTap: () => startWorkout(context, p),
    );
  }
}

String _nextLabel(DateTime now, Set<int> days) {
  for (var i = 1; i <= 7; i++) {
    final wd = (now.weekday - 1 + i) % 7 + 1;
    if (!days.contains(wd)) continue;
    final p = programFor(wd, days)!;
    final when = i == 1 ? 'besok' : 'hari ${HARI_ID[wd]}';
    return 'Berikutnya ${p.title} $when.';
  }
  return '';
}

class _ChoiceTeaser extends StatelessWidget {
  final void Function(String)? onNavigate;
  const _ChoiceTeaser({this.onNavigate});

  /// Dua gerakan dengan peraga berbeda, kalau ada.
  static List<PlanItem> _peek(List<PlanItem> items) {
    final seen = <String>{};
    final out = [
      for (final e in items)
        if (seen.add(e.art)) e,
    ];
    return out.take(2).toList();
  }

  @override
  Widget build(BuildContext context) {
    final st = AppState.I;
    final f = choiceFocusOf(st.choiceFocus);
    final items = st.choicePlan(f.id);
    final edited = st.choiceEdited(f.id);
    return Panel(
      key: const Key('latihan-choice'),
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
      onTap: () => onNavigate != null
          ? onNavigate!('choice_plan')
          : pushPage(context, ChoicePlanPage(onNavigate: onNavigate)),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Choice Plan', style: sv(16, w: FontWeight.w800, h: 1.25)),
                const SizedBox(height: 3),
                Text(
                  edited && items.isNotEmpty
                      ? 'Rencanamu: ${f.label.toLowerCase()}, ${items.length} gerakan, ${planMinutes(items)} menit'
                      : 'Pilih gerakan, set, jeda, dan durasi sesukamu',
                  style: sv(13, c: Star.mut, h: 1.4),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          // Dua gerakan sebagai cuplikan rencana.
          for (final e in _peek(items.isEmpty ? defaultChoice('push') : items))
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: MoveThumb(e.art, width: 58),
            ),
        ],
      ),
    );
  }
}

class _ProgramList extends StatelessWidget {
  final Set<int> days;
  const _ProgramList({required this.days});

  @override
  Widget build(BuildContext context) {
    final sorted = days.toList()..sort();
    final n = sorted.isEmpty ? kProgram.length : sorted.length;
    return Panel(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < n; i++)
            Builder(
              builder: (_) {
                final p = kProgram[i % kProgram.length];
                return NavRow(
                  leading: MoveThumb(p.art, width: 64),
                  title: p.title,
                  subtitle: sorted.isEmpty
                      ? '${p.focus}, ${p.minutes} menit'
                      : '${HARI_ID[sorted[i]]}, ${p.minutes} menit',
                  last: i == n - 1,
                  onTap: () => showPlanSheet(context, p),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _FocusGrid extends StatelessWidget {
  const _FocusGrid();

  @override
  Widget build(BuildContext context) {
    Widget tile(WorkoutPlan p) => Expanded(
      child: Panel(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
        onTap: () => showPlanSheet(context, p),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: MoveFigure(p.art, at: .6),
            ),
            const SizedBox(height: 8),
            Text(
              p.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: sv(15, w: FontWeight.w800, h: 1.25),
            ),
            Text(
              '${p.items.length} gerakan, ${p.minutes} mnt',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: sv(12.5, c: Star.mut, h: 1.4),
            ),
          ],
        ),
      ),
    );
    return Column(
      children: [
        Row(
          children: [
            tile(kFocusPlans[0]),
            const SizedBox(width: 10),
            tile(kFocusPlans[1]),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            tile(kFocusPlans[2]),
            const SizedBox(width: 10),
            tile(kFocusPlans[3]),
          ],
        ),
      ],
    );
  }
}

class _StretchRow extends StatelessWidget {
  const _StretchRow();

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 150 + (MediaQuery.textScalerOf(context).scale(1) - 1) * 64,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      physics: const BouncingScrollPhysics(),
      itemCount: kStretchPlans.length,
      separatorBuilder: (_, _) => const SizedBox(width: 10),
      itemBuilder: (_, i) {
        final p = kStretchPlans[i];
        return SizedBox(
          width: 152,
          child: Panel(
            color: const Color(0xFFDFF1EF),
            border: false,
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
            onTap: () => showPlanSheet(context, p),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Center(
                    child: MoveFigure(
                      p.art,
                      at: .4,
                      accent: Star.nebula,
                      prop: const Color(0xFFA9CFCB),
                    ),
                  ),
                ),
                Text(
                  p.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: sv(14.5, w: FontWeight.w800, h: 1.25),
                ),
                Text(
                  '${p.minutes} menit',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: sv(12, c: Star.mut, h: 1.35),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _SafetyNote extends StatelessWidget {
  const _SafetyNote();

  @override
  Widget build(BuildContext context) => Panel(
    padding: EdgeInsets.zero,
    child: Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 16),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        iconColor: Star.mut,
        collapsedIconColor: Star.mut,
        title: Text('Supaya aman', style: sv(15, w: FontWeight.w800)),
        children: [
          for (final t in const [
            'Latihan paling cepat 2 jam setelah makan besar.',
            'Pull up hanya di kusen beton atau palang yang kuat, alasi handuk.',
            'Turun pelan 3 detik. Berhenti kalau sendi terasa nyeri.',
            'Tambah repetisi tiap 10 sampai 14 hari, dan ringankan di minggu ke-4.',
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: Icon(
                      Icons.check_rounded,
                      size: 17,
                      color: Star.star,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(t, style: sv(13.5, h: 1.45))),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}

class _History extends StatelessWidget {
  final List<WorkoutLog> logs;
  const _History({required this.logs});

  @override
  Widget build(BuildContext context) => Panel(
    padding: EdgeInsets.zero,
    child: Column(
      children: [
        for (var i = 0; i < logs.length; i++)
          Builder(
            builder: (_) {
              final l = logs[i];
              final d = DateTime.parse(l.date);
              return NavRow(
                title: l.title,
                subtitle:
                    '${d.day} ${BULAN_ID[d.month]}, ${l.sets} dari ${l.totalSets} set',
                value: '${(l.seconds / 60).round().clamp(1, 999)} mnt',
                last: i == logs.length - 1,
              );
            },
          ),
      ],
    ),
  );
}
