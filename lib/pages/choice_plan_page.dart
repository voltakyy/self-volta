// Choice Plan: susun sesi latihan sendiri.
//
// Alur halaman: pilih titik mulai -> atur durasi (rencana ikut menyesuaikan)
// -> ubah/urutkan/tambah gerakan -> mulai. Semua perubahan tersimpan per
// titik mulai, jadi rencana tidak hilang saat halaman ditutup.
//
// Durasi & kalori dihitung dari isi rencana (set, repetisi, jeda), bukan
// angka terpisah: lihat planMinutes / kcalFor di workout_data.dart.

import 'package:flutter/material.dart';

import '../tour/tour.dart';
import '../store.dart';
import '../theme.dart';
import '../ui_kit.dart';
import '../widgets.dart';
import '../workout/move_figure.dart';
import '../workout/move_widgets.dart';
import '../workout/session_page.dart';
import '../workout/workout_data.dart';

class ChoicePlanPage extends StatelessWidget {
  final void Function(String)? onNavigate;
  const ChoicePlanPage({super.key, this.onNavigate});

  void _set(String focus, List<PlanItem> items) =>
      AppState.I.setChoicePlan(focus, items);

  void _pickMinutes(BuildContext context, String focus, int minutes) {
    final st = AppState.I;
    st.setChoiceMinutes(minutes);
    if (minutes == 0) return;
    final items = st.choicePlan(focus);
    if (items.isEmpty) return;
    final next = fitToMinutes(items, minutes, focus);
    _set(focus, next);
    svToast(
      context,
      'Rencana disesuaikan: ${next.length} gerakan, ${planMinutes(next)} menit',
      action: SnackBarAction(
        label: 'Urungkan',
        onPressed: () {
          st.setChoiceMinutes(0);
          _set(focus, items);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AppState.I,
    builder: (context, _) {
      final st = AppState.I;
      final focus = choiceFocusOf(st.choiceFocus);
      final items = st.choicePlan(focus.id);
      final minutes = planMinutes(items);
      final page = Column(
        children: [
          Expanded(
            child: ListView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                PageHead(
                  'Choice Plan',
                  subtitle: 'Sesi latihan yang kamu susun sendiri.',
                  actions: [
                    if (onNavigate != null)
                      RoundIcon(
                        icon: Icons.arrow_back_rounded,
                        tooltip: 'Kembali ke Latihan',
                        onTap: () => onNavigate!('workout'),
                      ),
                  ],
                ),
                Text('Mulai dari', style: sv(15, w: FontWeight.w800)),
                const SizedBox(height: 8),
                TourSpot('tur-fokus', child: _FocusPicker(value: focus.id)),
                const SizedBox(height: 18),
                Text('Durasi', style: sv(15, w: FontWeight.w800)),
                const SizedBox(height: 8),
                TourSpot(
                  'tur-durasi',
                  child: Segments<int>(
                    value: st.choiceMinutes,
                    items: const [
                      (0, 'Bebas'),
                      (15, '15 mnt'),
                      (25, '25 mnt'),
                      (35, '35 mnt'),
                      (50, '50 mnt'),
                    ],
                    onPick: (m) => _pickMinutes(context, focus.id, m),
                  ),
                ),
                const SizedBox(height: 12),
                SectionTitle(
                  'Gerakan',
                  note: items.length > 1
                      ? 'Tahan dan geser untuk mengurutkan'
                      : null,
                  action: st.choiceEdited(focus.id) && focus.moves.isNotEmpty
                      ? 'Kembalikan awal'
                      : null,
                  onAction: () {
                    final old = items;
                    st.setChoiceMinutes(0);
                    st.resetChoicePlan(focus.id);
                    svToast(
                      context,
                      'Rencana ${focus.label.toLowerCase()} kembali ke awal',
                      action: SnackBarAction(
                        label: 'Urungkan',
                        onPressed: () => _set(focus.id, old),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 6),
                if (items.isEmpty)
                  _Empty(onAdd: () => _add(context, focus.id, items))
                else
                  TourSpot(
                    'tur-gerakan',
                    child: _MoveList(
                      focus: focus.id,
                      items: items,
                      onEdit: (i) => _edit(context, focus.id, items, i),
                      onChange: (v) => _set(focus.id, v),
                    ),
                  ),
                if (items.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    key: const Key('choice-tambah'),
                    onPressed: () => _add(context, focus.id, items),
                    icon: const Icon(Icons.add_rounded, size: 20),
                    label: const Text('Tambah gerakan'),
                  ),
                ],
              ],
            ),
          ),
          _StartBar(
            items: items,
            minutes: minutes,
            onStart: () => startWorkout(
              context,
              WorkoutPlan(
                id: 'choice',
                title: 'Choice Plan ${focus.label.toLowerCase()}',
                focus: focus.label,
                art: items.first.art,
                items: items,
              ),
            ),
          ),
        ],
      );
      // Bila dibuka sebagai halaman sendiri (bukan tab), beri kerangka.
      if (Scaffold.maybeOf(context) != null) return page;
      return Scaffold(
        backgroundColor: Star.bg,
        body: SafeArea(child: page),
      );
    },
  );

  Future<void> _add(
    BuildContext context,
    String focus,
    List<PlanItem> items,
  ) async {
    iosTapBuzz();
    final picked = await showSvSheet<List<PlanItem>>(
      context,
      (_) => _LibrarySheet(
        used: {for (final e in items) e.move},
        group: choiceFocusOf(focus).group,
      ),
    );
    if (picked != null && picked.isNotEmpty) {
      AppState.I.setChoiceMinutes(0);
      _set(focus, [...items, ...picked]);
    }
  }

  Future<void> _edit(
    BuildContext context,
    String focus,
    List<PlanItem> items,
    int i,
  ) async {
    iosTapBuzz();
    final res = await showSvSheet<Object>(
      context,
      (_) => _EditSheet(item: items[i]),
    );
    if (res == null) return;
    AppState.I.setChoiceMinutes(0);
    if (res is PlanItem) {
      _set(focus, List.of(items)..[i] = res);
    } else if (context.mounted) {
      removeAt(context, focus, items, i);
    }
  }

  static void removeAt(
    BuildContext context,
    String focus,
    List<PlanItem> items,
    int i,
  ) {
    final st = AppState.I;
    st.setChoicePlan(focus, List.of(items)..removeAt(i));
    svToast(
      context,
      '${items[i].name} dihapus dari rencana',
      action: SnackBarAction(
        label: 'Urungkan',
        onPressed: () => st.setChoicePlan(focus, items),
      ),
    );
  }
}

class _FocusPicker extends StatelessWidget {
  final String value;
  const _FocusPicker({required this.value});

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 92 + (MediaQuery.textScalerOf(context).scale(1) - 1) * 26,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      physics: const BouncingScrollPhysics(),
      itemCount: kChoiceFocus.length,
      separatorBuilder: (_, _) => const SizedBox(width: 8),
      itemBuilder: (_, i) {
        final f = kChoiceFocus[i];
        final on = f.id == value;
        return SizedBox(
          width: 98,
          child: Semantics(
            selected: on,
            button: true,
            child: Panel(
              key: Key('choice-fokus-${f.id}'),
              radius: 18,
              color: on ? Star.ink : Star.surface,
              border: !on,
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
              onTap: () => AppState.I
                ..setChoiceMinutes(0)
                ..setChoiceFocus(f.id),
              child: Column(
                children: [
                  Expanded(
                    child: f.moves.isEmpty
                        ? Icon(
                            Icons.edit_rounded,
                            size: 26,
                            color: on ? Colors.white : Star.ink,
                          )
                        : on
                        ? MoveFigure.onDark(f.art, at: .5)
                        : MoveFigure(f.art, at: .5),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    f.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: sv(
                      13,
                      w: FontWeight.w800,
                      c: on ? Colors.white : Star.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

class _MoveList extends StatelessWidget {
  final String focus;
  final List<PlanItem> items;
  final ValueChanged<int> onEdit;
  final ValueChanged<List<PlanItem>> onChange;
  const _MoveList({
    required this.focus,
    required this.items,
    required this.onEdit,
    required this.onChange,
  });

  @override
  Widget build(BuildContext context) => Panel(
    padding: EdgeInsets.zero,
    child: ReorderableListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      buildDefaultDragHandles: false,
      itemCount: items.length,
      onReorderItem: (from, to) {
        iosTapBuzz();
        final v = List.of(items);
        v.insert(to, v.removeAt(from));
        onChange(v);
      },
      proxyDecorator: (child, _, _) => Material(
        elevation: 6,
        shadowColor: const Color(0x33143E48),
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        color: Star.surface,
        child: child,
      ),
      itemBuilder: (context, i) {
        final e = items[i];
        return ReorderableDelayedDragStartListener(
          key: ObjectKey(e),
          index: i,
          child: Dismissible(
            key: ValueKey('hapus-${identityHashCode(e)}'),
            direction: DismissDirection.endToStart,
            background: Container(
              color: Star.error,
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: 20),
              child: const Icon(
                Icons.delete_outline_rounded,
                color: Colors.white,
              ),
            ),
            onDismissed: (_) =>
                ChoicePlanPage.removeAt(context, focus, items, i),
            child: MoveRow(
              e,
              last: i == items.length - 1,
              onTap: () => onEdit(i),
              trailing: ReorderableDragStartListener(
                index: i,
                child: const Tooltip(
                  message: 'Geser untuk mengurutkan',
                  child: SizedBox(
                    width: 44,
                    height: 48,
                    child: Icon(
                      Icons.drag_handle_rounded,
                      size: 22,
                      color: Star.faint,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

class _Empty extends StatelessWidget {
  final VoidCallback onAdd;
  const _Empty({required this.onAdd});

  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
    child: Column(
      children: [
        const SizedBox(
          width: 130,
          child: MoveFigure('armcircle', animate: true),
        ),
        const SizedBox(height: 12),
        Text('Rencana masih kosong', style: sv(16, w: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(
          'Pilih gerakan dari pustaka, atau tulis gerakanmu sendiri.',
          textAlign: TextAlign.center,
          style: sv(13.5, c: Star.mut, h: 1.45),
        ),
        const SizedBox(height: 14),
        FilledButton(
          key: const Key('choice-tambah'),
          onPressed: onAdd,
          child: const Text('Pilih gerakan'),
        ),
      ],
    ),
  );
}

class _StartBar extends StatelessWidget {
  final List<PlanItem> items;
  final int minutes;
  final VoidCallback onStart;
  const _StartBar({
    required this.items,
    required this.minutes,
    required this.onStart,
  });

  @override
  Widget build(BuildContext context) {
    final sets = items.fold<int>(0, (a, e) => a + e.sets);
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 12, 16, 12),
      decoration: const BoxDecoration(
        color: Star.surface,
        border: Border(top: BorderSide(color: Star.lineSoft)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '$minutes menit',
                    style: sv(
                      20,
                      w: FontWeight.w800,
                      ls: -.6,
                      h: 1.2,
                      tab: true,
                    ),
                  ),
                ),
                Text(
                  '$sets set, ±${kcalFor(AppState.I.weightKg, minutes)} kkal',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: sv(12.5, c: Star.mut, tab: true),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          FilledButton.icon(
            key: const Key('choice-mulai'),
            onPressed: items.isEmpty ? null : onStart,
            style: FilledButton.styleFrom(
              backgroundColor: Star.workoutBright,
              foregroundColor: Star.ink,
              disabledBackgroundColor: Star.fillStrong,
              minimumSize: const Size(120, 52),
              padding: const EdgeInsets.symmetric(horizontal: 18),
            ),
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('Mulai'),
          ),
        ],
      ),
    );
  }
}

/// Ubah satu gerakan. Mengembalikan [PlanItem] baru, atau 'hapus'.
class _EditSheet extends StatefulWidget {
  final PlanItem item;
  const _EditSheet({required this.item});

  @override
  State<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends State<_EditSheet> {
  late PlanItem e = widget.item;

  @override
  Widget build(BuildContext context) {
    final one = planMinutes([e]);
    return SheetFrame(
      title: e.name,
      subtitle: e.muscle,
      action: IconButton(
        tooltip: 'Hapus gerakan',
        onPressed: () => Navigator.pop(context, 'hapus'),
        icon: const Icon(
          Icons.delete_outline_rounded,
          size: 22,
          color: Star.error,
        ),
      ),
      footer: FilledButton(
        onPressed: () => Navigator.pop(context, e),
        child: const Text('Simpan'),
      ),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 132, child: MoveFigure(e.art, animate: true)),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                e.cue.isEmpty ? 'Gerakan buatanmu.' : e.cue,
                style: sv(13, c: Star.mut, h: 1.5),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Segments<bool>(
          value: e.timed,
          items: const [(false, 'Hitung repetisi'), (true, 'Hitung waktu')],
          onPick: (t) => setState(
            () => e = t
                ? e.copyWith(reps: 0, secs: 30)
                : e.copyWith(secs: 0, reps: 10),
          ),
        ),
        const SizedBox(height: 8),
        Stepper2(
          label: 'Set',
          value: '${e.sets}',
          onMinus: e.sets > 1
              ? () => setState(() => e = e.copyWith(sets: e.sets - 1))
              : null,
          onPlus: e.sets < kMaxChoiceSets
              ? () => setState(() => e = e.copyWith(sets: e.sets + 1))
              : null,
        ),
        if (e.timed)
          Stepper2(
            label: 'Waktu per set',
            value: '${e.secs} dtk',
            onMinus: e.secs > 10
                ? () => setState(() => e = e.copyWith(secs: e.secs - 5))
                : null,
            onPlus: e.secs < 180
                ? () => setState(() => e = e.copyWith(secs: e.secs + 5))
                : null,
          )
        else
          Stepper2(
            label: e.perSide ? 'Repetisi per sisi' : 'Repetisi',
            value: '${e.reps}',
            onMinus: e.reps > 1
                ? () => setState(() => e = e.copyWith(reps: e.reps - 1))
                : null,
            onPlus: e.reps < 60
                ? () => setState(() => e = e.copyWith(reps: e.reps + 1))
                : null,
          ),
        Stepper2(
          label: 'Jeda antar set',
          value: e.rest == 0 ? 'Tanpa' : '${e.rest} dtk',
          onMinus: e.rest > 0
              ? () => setState(() => e = e.copyWith(rest: e.rest - 15))
              : null,
          onPlus: e.rest < 180
              ? () => setState(() => e = e.copyWith(rest: e.rest + 15))
              : null,
        ),
        const SizedBox(height: 8),
        Text(
          e.sets == kMaxChoiceSets
              ? 'Sekitar $one menit. Batasnya 3 set; tambah repetisi kalau masih kuat.'
              : 'Sekitar $one menit untuk gerakan ini.',
          style: sv(12.5, c: Star.mut, h: 1.4),
        ),
      ],
    );
  }
}

/// Pustaka gerakan: pilih satu atau beberapa sekaligus.
class _LibrarySheet extends StatefulWidget {
  final Set<String> used;
  final MoveGroup? group;
  const _LibrarySheet({required this.used, this.group});

  @override
  State<_LibrarySheet> createState() => _LibrarySheetState();
}

class _LibrarySheetState extends State<_LibrarySheet> {
  late MoveGroup? _group = widget.group;
  final List<String> _picked = [];
  bool _custom = false;
  final _name = TextEditingController();
  final _cue = TextEditingController();
  String? _err;

  @override
  void dispose() {
    _name.dispose();
    _cue.dispose();
    super.dispose();
  }

  void _saveCustom() {
    final n = _name.text.trim();
    if (n.isEmpty) {
      setState(() => _err = 'Beri nama gerakannya dulu.');
      return;
    }
    Navigator.pop(context, [
      PlanItem(customName: n, customCue: _cue.text.trim(), sets: 3, reps: 10),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    if (_custom) {
      return SheetFrame(
        title: 'Gerakan sendiri',
        footer: FilledButton(
          onPressed: _saveCustom,
          child: const Text('Tambahkan'),
        ),
        children: [
          TextField(
            key: const Key('choice-nama'),
            controller: _name,
            autofocus: true,
            maxLength: 40,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              hintText: 'Nama, mis. Archer push up',
              counterText: '',
              errorText: _err,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _cue,
            maxLength: 160,
            maxLines: 3,
            minLines: 2,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: 'Catatan cara gerak (boleh kosong)',
              counterText: '',
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Dimulai dari 3 set, 10 kali. Bisa kamu ubah setelah ditambahkan.',
            style: sv(12.5, c: Star.mut, h: 1.4),
          ),
        ],
      );
    }
    final list = [
      for (final m in kMoves)
        if (_group == null || m.group == _group) m,
    ];
    return SheetFrame(
      title: 'Tambah gerakan',
      footer: FilledButton(
        key: const Key('choice-tambahkan'),
        onPressed: _picked.isEmpty
            ? null
            : () => Navigator.pop(context, [
                for (final id in _picked) PlanItem.of(id),
              ]),
        child: Text(
          _picked.isEmpty
              ? 'Pilih gerakan'
              : 'Tambahkan ${_picked.length} gerakan',
        ),
      ),
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: Row(
            children: [
              for (final g in [null, ...MoveGroup.values])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(g?.label ?? 'Semua'),
                    selected: _group == g,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _group = g),
                    selectedColor: Star.ink,
                    backgroundColor: Star.surface,
                    side: BorderSide(color: _group == g ? Star.ink : Star.line),
                    shape: const StadiumBorder(),
                    labelStyle: sv(
                      13,
                      w: FontWeight.w700,
                      c: _group == g ? Colors.white : Star.ink,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        for (final m in list)
          MoveRow(
            PlanItem.of(m.id),
            key: Key('pustaka-${m.id}'),
            onTap: () {
              iosTapBuzz();
              setState(
                () => _picked.contains(m.id)
                    ? _picked.remove(m.id)
                    : _picked.add(m.id),
              );
            },
            trailing: Padding(
              padding: const EdgeInsets.only(right: 4),
              child: _picked.contains(m.id)
                  ? const Icon(
                      Icons.check_circle_rounded,
                      size: 26,
                      color: Star.star,
                    )
                  : widget.used.contains(m.id)
                  ? Text('Sudah ada', style: sv(12, c: Star.faint))
                  : const Icon(
                      Icons.add_circle_outline_rounded,
                      size: 26,
                      color: Star.faint,
                    ),
            ),
          ),
        TextButton.icon(
          onPressed: () => setState(() => _custom = true),
          icon: const Icon(Icons.edit_rounded, size: 18),
          label: const Text('Tulis gerakan sendiri'),
        ),
      ],
    );
  }
}
