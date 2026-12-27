// Editor tugas (buat/ubah) beserta util tanggal & jam yang dipakai
// Jadwal Harian, Beranda, dan Fokus belajar.

import 'package:flutter/material.dart';

import '../services/alarm_audio.dart';
import '../services/todo_notifications.dart';
import '../store.dart';
import '../widgets.dart';
import '../widgets/custom_alarm_card.dart';
import '../widgets/permission_onboarding_sheet.dart';
import '../widgets/sv_time_picker.dart';
import '../theme.dart';
import '../ui_kit.dart';

// ---------------------------------------------------------------------------
// Token palet "Hari" (krem + mint, independen dari Star/*Themes).
// ---------------------------------------------------------------------------
class TodoPal {
  static const canvas = Paper.canvas;
  static const card = Paper.card;
  static const mint = Paper.mint;
  static const mintDeep = Paper.mintDeep;
  static const header = Paper.header;
  static const mintSoft = Paper.mintSoft;
  static const mintBorder = Color(0xff4A6B5A);
  static const ink = Paper.ink;
  static const sec = Paper.sec;
  static const ter = Paper.ter;
  static const coral = Paper.coral;
  static const coralSoft = Paper.coralSoft;
  static const amber = Paper.amber;
  static const amberSoft = Paper.amberSoft;
  static const overlay = Color(0xff454B54);
  static const hair = Paper.hair;
  static const field = Star.fill;
}

// ---------------------------------------------------------------------------
// Util tanggal & jam (top-level: dipakai halaman, editor, dan halaman Study).
// ---------------------------------------------------------------------------
String dKey(DateTime n) =>
    '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';

String todoTodayKey() => dKey(DateTime.now());

const kTodoBulan = [
  '',
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];
const kTodoHari = [
  '',
  'Senin',
  'Selasa',
  'Rabu',
  'Kamis',
  'Jumat',
  'Sabtu',
  'Minggu',
];
const kTodoHariPendek = ['', 'Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];

/// "Hari ini", "Besok", "Kamis, 24 Okt".
String dateLabel(String key) {
  final t = todoTodayKey();
  final tomorrow = dKey(DateTime.now().add(const Duration(days: 1)));
  if (key.isEmpty || key == t) return 'Hari ini';
  if (key == tomorrow) return 'Besok';
  try {
    final n = DateTime(
      int.parse(key.substring(0, 4)),
      int.parse(key.substring(5, 7)),
      int.parse(key.substring(8, 10)),
    );
    return '${kTodoHari[n.weekday]}, ${n.day} ${kTodoBulan[n.month]}';
  } catch (_) {
    return key;
  }
}

/// "Hari ini", "Kemarin", atau "22 Okt".
String dateLabelShort(String key) {
  final t = todoTodayKey();
  final yest = dKey(DateTime.now().subtract(const Duration(days: 1)));
  if (key == t) return 'Hari ini';
  if (key == yest) return 'Kemarin';
  try {
    final n = DateTime(
      int.parse(key.substring(0, 4)),
      int.parse(key.substring(5, 7)),
      int.parse(key.substring(8, 10)),
    );
    return '${n.day} ${kTodoBulan[n.month]}';
  } catch (_) {
    return key;
  }
}

String timeLabel(int t) {
  if (t < 0) return '';
  return '${(t ~/ 60).toString().padLeft(2, '0')}.${(t % 60).toString().padLeft(2, '0')}';
}

String zoneOf(int t) {
  if (t < 0) return 'Tanpa jam';
  if (t < 12 * 60) return 'Pagi';
  if (t < 15 * 60) return 'Siang';
  if (t < 18 * 60) return 'Sore';
  return 'Malam';
}

// ---------------------------------------------------------------------------
// Aktivitas (kategori) — dipakai halaman & editor.
// ---------------------------------------------------------------------------
const kTodoCats = ['Pekerjaan', 'Pribadi', 'Belajar', 'Kesehatan'];

IconData todoCatIcon(String cat) => switch (cat) {
  'Pekerjaan' => Icons.work_rounded,
  'Belajar' => Icons.school_rounded,
  'Kesehatan' => Icons.favorite_rounded,
  _ => Icons.person_rounded,
};

// ============================================================================
// BOTTOM SHEET EDITOR (buat/ubah tugas)
// ============================================================================

Future<void> showTodoEditor(
  BuildContext context, {
  SvTask? existing,
  String? dateKey,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _TodoEditor(existing: existing, dateKey: dateKey),
  );
}

/// Tugas berulang: berlaku untuk tanggal ini saja atau seterusnya?
/// Mengembalikan 'ini', 'terus', atau null bila dibatalkan.
Future<String?> askRepeatScope(
  BuildContext context,
  String title, {
  bool delete = false,
}) => showSvSheet<String>(
  context,
  (ctx) => SheetFrame(
    title: delete ? 'Hapus yang mana?' : 'Simpan untuk yang mana?',
    subtitle: '$title adalah tugas berulang.',
    children: [
      FilledButton(
        key: const Key('ulang-ini'),
        onPressed: () => Navigator.pop(ctx, 'ini'),
        child: const Text('Tanggal ini saja'),
      ),
      const SizedBox(height: 8),
      OutlinedButton(
        key: const Key('ulang-terus'),
        onPressed: () => Navigator.pop(ctx, 'terus'),
        child: const Text('Mulai tanggal ini seterusnya'),
      ),
    ],
  ),
);

class _TodoEditor extends StatefulWidget {
  final SvTask? existing;
  final String? dateKey;
  const _TodoEditor({this.existing, this.dateKey});

  @override
  State<_TodoEditor> createState() => _TodoEditorState();
}

class _TodoEditorState extends State<_TodoEditor> {
  late final TextEditingController _title = TextEditingController(
    text: widget.existing?.title ?? '',
  );
  late final TextEditingController _note = TextEditingController(
    text: widget.existing?.note ?? '',
  );
  late final TextEditingController _xp = TextEditingController(
    text: '${widget.existing?.xp ?? 10}',
  );

  late String _cat = widget.existing?.cat ?? 'Pribadi';
  late int _pri = widget.existing?.pri ?? 0;
  late bool _reminder = widget.existing?.reminder ?? true;
  late String _sound = widget.existing?.sound ?? '';
  late String _repeat = widget.existing?.repeat ?? '';
  late bool _alarm = widget.existing?.alarm ?? false;
  late bool _routine = widget.existing?.routine ?? false;
  DateTime? _date;
  int? _timeMin;
  int? _endTimeMin;
  int _tab = 0; // 0 = Tugas, 1 = Alarm

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    _xp.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    final t = widget.existing;
    if (t != null && t.timeMin >= 0) _timeMin = t.timeMin;
    if (t != null && t.endTimeMin >= 0) _endTimeMin = t.endTimeMin;
    if (t != null && t.alarm) _tab = 1;
    final rawDate = t?.date ?? widget.dateKey;
    if (rawDate != null && rawDate.length >= 10) {
      try {
        final d = DateTime(
          int.parse(rawDate.substring(0, 4)),
          int.parse(rawDate.substring(5, 7)),
          int.parse(rawDate.substring(8, 10)),
        );
        if (dKey(d) != todoTodayKey()) _date = d;
      } catch (_) {}
    }
  }

  static const _pris = ['Santai', 'Sedang', 'Penting'];

  InputDecoration _field(String hint, {bool isMultiLine = false}) => InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(color: Star.mut),
    filled: true,
    fillColor: TodoPal.field,
    contentPadding: EdgeInsets.symmetric(
      horizontal: 14,
      vertical: isMultiLine ? 14 : 12,
    ),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: TodoPal.hair, width: 1.5),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: TodoPal.hair, width: 1.5),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: TodoPal.header, width: 1.5),
    ),
  );

  void _toast(String copy, {bool error = false}) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(copy),
          behavior: SnackBarBehavior.floating,
          backgroundColor: error ? Star.error : Star.star,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
  }

  static int _dateCmp(DateTime a, DateTime b) => DateTime(
    a.year,
    a.month,
    a.day,
  ).compareTo(DateTime(b.year, b.month, b.day));

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: Theme.of(ctx).colorScheme
              .copyWith(primary: TodoPal.header),
        ),
        child: child!,
      ),
    );
    if (picked != null) {
      setState(() {
        _date = dKey(picked) == todoTodayKey() ? null : picked;
        if (_dateCmp(picked, DateTime.now()) < 0) _reminder = false;
      });
    }
  }

  Future<void> _pickTime() async {
    final now = DateTime.now();
    final base = _timeMin ?? -1;
    final picked = await showSvTimePicker(
      context: context,
      title: 'Pilih jam tugas & pengingat',
      initialTime: base >= 0
          ? TimeOfDay(hour: base ~/ 60, minute: base % 60)
          : TimeOfDay.fromDateTime(now),
    );
    if (picked != null) {
      setState(() {
        _timeMin = picked.hour * 60 + picked.minute;
        // Pengingat otomatis aktif bila jam diisi di hari ini/mendatang.
        if (_date == null || _dateCmp(_date!, DateTime.now()) >= 0) {
          _reminder = true;
        }
      });
    }
  }

  Future<void> _askPermission() async {
    final ok = await TodoNotif.requestPermission();
    setState(() {});
    _toast(
      ok
          ? 'Izin notifikasi diberikan.'
          : 'Izin belum diberikan — pengingat muncul via banner dalam app.',
      error: !ok,
    );
  }

  Future<void> _save() async {
    final isAlarmTab = _tab == 1;
    final rawTitle = _title.text.trim();
    if (!isAlarmTab && rawTitle.isEmpty) {
      _toast('Judul tugas wajib diisi.', error: true);
      return;
    }
    if (isAlarmTab && _timeMin == null) {
      _toast('Pilih jam alarm terlebih dahulu.', error: true);
      return;
    }
    final title = rawTitle.isEmpty ? 'Alarm' : rawTitle;
    final xpVal = int.tryParse(_xp.text.trim()) ?? 0;
    final st = AppState.I;
    final old = widget.existing;
    final task = SvTask(
      id: old?.id ?? DateTime.now().millisecondsSinceEpoch,
      title: title,
      note: _note.text.trim(),
      cat: _cat,
      pri: _pri,
      date: _date == null ? '' : dKey(_date!),
      timeMin: _timeMin ?? -1,
      endTimeMin: (!isAlarmTab && _timeMin != null && _endTimeMin != null)
          ? _endTimeMin!
          : -1,
      reminder: isAlarmTab ? true : (_reminder && _timeMin != null),
      done: old?.done ?? false,
      sound: _sound,
      repeat: _repeat,
      alarm: isAlarmTab ? true : (_alarm && _timeMin != null),
      routine: isAlarmTab ? old?.routine ?? false : _routine,
      seriesId: old?.seriesId ?? 0,
      doneAt: old?.doneAt ?? '',
      xp: xpVal.clamp(0, 10000),
    );
    if (old == null) {
      await st.addTodo(task);
      if (!mounted) return;
      _toast(isAlarmTab ? 'Alarm dibuat.' : 'Tugas ditambahkan.');
    } else {
      var once = false;
      if (old.repeat.isNotEmpty && !old.done) {
        final pick = await askRepeatScope(context, old.title);
        if (pick == null || !mounted) return;
        once = pick == 'ini';
      }
      // Tanggal asli bulanan ikut berubah hanya bila tanggalnya diganti.
      final moved = st.dateOf(task) != st.dateOf(old);
      final next = task.copyWith(
        monthDay: moved || task.repeat != 'bulanan' ? 0 : old.monthDay,
      );
      if (once) {
        await st.updateTodoOnce(next);
      } else {
        await st.updateTodo(next);
      }
      if (!mounted) return;
      _toast(isAlarmTab ? 'Alarm diperbarui.' : 'Tugas diperbarui.');
    }
    if (Navigator.of(context).canPop()) {
      Navigator.pop(context);
    } else {
      Navigator.maybePop(context);
    }
  }

  Future<void> _delete() async {
    final old = widget.existing;
    if (old == null) return;
    var once = false;
    if (old.repeat.isNotEmpty && !old.done) {
      final pick = await askRepeatScope(context, old.title, delete: true);
      if (pick == null) return;
      once = pick == 'ini';
    }
    if (once) {
      await AppState.I.skipTodo(old.id);
    } else {
      await AppState.I.deleteTodo(old.id);
    }
    if (!mounted) return;
    if (Navigator.of(context).canPop()) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.existing != null;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        decoration: BoxDecoration(
          color: Star.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          boxShadow: [
            BoxShadow(
              color: TodoPal.ink.withValues(alpha: 0.10),
              blurRadius: 24,
              offset: const Offset(0, -6),
            ),
          ],
        ),
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.92,
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Paper.hair,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: TodoPal.field,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: TodoPal.hair, width: 1.2),
                        ),
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: AnimatedAlign(
                                alignment: Alignment(_tab == 0 ? -1.0 : 1.0, 0),
                                duration: const Duration(milliseconds: 240),
                                curve: Curves.easeOutCubic,
                                child: FractionallySizedBox(
                                  widthFactor: 0.5,
                                  heightFactor: 1,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: TodoPal.header,
                                      borderRadius: BorderRadius.circular(11),
                                      boxShadow: [
                                        BoxShadow(
                                          color: TodoPal.header.withValues(
                                            alpha: 0.24,
                                          ),
                                          blurRadius: 8,
                                          offset: const Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Row(
                              children: [
                                _headerTab(
                                  index: 0,
                                  icon: Icons.check_circle_outline_rounded,
                                  label: 'Tugas',
                                ),
                                _headerTab(
                                  index: 1,
                                  icon: _alarm && _timeMin != null
                                      ? Icons.alarm_on_rounded
                                      : Icons.alarm_rounded,
                                  label: 'Alarm',
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded, color: TodoPal.sec),
                      tooltip: 'Tutup',
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                SegmentReveal(
                  child: Column(
                    key: ValueKey<int>(_tab),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_tab == 0) ...[
                  // ---- tanggal cepat ----
                  _EditorDateStrip(
                    selected: _date,
                    onPick: (d) => setState(() {
                      _date = d == null || dKey(d) == todoTodayKey() ? null : d;
                    }),
                    onCalendar: _pickDate,
                  ),
                  const SizedBox(height: 16),

                  TextField(
                    controller: _title,
                    autofocus: !editing,
                    textInputAction: TextInputAction.next,
                    style: const TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: TodoPal.ink,
                    ),
                    decoration: _field('Nama tugas'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _note,
                    minLines: 2,
                    maxLines: 5,
                    keyboardType: TextInputType.multiline,
                    style: const TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 13.5,
                      height: 1.4,
                      color: TodoPal.ink,
                    ),
                    decoration: _field('Deskripsi (opsional)', isMultiLine: true),
                  ),
                  const SizedBox(height: 14),

                  _label('Jam & pengingat'),
                  InkWell(
                    onTap: _openTimeReminderMenu,
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: TodoPal.field,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: TodoPal.hair, width: 1.2),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.schedule_rounded,
                            size: 19,
                            color: TodoPal.mintDeep,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _timeSummaryText(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontFamily: 'Manrope',
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: TodoPal.ink,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _timeMin == null
                                      ? 'Ketuk untuk atur jam & rentang aktivitas'
                                      : (_reminder
                                            ? 'Pengingat aktif'
                                            : 'Pengingat mati'),
                                  style: const TextStyle(
                                    fontFamily: 'Manrope',
                                    fontSize: 11.5,
                                    color: TodoPal.sec,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_timeMin != null)
                            InkWell(
                              onTap: () => setState(() {
                                _timeMin = null;
                                _endTimeMin = null;
                                _reminder = false;
                                _alarm = false;
                              }),
                              borderRadius: BorderRadius.circular(10),
                              child: const Padding(
                                padding: EdgeInsets.all(4),
                                child: Icon(
                                  Icons.close_rounded,
                                  size: 16,
                                  color: TodoPal.ter,
                                ),
                              ),
                            ),
                          const Icon(
                            Icons.chevron_right_rounded,
                            size: 19,
                            color: TodoPal.ter,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // ---- Submenu terkelompok ----
                  Container(
                    decoration: BoxDecoration(
                      color: TodoPal.field,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: TodoPal.hair, width: 1.2),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        _submenuRow(
                          icon: todoCatIcon(_cat),
                          title: 'Kategori',
                          value: _cat,
                          onTap: _openCatMenu,
                        ),
                        const Divider(height: 1, indent: 46, color: TodoPal.hair),
                        _submenuRow(
                          icon: Icons.flag_outlined,
                          title: 'Prioritas',
                          value: _pris[_pri],
                          onTap: _openPriorityMenu,
                        ),
                        const Divider(height: 1, indent: 46, color: TodoPal.hair),
                        _submenuRow(
                          icon: Icons.repeat_rounded,
                          title: 'Pengulangan',
                          value: switch (_repeat) {
                            'harian' => 'Harian',
                            'mingguan' => 'Mingguan',
                            'bulanan' => 'Bulanan',
                            _ => 'Tidak berulang',
                          },
                          onTap: _openRepeatMenu,
                        ),
                        const Divider(height: 1, indent: 46, color: TodoPal.hair),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 4, 8, 4),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.calendar_month_rounded,
                                size: 19,
                                color: TodoPal.mintDeep,
                              ),
                              const SizedBox(width: 12),
                              const Expanded(
                                child: Text(
                                  'Rutinitas bulanan',
                                  style: TextStyle(
                                    fontFamily: 'Manrope',
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: TodoPal.ink,
                                  ),
                                ),
                              ),
                              Transform.scale(
                                scale: 0.8,
                                child: Switch.adaptive(
                                  value: _routine,
                                  activeThumbColor: Star.onAccent,
                                  activeTrackColor: TodoPal.mint,
                                  onChanged: (v) => setState(() => _routine = v),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  _label('Bonus XP'),
                  TextField(
                    controller: _xp,
                    keyboardType: TextInputType.number,
                    inputFormatters: [ThousandsSeparatorInputFormatter()],
                    style: const TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 13.5,
                      color: TodoPal.ink,
                    ),
                    decoration: _field('10'),
                  ),
                ] else ...[
                  // ---- Tab Alarm (ringkas & mandiri) ----
                  InkWell(
                    onTap: _pickTime,
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 20,
                      ),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            TodoPal.field,
                            _timeMin == null
                                ? TodoPal.field
                                : TodoPal.mintSoft.withValues(alpha: 0.55),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: _timeMin == null
                              ? TodoPal.hair
                              : TodoPal.header.withValues(alpha: 0.35),
                          width: 1.4,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: TodoPal.header.withValues(alpha: 0.06),
                            blurRadius: 14,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          Text(
                            _timeMin == null ? '--.--' : timeLabel(_timeMin!),
                            style: TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 40,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -1,
                              color: _timeMin == null
                                  ? TodoPal.ter
                                  : TodoPal.header,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _timeMin == null
                                ? 'Ketuk untuk pilih jam alarm'
                                : 'Ketuk untuk ubah jam',
                            style: const TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: TodoPal.sec,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _title,
                    textInputAction: TextInputAction.done,
                    style: const TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: TodoPal.ink,
                    ),
                    decoration: _field('Label alarm (opsional)'),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    decoration: BoxDecoration(
                      color: TodoPal.field,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: TodoPal.hair, width: 1.2),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        _submenuRow(
                          icon: Icons.repeat_rounded,
                          title: 'Ulangi',
                          value: switch (_repeat) {
                            'harian' => 'Harian',
                            'mingguan' => 'Mingguan',
                            'bulanan' => 'Bulanan',
                            _ => 'Sekali saja',
                          },
                          onTap: _openRepeatMenu,
                        ),
                        const Divider(
                          height: 1,
                          indent: 46,
                          color: TodoPal.hair,
                        ),
                        _submenuRow(
                          icon: Icons.music_note_rounded,
                          title: 'Nada alarm',
                          value: _sound.isEmpty
                              ? 'Ikuti setelan'
                              : TodoNotif.soundLabel(_sound),
                          onTap: _openSoundPickerMenu,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  const CustomAlarmCard(dense: true, activateNotifOnPick: false),
                  const SizedBox(height: 10),
                  const DevicePermissionsShortcutCard(),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                if (TodoNotif.ready && !TodoNotif.granted)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: InkWell(
                      onTap: _askPermission,
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: TodoPal.amberSoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Row(
                          children: [
                            Icon(
                              Icons.info_outline_rounded,
                              size: 14,
                              color: TodoPal.amber,
                            ),
                            SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Izin notifikasi belum aktif — ketuk untuk mengizinkan.',
                                style: TextStyle(
                                  fontFamily: 'Manrope',
                                  fontSize: 11,
                                  color: TodoPal.amber,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 6),

                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    onPressed: _save,
                    style: FilledButton.styleFrom(
                      backgroundColor: TodoPal.header,
                      foregroundColor: Star.onAccent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      textStyle: const TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: Text(
                      _tab == 1
                          ? (editing ? 'Simpan alarm' : 'Buat alarm')
                          : (editing ? 'Simpan perubahan' : 'Buat tugas'),
                    ),
                  ),
                ),
                if (editing) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    height: 42,
                    child: TextButton.icon(
                      onPressed: _delete,
                      style: TextButton.styleFrom(
                        foregroundColor: TodoPal.coral,
                        textStyle: const TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      label: Text(_tab == 1 ? 'Hapus alarm' : 'Hapus tugas'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _submenuRow({
    required IconData icon,
    required String title,
    required String value,
    required VoidCallback onTap,
  }) => InkWell(
    onTap: () {
      iosTapBuzz();
      onTap();
    },
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      child: Row(
        children: [
          Icon(icon, size: 19, color: TodoPal.mintDeep),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontFamily: 'Manrope',
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: TodoPal.ink,
              ),
            ),
          ),
          Flexible(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Manrope',
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: TodoPal.sec,
              ),
            ),
          ),
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right_rounded, size: 19, color: TodoPal.ter),
        ],
      ),
    ),
  );

  void _openCatMenu() => showSvSheet<void>(
    context,
    (ctx) => SheetFrame(
      title: 'Pilih kategori',
      children: [
        for (final c in kTodoCats)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              todoCatIcon(c),
              color: _cat == c ? TodoPal.header : TodoPal.sec,
            ),
            title: Text(
              c,
              style: TextStyle(
                fontFamily: 'Manrope',
                fontWeight: _cat == c ? FontWeight.w800 : FontWeight.w600,
                color: TodoPal.ink,
              ),
            ),
            trailing: _cat == c
                ? const Icon(Icons.check_rounded, color: TodoPal.header)
                : null,
            onTap: () {
              iosTapBuzz();
              setState(() => _cat = c);
              Navigator.pop(ctx);
            },
          ),
      ],
    ),
  );

  void _openPriorityMenu() => showSvSheet<void>(
    context,
    (ctx) => SheetFrame(
      title: 'Pilih prioritas',
      children: [
        for (var i = 0; i < _pris.length; i++)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              Icons.flag_rounded,
              color: i == 2
                  ? Star.error
                  : i == 1
                  ? TodoPal.amber
                  : TodoPal.sec,
            ),
            title: Text(
              _pris[i],
              style: TextStyle(
                fontFamily: 'Manrope',
                fontWeight: _pri == i ? FontWeight.w800 : FontWeight.w600,
                color: TodoPal.ink,
              ),
            ),
            trailing: _pri == i
                ? const Icon(Icons.check_rounded, color: TodoPal.header)
                : null,
            onTap: () {
              iosTapBuzz();
              setState(() => _pri = i);
              Navigator.pop(ctx);
            },
          ),
      ],
    ),
  );

  void _openRepeatMenu() => showSvSheet<void>(
    context,
    (ctx) => SheetFrame(
      title: 'Pengulangan',
      children: [
        for (final r in const {
          '': 'Tidak berulang',
          'harian': 'Harian',
          'mingguan': 'Mingguan',
          'bulanan': 'Bulanan',
        }.entries)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              Icons.repeat_rounded,
              color: _repeat == r.key ? TodoPal.header : TodoPal.sec,
            ),
            title: Text(
              r.value,
              style: TextStyle(
                fontFamily: 'Manrope',
                fontWeight: _repeat == r.key ? FontWeight.w800 : FontWeight.w600,
                color: TodoPal.ink,
              ),
            ),
            trailing: _repeat == r.key
                ? const Icon(Icons.check_rounded, color: TodoPal.header)
                : null,
            onTap: () {
              iosTapBuzz();
              setState(() {
                _repeat = r.key;
                if (_repeat.isNotEmpty) _routine = true;
              });
              Navigator.pop(ctx);
            },
          ),
      ],
    ),
  );

  String _timeSummaryText() {
    if (_timeMin == null) return 'Tanpa jam';
    if (_endTimeMin == null) return timeLabel(_timeMin!);
    return '${timeLabel(_timeMin!)} – ${timeLabel(_endTimeMin!)}';
  }

  Widget _headerTab({
    required int index,
    required IconData icon,
    required String label,
  }) {
    final active = _tab == index;
    return Expanded(
      child: InkWell(
        onTap: () {
          iosTapBuzz();
          setState(() => _tab = index);
        },
        borderRadius: BorderRadius.circular(11),
        child: SizedBox(
          height: 38,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: active ? Star.onAccent : TodoPal.sec,
              ),
              const SizedBox(width: 6),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 180),
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 13,
                  fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                  color: active ? Star.onAccent : TodoPal.sec,
                ),
                child: Text(label),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openTimeReminderMenu() => showSvSheet<void>(
    context,
    (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) => SheetFrame(
        title: 'Jam & Pengingat',
        children: [
          Container(
            decoration: BoxDecoration(
              color: TodoPal.field,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: TodoPal.hair, width: 1.2),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                _submenuRow(
                  icon: Icons.schedule_rounded,
                  title: 'Jam mulai',
                  value: _timeMin == null ? 'Tanpa jam' : timeLabel(_timeMin!),
                  onTap: () async {
                    await _pickTime();
                    setSheet(() {});
                  },
                ),
                const Divider(height: 1, indent: 46, color: TodoPal.hair),
                _submenuRow(
                  icon: Icons.timelapse_rounded,
                  title: 'Rentang Aktivitas',
                  value: (_timeMin != null && _endTimeMin != null)
                      ? '${timeLabel(_timeMin!)} – ${timeLabel(_endTimeMin!)}'
                      : 'Tidak diatur',
                  onTap: () {
                    if (_timeMin == null) {
                      _toast('Pilih jam mulai terlebih dahulu.', error: true);
                      return;
                    }
                    _openRangeMenu(onChanged: () => setSheet(() {}));
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _switchRow(
            icon: Icons.notifications_none_rounded,
            title: 'Ingatkan',
            subtitle: 'Kirim notifikasi saat jam mulai tiba.',
            value: _reminder && _timeMin != null,
            onChanged: _timeMin == null
                ? null
                : (v) {
                    setState(() => _reminder = v);
                    setSheet(() {});
                  },
          ),
          if (_timeMin != null) ...[
            const SizedBox(height: 6),
            TextButton.icon(
              onPressed: () {
                setState(() {
                  _timeMin = null;
                  _endTimeMin = null;
                  _reminder = false;
                  _alarm = false;
                });
                setSheet(() {});
              },
              icon: const Icon(Icons.close_rounded, size: 16),
              label: const Text('Hapus jam & rentang'),
              style: TextButton.styleFrom(foregroundColor: TodoPal.coral),
            ),
          ],
        ],
      ),
    ),
  );

  void _openRangeMenu({required VoidCallback onChanged}) => showSvSheet<void>(
    context,
    (ctx) => SheetFrame(
      title: 'Rentang Aktivitas',
      subtitle: 'Tentukan lama kegiatan sejak jam ${timeLabel(_timeMin!)}.',
      children: [
        for (final mins in const [0, 30, 60, 90, 120])
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              mins == 0 ? Icons.remove_circle_outline_rounded : Icons.timelapse_rounded,
              color: TodoPal.mintDeep,
            ),
            title: Text(
              mins == 0
                  ? 'Tidak diatur'
                  : (mins == 90
                        ? '1 jam 30 menit'
                        : mins >= 60
                        ? '${mins ~/ 60} jam'
                        : '$mins menit'),
              style: const TextStyle(
                fontFamily: 'Manrope',
                fontWeight: FontWeight.w600,
                color: TodoPal.ink,
              ),
            ),
            subtitle: mins > 0
                ? Text(
                    'Sampai ${timeLabel((_timeMin! + mins) % (24 * 60))}',
                    style: const TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 12,
                      color: TodoPal.sec,
                    ),
                  )
                : null,
            trailing: ((mins == 0 && _endTimeMin == null) ||
                    (mins > 0 && _endTimeMin == (_timeMin! + mins) % (24 * 60)))
                ? const Icon(Icons.check_rounded, color: TodoPal.header)
                : null,
            onTap: () {
              iosTapBuzz();
              setState(() {
                _endTimeMin = mins == 0 ? null : (_timeMin! + mins) % (24 * 60);
              });
              onChanged();
              Navigator.pop(ctx);
            },
          ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.edit_calendar_rounded, color: TodoPal.header),
          title: const Text(
            'Pilih jam selesai khusus',
            style: TextStyle(
              fontFamily: 'Manrope',
              fontWeight: FontWeight.w700,
              color: TodoPal.header,
            ),
          ),
          onTap: () async {
            Navigator.pop(ctx);
            final base = _endTimeMin ?? ((_timeMin! + 60) % (24 * 60));
            final picked = await showSvTimePicker(
              context: context,
              title: 'Pilih jam selesai',
              initialTime: TimeOfDay(hour: base ~/ 60, minute: base % 60),
            );
            if (picked != null && mounted) {
              setState(() => _endTimeMin = picked.hour * 60 + picked.minute);
              onChanged();
            }
          },
        ),
      ],
    ),
  );

  void _openSoundPickerMenu() => showSvSheet<void>(
    context,
    (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) => SheetFrame(
        title: 'Nada pengingat tugas',
        children: [
          for (final s in const [
            '',
            'sistem',
            'ding',
            'chime',
            'lembut',
            'kristal',
            'pagi',
            'tegas',
            'kustom',
            'hp',
          ])
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(
                s.isEmpty
                    ? 'Ikuti setelan global (${AppState.I.notifSoundLabel})'
                    : TodoNotif.soundLabel(s),
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontWeight: _sound == s ? FontWeight.w800 : FontWeight.w600,
                  color: TodoPal.ink,
                ),
              ),
              trailing: _sound == s
                  ? const Icon(Icons.check_rounded, color: TodoPal.header)
                  : null,
              onTap: () async {
                if (s == 'kustom' && !AppState.I.hasCustomAlarm) {
                  try {
                    final res = await AlarmAudio.pickCustomAudio();
                    if (res == null) return;
                    await AppState.I.setCustomAlarmAudio(
                      res.name,
                      uri: res.uri,
                      activateForNotif: false,
                    );
                  } catch (_) {
                    return;
                  }
                } else if (s == 'hp' && !AppState.I.hasCustomSystemNotif) {
                  try {
                    final res = await AlarmAudio.pickSystemNotif();
                    if (res == null) return;
                    await AppState.I.setSystemNotifAudio(res.name, res.uri);
                  } catch (_) {
                    return;
                  }
                }
                if (!mounted) return;
                setState(() => _sound = s);
                setSheet(() {});
                TodoNotif.showTest(sound: s);
              },
            ),
        ],
      ),
    ),
  );

  Widget _switchRow({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool>? onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(11, 3, 4, 3),
      decoration: Neu.well(r: 12, color: Star.fill),
      child: Row(
        children: [
          Icon(icon, size: 17, color: TodoPal.mintDeep),
          const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: TodoPal.ink,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 11.5,
                      height: 1.4,
                      color: TodoPal.ter,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Transform.scale(
            scale: 0.78,
            child: Switch.adaptive(
              value: value,
              activeThumbColor: Star.onAccent,
              activeTrackColor: TodoPal.mint,
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      text,
      style: const TextStyle(
        fontFamily: 'Manrope',
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: TodoPal.ter,
      ),
    ),
  );
}

class _EditorDateStrip extends StatelessWidget {
  final DateTime? selected;
  final ValueChanged<DateTime?> onPick;
  final VoidCallback onCalendar;

  const _EditorDateStrip({
    required this.selected,
    required this.onPick,
    required this.onCalendar,
  });

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    return SizedBox(
      height: 62,
      child: Row(
        children: [
          for (var i = 0; i < 5; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: _EditorDay(
                label: i == 0
                    ? 'Hari ini'
                    : kTodoHariPendek[today.add(Duration(days: i)).weekday],
                date: today.add(Duration(days: i)),
                selected: i == 0
                    ? selected == null
                    : selected != null &&
                          dKey(selected!) == dKey(today.add(Duration(days: i))),
                onTap: () =>
                    onPick(i == 0 ? null : today.add(Duration(days: i))),
              ),
            ),
          ],
          const SizedBox(width: 6),
          InkWell(
            onTap: onCalendar,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: 46,
              height: 52,
              decoration: Neu.well(r: 12, color: Star.fill),
              child: const Icon(
                Icons.event_rounded,
                size: 18,
                color: TodoPal.mintDeep,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EditorDay extends StatelessWidget {
  final String label;
  final DateTime date;
  final bool selected;
  final VoidCallback onTap;

  const _EditorDay({
    required this.label,
    required this.date,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        decoration: selected
            ? BoxDecoration(
                color: TodoPal.header,
                borderRadius: BorderRadius.circular(12),
              )
            : Neu.raised(r: 12, d: 3),
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: selected ? Star.onAccent70 : TodoPal.ter,
                ),
              ),
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '${date.day} ${kTodoBulan[date.month]}',
                maxLines: 1,
                style: TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: selected ? Star.onAccent : TodoPal.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

