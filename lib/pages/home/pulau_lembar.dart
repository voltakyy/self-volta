// Lembar catatan hari ini untuk latihan, fokus, dan uang: lihat, ubah,
// hapus, dan urungkan tanpa pindah halaman.

import 'dart:async';

import 'package:flutter/material.dart';

import '../../services/focus_timer.dart';
import '../../store.dart';
import '../../theme.dart';
import '../../ui_kit.dart';
import '../../widgets.dart';
import '../money_sheets.dart';
import '../study_page.dart';

/// Satu catatan: ketuk untuk mengubah, tempat sampah untuk menghapus.
class RecRow extends StatelessWidget {
  final IconData icon;
  final String title, sub;
  final Widget? trailing;
  final VoidCallback? onTap, onDelete;
  const RecRow({
    super.key,
    required this.icon,
    required this.title,
    required this.sub,
    this.trailing,
    this.onTap,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(14),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 54),
      child: Row(
        children: [
          Icon(icon, size: 21, color: Star.mut),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: sv(15, w: FontWeight.w700, h: 1.3),
                ),
                Text(sub, style: sv(13, c: Star.mut, h: 1.3)),
              ],
            ),
          ),
          ?trailing,
          if (onDelete != null)
            IconButton(
              tooltip: 'Hapus $title',
              onPressed: () {
                iosTapBuzz();
                onDelete!();
              },
              icon: const Icon(
                Icons.delete_outline_rounded,
                size: 21,
                color: Star.error,
              ),
            ),
        ],
      ),
    ),
  );
}

/// Pesan batal di dalam lembar. Toast biasa tertutup oleh lembarnya.
mixin SheetUndo<T extends StatefulWidget> on State<T> {
  (String, VoidCallback?)? _undo;
  Timer? _undoTimer;

  void note(String text) => _show((text, null));

  /// Sama seperti toast: kesempatan mengurungkan hanya 3 detik.
  void _show((String, VoidCallback?) v) {
    _undoTimer?.cancel();
    _undoTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _undo = null);
    });
    setState(() => _undo = v);
  }

  @override
  void dispose() {
    _undoTimer?.cancel();
    super.dispose();
  }

  void offerUndo(String text, VoidCallback back) => _show((text, back));

  Widget undoBar() {
    final u = _undo;
    if (u == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Material(
        color: Star.ink,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 6, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(u.$1, style: sv(14, c: Colors.white)),
              ),
              if (u.$2 != null)
                TextButton(
                  key: const Key('lembar-urungkan'),
                  onPressed: () {
                    iosTapBuzz();
                    u.$2!();
                    setState(() => _undo = null);
                  },
                  child: Text(
                    'Urungkan',
                    style: sv(
                      14,
                      w: FontWeight.w800,
                      c: const Color(0xFFF0D79A),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

Widget _head(String t) => Padding(
  padding: const EdgeInsets.only(top: 18, bottom: 4),
  child: Text(t, style: sv(15, w: FontWeight.w800)),
);

Widget _none(String t) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 8),
  child: Text(t, style: sv(14, c: Star.mut, h: 1.4)),
);

String clockOf(int epochMs) {
  final d = DateTime.fromMillisecondsSinceEpoch(epochMs);
  return '${d.hour.toString().padLeft(2, '0')}.${d.minute.toString().padLeft(2, '0')}';
}

// ----------------------------------------------------------------- latihan
Future<void> showTrainedSheet(BuildContext context) {
  iosTapBuzz();
  return showSvSheet<void>(context, (_) => const _TrainedSheet());
}

class _TrainedSheet extends StatefulWidget {
  const _TrainedSheet();
  @override
  State<_TrainedSheet> createState() => _TrainedSheetState();
}

class _TrainedSheetState extends State<_TrainedSheet> with SheetUndo {
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AppState.I,
    builder: (context, _) {
      final st = AppState.I;
      final logs = st.workoutLogsOn(AppState.todayKey);
      return SheetFrame(
        title: 'Latihan hari ini',
        children: [
          if (logs.isEmpty) _none('Belum ada sesi tersimpan hari ini.'),
          for (final l in logs)
            RecRow(
              key: ValueKey('sesi-${l.id}'),
              icon: Icons.fitness_center_rounded,
              title: l.title,
              sub:
                  '${l.sets} dari ${l.totalSets} set, ${(l.seconds / 60).round().clamp(1, 999)} menit',
              onDelete: () {
                st.deleteWorkoutLog(l.id);
                offerUndo('${l.title} dihapus', () => st.restoreWorkoutLog(l));
              },
            ),
          undoBar(),
        ],
      );
    },
  );
}

// ------------------------------------------------------------------- fokus
Future<void> showFocusSheet(BuildContext context) {
  iosTapBuzz();
  return showSvSheet<void>(context, (_) => const _FocusSheet());
}

class _FocusSheet extends StatefulWidget {
  const _FocusSheet();
  @override
  State<_FocusSheet> createState() => _FocusSheetState();
}

class _FocusSheetState extends State<_FocusSheet> with SheetUndo {
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([AppState.I, FocusTimer.I]),
    builder: (context, _) {
      final st = AppState.I, t = FocusTimer.I;
      final names = {for (final s in st.studySubjects) s.id: s.name};
      return SheetFrame(
        title: 'Atur fokus',
        subtitle: t.started
            ? 'Sesi sedang berjalan. Akhiri dulu untuk menggantinya.'
            : null,
        children: [
          Text('Pelajaran', style: sv(15, w: FontWeight.w800)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in st.studySubjects)
                ChoiceChip(
                  key: Key('fokus-mapel-${s.id}'),
                  label: Text(s.name),
                  selected: t.subject == s.id,
                  onSelected: t.started
                      ? null
                      : (_) {
                          iosTapBuzz();
                          t.pick(s.id);
                        },
                  showCheckmark: false,
                  selectedColor: Star.ink,
                  backgroundColor: Star.fill,
                  disabledColor: Star.fill,
                  side: BorderSide.none,
                  labelStyle: sv(
                    14,
                    w: FontWeight.w700,
                    c: t.subject == s.id && !t.started
                        ? Colors.white
                        : Star.ink,
                  ),
                ),
              ActionChip(
                key: const Key('fokus-mapel-baru'),
                avatar: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Pelajaran baru'),
                backgroundColor: Star.surface,
                labelStyle: sv(14, w: FontWeight.w700),
                onPressed: () => showStudySubjectSheet(context),
              ),
            ],
          ),
          if (!t.started) ...[
            _head('Lama sesi'),
            Segments<int>(
              items: [for (final p in FocusTimer.presets) (p, '$p menit')],
              value: t.preset,
              onPick: t.setPreset,
            ),
          ],
          _head('Tercatat hari ini'),
          if (st.studyToday.isEmpty) _none('Belum ada sesi hari ini.'),
          for (final x in st.studyToday)
            RecRow(
              icon: Icons.timer_outlined,
              title: names[x.subjectId] ?? 'Pelajaran',
              sub: '${x.minutes} menit',
              trailing: Row(
                children: [
                  IconButton(
                    tooltip: 'Kurangi 5 menit',
                    onPressed: x.minutes <= 5
                        ? null
                        : () => st.updateStudySession(x, x.minutes - 5),
                    icon: const Icon(Icons.remove_rounded, size: 20),
                  ),
                  IconButton(
                    tooltip: 'Tambah 5 menit',
                    onPressed: () => st.updateStudySession(x, x.minutes + 5),
                    icon: const Icon(Icons.add_rounded, size: 20),
                  ),
                ],
              ),
              onDelete: () {
                st.deleteStudySession(x);
                offerUndo(
                  '${x.minutes} menit dihapus',
                  () => st.restoreStudySession(x),
                );
              },
            ),
          undoBar(),
        ],
      );
    },
  );
}

// -------------------------------------------------------------------- uang
Future<void> showMoneyTodaySheet(BuildContext context) {
  iosTapBuzz();
  return showSvSheet<void>(context, (_) => const _MoneyTodaySheet());
}

class _MoneyTodaySheet extends StatefulWidget {
  const _MoneyTodaySheet();
  @override
  State<_MoneyTodaySheet> createState() => _MoneyTodaySheetState();
}

class _MoneyTodaySheetState extends State<_MoneyTodaySheet> with SheetUndo {
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AppState.I,
    builder: (context, _) {
      final st = AppState.I;
      return SheetFrame(
        title: 'Uang hari ini',
        subtitle: 'Ketuk catatan untuk mengubahnya.',
        footer: FilledButton.icon(
          onPressed: () => showMoneyEntry(context),
          icon: const Icon(Icons.add_rounded, size: 20),
          label: const Text('Catat uang'),
        ),
        children: [
          if (st.txnsToday.isEmpty) _none('Belum ada catatan hari ini.'),
          for (final t in st.txnsToday)
            RecRow(
              key: ValueKey('uang-${t.id}'),
              icon: moneyCatIcon(t.kat),
              title: t.ket.isEmpty ? moneyCatLabel(t.kat) : t.ket,
              sub: t.id > 1000000000000
                  ? '${moneyCatLabel(t.kat)}, ${clockOf(t.id)}'
                  : moneyCatLabel(t.kat),
              trailing: Text(
                '${t.isPlus ? '+' : '−'}${rp(t.jml)}',
                style: sv(
                  15,
                  w: FontWeight.w800,
                  c: t.isPlus ? Star.star : Star.ink,
                  tab: true,
                ),
              ),
              onTap: () => showMoneyEntry(context, edit: t),
              onDelete: () {
                final dep = st.savingOfTxn(t.id);
                if (dep != null && !st.savingAllows(dep)) {
                  note(kSavingBlocked);
                  return;
                }
                st.delTxn(t.id);
                offerUndo(
                  '${rp(t.jml)} dihapus',
                  () => st.restoreTxn(t, deposit: dep),
                );
              },
            ),
          undoBar(),
        ],
      );
    },
  );
}
