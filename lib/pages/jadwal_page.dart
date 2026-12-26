// JADWAL HARIAN — satu-satunya halaman tugas (dulu terpisah: To-Do & Jadwal).
//
// Satu hari dibaca dari atas ke bawah menurut jam. Garis waktu memperlihatkan
// posisi "sekarang" dan waktu luang di antara tugas, tugas tanpa jam ada di
// bagian sendiri, yang selesai dilipat. Ketuk = ubah, lingkaran = selesai,
// geser kiri = hapus (bisa diurungkan).

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../tour/tour.dart';
import '../store.dart';
import '../theme.dart';
import '../ui_kit.dart';
import '../widgets.dart';
import 'notif_settings_sheet.dart';
import 'task_editor.dart';

class JadwalPage extends StatefulWidget {
  final ValueChanged<String> onNavigate;
  const JadwalPage({super.key, required this.onNavigate});

  @override
  State<JadwalPage> createState() => _JadwalPageState();
}

class _JadwalPageState extends State<JadwalPage> {
  String _day = todoTodayKey();
  String _cat = '';
  bool _showDone = false;
  DateTime _now = DateTime.now();
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    // Penanda "sekarang" ikut bergerak; pindah hari ikut terdeteksi.
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      final before = dKey(_now);
      setState(() {
        _now = DateTime.now();
        if (_day == before) _day = dKey(_now);
      });
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  DateTime get _date => DateTime.tryParse(_day) ?? _now;
  bool get _isToday => _day == dKey(_now);

  void _go(DateTime d) {
    iosTapBuzz();
    setState(() {
      _day = dKey(d);
      _cat = '';
      _showDone = false;
    });
  }

  Future<void> _pickDate() async {
    iosTapBuzz();
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(_now.year - 2),
      lastDate: DateTime(_now.year + 2),
    );
    if (d != null && mounted) _go(d);
  }

  void _edit([SvTask? t]) {
    iosTapBuzz();
    showTodoEditor(context, existing: t, dateKey: _day);
  }

  void _toggle(SvTask t) {
    AppState.I.toggleTodo(t.id);
    if (t.done) {
      iosTapBuzz();
      return;
    }
    triumphBuzz();
    svToast(
      context,
      t.xp > 0 ? '${t.title} selesai, +${t.xp} XP' : '${t.title} selesai',
      action: SnackBarAction(
        label: 'Urungkan',
        onPressed: () => AppState.I.toggleTodo(t.id),
      ),
    );
  }

  Future<void> _delete(SvTask t) async {
    final st = AppState.I;
    final i = st.todos.indexWhere((x) => x.id == t.id);
    var next = 0;
    if (t.repeat.isNotEmpty && !t.done) {
      final pick = await askRepeatScope(context, t.title, delete: true);
      if (pick == null) return;
      if (pick == 'ini') {
        next = await st.skipTodo(t.id);
      } else {
        unawaited(st.deleteTodo(t.id));
      }
    } else {
      unawaited(st.deleteTodo(t.id));
    }
    if (!mounted) return;
    svToast(
      context,
      '${t.title} dihapus',
      action: SnackBarAction(
        label: 'Urungkan',
        onPressed: () {
          if (next != 0) unawaited(st.deleteTodo(next));
          st.restoreTodo(math.max(0, i), t);
        },
      ),
    );
  }

  Future<void> _pullToToday(List<SvTask> list) async {
    iosTapBuzz();
    final st = AppState.I;
    for (final t in list) {
      await st.updateTodo(t.copyWith(date: dKey(_now)));
    }
    if (mounted) {
      svToast(context, '${list.length} tugas dipindah ke hari ini');
    }
  }

  static int _cmp(SvTask a, SvTask b) {
    if ((a.timeMin < 0) != (b.timeMin < 0)) return a.timeMin < 0 ? 1 : -1;
    if (a.timeMin != b.timeMin) return a.timeMin.compareTo(b.timeMin);
    if (a.pri != b.pri) return b.pri.compareTo(a.pri);
    return a.id.compareTo(b.id);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AppState.I,
    builder: (context, _) {
      final st = AppState.I;
      final all = st.todos.where((t) => st.dateOf(t) == _day).toList()
        ..sort(_cmp);
      final cats = {for (final t in all) t.cat}.toList()..sort();
      final cat = cats.contains(_cat) ? _cat : '';
      final view = cat.isEmpty ? all : all.where((t) => t.cat == cat).toList();
      final open = view.where((t) => !t.done).toList();
      final done = view.where((t) => t.done).toList();
      final timed = open.where((t) => t.timeMin >= 0).toList();
      final untimed = open.where((t) => t.timeMin < 0).toList();
      final doneAll = all.where((t) => t.done).length;
      final left = _isToday ? st.leftovers : const <SvTask>[];

      return Stack(
        children: [
          ListView(
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 104),
            children: [
              PageHead(
                'Jadwal Harian',
                subtitle:
                    '${kTodoHari[_date.weekday]}, ${_date.day} ${kTodoBulan[_date.month]} ${_date.year}',
                actions: [
                  RoundIcon(
                    key: const Key('jadwal-notif'),
                    icon: Icons.notifications_none_rounded,
                    tooltip: 'Nada dan pengingat tugas',
                    onTap: () => showNotifSettingsSheet(context),
                  ),
                  RoundIcon(
                    key: const Key('jadwal-calendar'),
                    icon: Icons.calendar_month_rounded,
                    tooltip: 'Pilih tanggal',
                    onTap: _pickDate,
                  ),
                ],
              ),
              TourSpot(
                'tur-minggu',
                child: _WeekStrip(date: _date, today: _now, onPick: _go),
              ),
              const SizedBox(height: 14),
              if (all.isNotEmpty) ...[
                _Progress(
                  done: doneAll,
                  total: all.length,
                  onToday: _isToday ? null : () => _go(_now),
                ),
                if (cats.length > 1) ...[
                  const SizedBox(height: 12),
                  _CatChips(
                    cats: cats,
                    value: cat,
                    onPick: (c) => setState(() => _cat = c),
                  ),
                ],
              ],
              if (left.isNotEmpty) ...[
                const SizedBox(height: 12),
                _Leftovers(list: left, onMove: () => _pullToToday(left)),
              ],
              if (all.isEmpty)
                _Empty(
                  isToday: _isToday,
                  past: _day.compareTo(dKey(_now)) < 0,
                  onAdd: _edit,
                  onToday: _isToday ? null : () => _go(_now),
                ),
              if (timed.isNotEmpty || (_isToday && view.isNotEmpty)) ...[
                const SizedBox(height: 14),
                TourSpot(
                  'tur-garis-waktu',
                  child: _Timeline(
                    tasks: timed,
                    nowMin: _isToday ? _now.hour * 60 + _now.minute : null,
                    row: _row,
                  ),
                ),
              ],
              if (untimed.isNotEmpty) ...[
                const SizedBox(height: 10),
                const SectionTitle('Kapan saja'),
                Panel(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (var i = 0; i < untimed.length; i++)
                        _row(
                          untimed[i],
                          last: i == untimed.length - 1,
                          inset: 16,
                        ),
                    ],
                  ),
                ),
              ],
              if (done.isNotEmpty) ...[
                const SizedBox(height: 8),
                InkWell(
                  key: const Key('jadwal-selesai'),
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    iosTapBuzz();
                    setState(() => _showDone = !_showDone);
                  },
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(2, 12, 6, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${done.length} selesai',
                            style: sv(15, w: FontWeight.w700, c: Star.mut),
                          ),
                        ),
                        Icon(
                          _showDone
                              ? Icons.keyboard_arrow_up_rounded
                              : Icons.keyboard_arrow_down_rounded,
                          color: Star.mut,
                        ),
                      ],
                    ),
                  ),
                ),
                if (_showDone)
                  Panel(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        for (var i = 0; i < done.length; i++)
                          _row(done[i], last: i == done.length - 1, inset: 16),
                      ],
                    ),
                  ),
              ],
            ],
          ),
          Positioned(
            right: 16,
            bottom: 18,
            child: FloatingActionButton(
              key: const Key('jadwal-add'),
              tooltip: 'Tambah tugas',
              onPressed: _edit,
              backgroundColor: Star.ink,
              foregroundColor: Star.onAccent,
              elevation: 3,
              highlightElevation: 1,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(Icons.add_rounded, size: 28),
            ),
          ),
        ],
      );
    },
  );

  Widget _row(
    SvTask t, {
    bool last = false,
    double inset = 0,
    bool lead = false,
  }) => _TaskRow(
    task: t,
    last: last,
    inset: inset,
    lead: lead,
    onOpen: () => _edit(t),
    onToggle: () => _toggle(t),
    onDelete: () => _delete(t),
  );
}

/// Minggu berisi tanggal terpilih. Cincin tiap hari = bagian yang selesai.
class _WeekStrip extends StatelessWidget {
  final DateTime date;
  final DateTime today;
  final ValueChanged<DateTime> onPick;
  const _WeekStrip({
    required this.date,
    required this.today,
    required this.onPick,
  });

  DateTime _shift(int days) => DateTime(date.year, date.month, date.day + days);

  @override
  Widget build(BuildContext context) {
    final st = AppState.I;
    final monday = _shift(1 - date.weekday);
    return GestureDetector(
      onHorizontalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        if (v.abs() > 200) onPick(_shift(v < 0 ? 7 : -7));
      },
      child: Row(
        children: [
          for (var i = 0; i < 7; i++)
            Expanded(
              child: Builder(
                builder: (_) {
                  final d = DateTime(monday.year, monday.month, monday.day + i);
                  final k = dKey(d);
                  final list = st.todos.where((t) => st.dateOf(t) == k);
                  final total = list.length;
                  final done = list.where((t) => t.done).length;
                  final sel = k == dKey(date);
                  final isToday = k == dKey(today);
                  return Semantics(
                    button: true,
                    selected: sel,
                    label:
                        '${kTodoHari[d.weekday]} ${d.day}, $done dari $total tugas selesai',
                    child: ExcludeSemantics(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => onPick(d),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Column(
                            children: [
                              FittedBox(
                                child: Text(
                                  kTodoHariPendek[d.weekday],
                                  style: sv(
                                    12,
                                    w: isToday
                                        ? FontWeight.w800
                                        : FontWeight.w500,
                                    c: isToday ? Star.star : Star.mut,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              SizedBox(
                                width: 40,
                                height: 40,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    if (total > 0)
                                      SizedBox.expand(
                                        child: CircularProgressIndicator(
                                          value: done / total,
                                          strokeWidth: 3,
                                          strokeCap: StrokeCap.round,
                                          backgroundColor: Star.surface2,
                                          valueColor:
                                              const AlwaysStoppedAnimation(
                                                Star.star,
                                              ),
                                        ),
                                      ),
                                    Container(
                                      width: 32,
                                      height: 32,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: sel
                                            ? Star.ink
                                            : Colors.transparent,
                                      ),
                                      child: FittedBox(
                                        child: Text(
                                          '${d.day}',
                                          style: sv(
                                            15,
                                            w: FontWeight.w700,
                                            c: sel
                                                ? Colors.white
                                                : isToday
                                                ? Star.star
                                                : Star.ink,
                                            tab: true,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  final int done, total;
  final VoidCallback? onToday;
  const _Progress({required this.done, required this.total, this.onToday});

  @override
  Widget build(BuildContext context) {
    final left = total - done;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                left == 0 ? 'Semua $total tugas selesai' : '$left tugas lagi',
                style: sv(17, w: FontWeight.w800, ls: -.4),
              ),
            ),
            if (onToday != null)
              TextButton(
                key: const Key('jadwal-today'),
                onPressed: onToday,
                child: Text(
                  'Ke hari ini',
                  style: sv(13.5, w: FontWeight.w700, c: Star.star),
                ),
              )
            else
              Text(
                '$done dari $total',
                style: sv(13.5, w: FontWeight.w600, c: Star.mut, tab: true),
              ),
          ],
        ),
        const SizedBox(height: 8),
        ProgressLine(total == 0 ? 0 : done / total, height: 6),
      ],
    );
  }
}

class _CatChips extends StatelessWidget {
  final List<String> cats;
  final String value;
  final ValueChanged<String> onPick;
  const _CatChips({
    required this.cats,
    required this.value,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    clipBehavior: Clip.none,
    child: Row(
      children: [
        for (final c in ['', ...cats])
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(c.isEmpty ? 'Semua' : c),
              selected: c == value,
              showCheckmark: false,
              onSelected: (_) {
                iosTapBuzz();
                onPick(c);
              },
              selectedColor: Star.ink,
              backgroundColor: Star.surface,
              side: BorderSide(color: c == value ? Star.ink : Star.lineSoft),
              shape: const StadiumBorder(),
              labelStyle: sv(
                13,
                w: FontWeight.w700,
                c: c == value ? Colors.white : Star.ink,
              ),
            ),
          ),
      ],
    ),
  );
}

class _Leftovers extends StatelessWidget {
  final List<SvTask> list;
  final VoidCallback onMove;
  const _Leftovers({required this.list, required this.onMove});

  @override
  Widget build(BuildContext context) => Panel(
    key: const Key('jadwal-sisa'),
    color: Star.workoutSoft,
    border: false,
    radius: 16,
    padding: const EdgeInsets.fromLTRB(16, 10, 6, 10),
    child: Row(
      children: [
        Expanded(
          child: Text(
            list.length == 1
                ? '"${list.first.title}" belum selesai dari ${dateLabelShort(AppState.I.dateOf(list.first)).toLowerCase()}.'
                : '${list.length} tugas belum selesai dari hari sebelumnya.',
            style: sv(
              13.5,
              w: FontWeight.w600,
              c: const Color(0xFF7A3A06),
              h: 1.4,
            ),
          ),
        ),
        TextButton(
          onPressed: onMove,
          child: Text(
            'Pindahkan ke hari ini',
            style: sv(13, w: FontWeight.w800, c: const Color(0xFF7A3A06)),
          ),
        ),
      ],
    ),
  );
}

/// Garis waktu: jam di kiri, tugas di kanan, penanda sekarang, waktu luang.
class _Timeline extends StatelessWidget {
  final List<SvTask> tasks;

  /// Menit sekarang; null bila bukan hari ini.
  final int? nowMin;
  final Widget Function(SvTask t, {bool last, double inset, bool lead}) row;
  const _Timeline({
    required this.tasks,
    required this.nowMin,
    required this.row,
  });

  static String _gap(int min) {
    final h = min ~/ 60, m = min % 60;
    if (m == 0) return 'Luang $h jam';
    return 'Luang $h jam $m menit';
  }

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6);
    final gutter = 50.0 * scale;
    final now = nowMin;
    final nextIdx = now == null
        ? -1
        : tasks.indexWhere((t) => t.timeMin >= now);
    final rows = <Widget>[];
    void nowLine() => rows.add(
      Padding(
        key: const Key('jadwal-now'),
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            SizedBox(
              width: gutter,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  timeLabel(now!),
                  style: sv(
                    13.5,
                    w: FontWeight.w800,
                    c: Paper.amberInk,
                    tab: true,
                  ),
                ),
              ),
            ),
            Container(
              width: 9,
              height: 9,
              decoration: const BoxDecoration(
                color: Star.workout,
                shape: BoxShape.circle,
              ),
            ),
            Expanded(child: Container(height: 2, color: Star.workout)),
          ],
        ),
      ),
    );

    for (var i = 0; i < tasks.length; i++) {
      final t = tasks[i];
      final prev = i == 0 ? null : tasks[i - 1].timeMin;
      if (i == nextIdx) nowLine();
      // Waktu luang dihitung dari yang lebih akhir: tugas sebelumnya/sekarang.
      final from = i == nextIdx ? now! : prev;
      if (from != null && t.timeMin - from >= 90) {
        rows.add(
          Padding(
            padding: EdgeInsets.fromLTRB(gutter + 20, 3, 0, 5),
            child: Text(_gap(t.timeMin - from), style: sv(12.5, c: Star.faint)),
          ),
        );
      }
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: gutter,
                child: Padding(
                  padding: const EdgeInsets.only(top: 15),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.topLeft,
                    child: Text(
                      timeLabel(t.timeMin),
                      style: sv(
                        13.5,
                        w: FontWeight.w700,
                        c: now != null && t.timeMin < now
                            ? Paper.amberInk
                            : Star.mut,
                        tab: true,
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: 9,
                child: Column(
                  children: [
                    Container(width: 2, height: 20, color: Star.line),
                    Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: i == nextIdx ? Star.star : Star.bg,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: i == nextIdx ? Star.star : Star.faint,
                          width: 2,
                        ),
                      ),
                    ),
                    Expanded(child: Container(width: 2, color: Star.line)),
                  ],
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: row(t, last: true, inset: 14, lead: i == nextIdx),
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (now != null && nextIdx < 0) nowLine();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    );
  }
}

class _TaskRow extends StatelessWidget {
  final SvTask task;
  final bool last, lead;
  final double inset;
  final VoidCallback onOpen, onToggle;
  final Future<void> Function() onDelete;
  const _TaskRow({
    required this.task,
    required this.last,
    required this.inset,
    required this.lead,
    required this.onOpen,
    required this.onToggle,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final t = task;
    final note = t.note
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .join('\n');
    final marks = <(IconData, String)>[
      if (t.alarm && !t.done) (Icons.alarm_rounded, 'Alarm'),
      if (t.repeat.isNotEmpty) (Icons.repeat_rounded, _repeat(t.repeat)),
      if (t.pri >= 2 && !t.done) (Icons.flag_rounded, 'Penting'),
    ];
    final content = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t.title,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style:
                      sv(
                        lead ? 17 : 15,
                        w: FontWeight.w700,
                        c: t.done ? Star.faint : Star.ink,
                        h: 1.3,
                        ls: -.2,
                      ).copyWith(
                        decoration: t.done ? TextDecoration.lineThrough : null,
                        decorationColor: Star.faint,
                      ),
                ),
                if (note.isNotEmpty && !t.done)
                  Text(
                    note,
                    maxLines: lead ? 4 : 2,
                    overflow: TextOverflow.ellipsis,
                    style: sv(13, c: Star.mut, h: 1.4),
                  ),
                if (marks.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 3,
                      children: [
                        for (final (icon, label) in marks)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                icon,
                                size: 14,
                                color: label == 'Penting'
                                    ? Star.error
                                    : Star.mut,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                label,
                                style: sv(
                                  12,
                                  w: FontWeight.w600,
                                  c: label == 'Penting'
                                      ? Paper.coralInk
                                      : Star.mut,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        IconButton(
          key: Key('jadwal-check-${t.id}'),
          tooltip: t.done ? 'Batalkan selesai' : 'Tandai selesai',
          onPressed: onToggle,
          icon: Icon(
            t.done ? Icons.check_circle_rounded : Icons.circle_outlined,
            size: 26,
            color: t.done
                ? Star.star
                : lead
                ? Star.star
                : Star.overlay,
          ),
        ),
      ],
    );
    return Dismissible(
      key: ValueKey('hapus-${t.id}-${t.done}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 18),
        decoration: BoxDecoration(
          color: Star.error,
          borderRadius: BorderRadius.circular(inset == 16 ? 0 : 16),
        ),
        child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
      ),
      // Baris kembali ke tempatnya bila pilihan dibatalkan; bila jadi
      // dihapus, daftar yang membuangnya.
      confirmDismiss: (_) async {
        await onDelete();
        return false;
      },
      child: Material(
        key: Key('jadwal-task-${t.id}'),
        color: inset == 16 ? Colors.transparent : Star.surface,
        borderRadius: BorderRadius.circular(inset == 16 ? 0 : 16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          child: Container(
            margin: EdgeInsets.only(left: inset),
            decoration: BoxDecoration(
              border: last
                  ? null
                  : const Border(bottom: BorderSide(color: Star.lineSoft)),
            ),
            child: content,
          ),
        ),
      ),
    );
  }

  static String _repeat(String r) => switch (r) {
    'harian' => 'Tiap hari',
    'mingguan' => 'Tiap minggu',
    'bulanan' => 'Tiap bulan',
    _ => 'Berulang',
  };
}

class _Empty extends StatelessWidget {
  final bool isToday, past;
  final VoidCallback onAdd;
  final VoidCallback? onToday;
  const _Empty({
    required this.isToday,
    required this.past,
    required this.onAdd,
    this.onToday,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 36, 12, 12),
    child: Column(
      children: [
        Icon(
          past ? Icons.history_rounded : Icons.event_available_rounded,
          size: 40,
          color: Star.faint,
        ),
        const SizedBox(height: 14),
        Text(
          past ? 'Tidak ada catatan' : 'Belum ada jadwal',
          style: sv(18, w: FontWeight.w800, ls: -.4),
        ),
        const SizedBox(height: 4),
        Text(
          past
              ? 'Tidak ada tugas di tanggal ini.'
              : 'Tulis satu hal yang ingin kamu bereskan${isToday ? ' hari ini' : ''}.',
          textAlign: TextAlign.center,
          style: sv(14, c: Star.mut, h: 1.45),
        ),
        const SizedBox(height: 18),
        if (!past)
          FilledButton(
            key: const Key('jadwal-empty-add'),
            onPressed: onAdd,
            child: const Text('Tambah tugas'),
          ),
        if (onToday != null)
          TextButton(
            key: const Key('jadwal-today'),
            onPressed: onToday,
            child: const Text('Kembali ke hari ini'),
          ),
      ],
    ),
  );
}
