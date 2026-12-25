// Potongan tampilan gerakan yang dipakai halaman Latihan & Choice Plan.

import 'package:flutter/material.dart';

import '../store.dart';
import '../theme.dart';
import '../ui_kit.dart';
import 'move_figure.dart';
import 'session_page.dart';
import 'workout_data.dart';

class MoveThumb extends StatelessWidget {
  final String art;
  final double width;
  const MoveThumb(this.art, {super.key, this.width = 72});

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    padding: const EdgeInsets.fromLTRB(3, 5, 3, 4),
    decoration: BoxDecoration(
      color: Star.fill,
      borderRadius: BorderRadius.circular(13),
    ),
    child: MoveFigure(art, at: .55),
  );
}

/// Baris gerakan: peraga kecil, nama, jumlah.
class MoveRow extends StatelessWidget {
  final PlanItem item;
  final bool last;
  final VoidCallback? onTap;
  final Widget? trailing;
  final Widget? leading;
  const MoveRow(
    this.item, {
    super.key,
    this.last = false,
    this.onTap,
    this.trailing,
    this.leading,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Container(
      margin: const EdgeInsets.only(left: 12),
      padding: const EdgeInsets.fromLTRB(0, 9, 8, 9),
      decoration: BoxDecoration(
        border: last
            ? null
            : const Border(bottom: BorderSide(color: Star.lineSoft)),
      ),
      child: Row(
        children: [
          ?leading,
          MoveThumb(item.art),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.name, style: sv(15, w: FontWeight.w700, h: 1.3)),
                Text(
                  item.summary,
                  style: sv(13, w: FontWeight.w600, c: Star.mut, h: 1.35, tab: true),
                ),
              ],
            ),
          ),
          trailing ??
              const Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: Star.faint,
              ),
        ],
      ),
    ),
  );
}

/// Cara melakukan satu gerakan, dengan peraga bergerak.
Future<void> showMoveGuide(BuildContext context, PlanItem e) => showSvSheet(
  context,
  (_) => SheetFrame(
    title: e.name,
    subtitle: e.muscle,
    children: [
      HillPanel(
        padding: const EdgeInsets.fromLTRB(30, 20, 30, 16),
        radius: 20,
        horizon: .8,
        child: MoveFigure.onDark(e.art, animate: true),
      ),
      const SizedBox(height: 10),
      Text(
        'Bagian oranye adalah otot yang paling bekerja.',
        style: sv(12.5, c: Star.mut),
      ),
      if (e.cue.isNotEmpty) ...[
        const SizedBox(height: 14),
        Text(e.cue, style: sv(15.5, h: 1.55)),
      ],
      const SizedBox(height: 14),
      Text(
        e.rest > 0 && e.sets > 1
            ? '${e.summary}, jeda ${e.rest} detik antar set.'
            : '${e.summary}.',
        style: sv(14, w: FontWeight.w700, h: 1.4),
      ),
    ],
  ),
);

/// Isi satu sesi sebelum dimulai.
Future<void> showPlanSheet(BuildContext context, WorkoutPlan plan) {
  final kcal = kcalFor(AppState.I.weightKg, plan.minutes);
  return showSvSheet(
    context,
    (ctx) => SheetFrame(
      title: plan.title,
      subtitle:
          '${plan.items.length} gerakan, ${plan.minutes} menit, sekitar $kcal kkal',
      footer: FilledButton.icon(
        onPressed: () {
          Navigator.pop(ctx);
          startWorkout(context, plan);
        },
        icon: const Icon(Icons.play_arrow_rounded),
        label: const Text('Mulai sesi'),
      ),
      children: [
        for (var i = 0; i < plan.items.length; i++)
          MoveRow(
            plan.items[i],
            last: i == plan.items.length - 1,
            onTap: () => showMoveGuide(ctx, plan.items[i]),
          ),
      ],
    ),
  );
}
