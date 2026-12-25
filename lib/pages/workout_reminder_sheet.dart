// Sheet pengaturan pengingat latihan (notifikasi sistem).
//
// Jadwal diatur sendiri oleh user: hari (boleh lebih dari satu) + jam.
// Dipakai dari halaman Latihan dan Planning supaya jadwal bisa diubah
// tanpa harus mencari menu lain.

import 'package:flutter/material.dart';

import '../services/todo_notifications.dart';
import '../store.dart';
import '../theme.dart';
import '../ui_kit.dart';
import '../widgets.dart';
import '../widgets/sv_time_picker.dart';

Future<void> showWorkoutReminderSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _WorkoutReminderSheet(),
  );
}

class _WorkoutReminderSheet extends StatefulWidget {
  const _WorkoutReminderSheet();

  @override
  State<_WorkoutReminderSheet> createState() => _WorkoutReminderSheetState();
}

class _WorkoutReminderSheetState extends State<_WorkoutReminderSheet> {
  static const _wdNames = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];

  Future<void> _toggleDay(int day) async {
    final st = AppState.I;
    final next = Set<int>.of(st.workoutReminderDays);
    if (next.contains(day)) {
      if (next.length == 1) return; // minimal satu hari
      next.remove(day);
    } else {
      next.add(day);
    }
    await st.setWorkoutReminder(days: next);
    if (mounted) setState(() {});
  }

  Future<void> _pickTime() async {
    final st = AppState.I;
    final picked = await showSvTimePicker(
      context: context,
      title: 'Jam pengingat latihan',
      initialTime: TimeOfDay(
        hour: st.workoutReminderMin ~/ 60,
        minute: st.workoutReminderMin % 60,
      ),
    );
    if (picked == null) return;
    await st.setWorkoutReminder(timeMin: picked.hour * 60 + picked.minute);
    if (mounted) setState(() {});
  }

  Future<void> _askPermission() async {
    await TodoNotif.requestPermission();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final st = AppState.I;
    final on = st.workoutReminderOn;
    return SheetFrame(
      title: 'Pengingat latihan',
      subtitle: 'Hari yang dipilih juga menentukan hari programmu.',
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Ingatkan aku',
                style: sv(15, w: FontWeight.w700),
              ),
            ),
            Switch.adaptive(
              value: on,
              activeThumbColor: Star.onAccent,
              activeTrackColor: Star.star,
              onChanged: (v) async {
                await st.setWorkoutReminder(on: v);
                if (mounted) setState(() {});
              },
            ),
          ],
        ),
        const Divider(height: 20),
        Text('Hari latihan', style: sv(13, w: FontWeight.w700, c: Star.mut)),
        const SizedBox(height: 8),
        Row(
          children: [
            for (var i = 0; i < 7; i++) ...[
              if (i > 0) const SizedBox(width: 5),
              Expanded(
                child: _DayChip(
                  key: Key('hari-latihan-${i + 1}'),
                  label: _wdNames[i],
                  active: st.workoutReminderDays.contains(i + 1),
                  enabled: on,
                  onTap: () => _toggleDay(i + 1),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),
        InkWell(
          onTap: on ? _pickTime : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Jam pengingat',
                    style: sv(15, w: FontWeight.w700),
                  ),
                ),
                Text(
                  st.workoutReminderTimeLabel,
                  style: sv(
                    17,
                    w: FontWeight.w800,
                    c: on ? Star.star : Star.faint,
                    tab: true,
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: Star.faint,
                ),
              ],
            ),
          ),
        ),
        if (!TodoNotif.ready)
          Text(
            'Notifikasi sistem tidak tersedia di perangkat ini. Pengingat tampil sebagai banner di dalam aplikasi.',
            style: sv(12.5, c: Star.mut, h: 1.45),
          )
        else if (!TodoNotif.granted)
          OutlinedButton.icon(
            onPressed: _askPermission,
            icon: const Icon(Icons.notifications_rounded, size: 18),
            label: const Text('Izinkan notifikasi'),
          ),
      ],
      footer: FilledButton(
        onPressed: () {
          iosTapBuzz();
          Navigator.pop(context);
        },
        child: const Text('Selesai'),
      ),
    );
  }
}

class _DayChip extends StatelessWidget {
  final String label;
  final bool active;
  final bool enabled;
  final VoidCallback onTap;
  const _DayChip({
    super.key,
    required this.label,
    required this.active,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? Star.star : Star.fill,
          borderRadius: BorderRadius.circular(9),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            style: TextStyle(
              fontFamily: 'Manrope',
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: active ? Star.onAccent : (enabled ? Star.ink : Star.faint),
            ),
          ),
        ),
      ),
    );
  }
}
