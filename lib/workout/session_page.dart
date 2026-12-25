// Layar sesi latihan (penuh, gelap) untuk program, fokus otot, Choice Plan,
// dan peregangan. Alur: kerja -> jeda -> kerja ... -> ringkasan.
//
// Hitungan waktu memakai jam dinding (DateTime), bukan jumlah detak timer,
// jadi tetap benar walau app sempat ditinggal ke latar belakang.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/alarm_audio.dart';
import '../store.dart';
import '../theme.dart';
import '../ui_kit.dart';
import '../widgets.dart';
import 'move_figure.dart';
import 'workout_data.dart';

Future<void> startWorkout(BuildContext context, WorkoutPlan plan) {
  if (plan.items.isEmpty) return Future.value();
  iosTapBuzz();
  return Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => WorkoutSessionPage(plan: plan),
    ),
  );
}

enum _Phase { work, rest, done }

class WorkoutSessionPage extends StatefulWidget {
  final WorkoutPlan plan;
  const WorkoutSessionPage({super.key, required this.plan});

  @override
  State<WorkoutSessionPage> createState() => _WorkoutSessionPageState();
}

class _WorkoutSessionPageState extends State<WorkoutSessionPage> {
  static const _night = Color(0xFF14223F);
  static const _soft = Color(0xD9FFFFFF);

  _Phase _phase = _Phase.work;
  int _ex = 0;
  int _set = 0;
  late final List<List<bool>> _done = [
    for (final e in widget.plan.items) List.filled(e.sets, false),
  ];
  final DateTime _started = DateTime.now();
  DateTime? _ended;
  Timer? _tick;

  /// Target selesai untuk jeda atau gerakan berwaktu.
  DateTime? _until;
  int _span = 1;
  int _pausedLeft = 0;
  bool _paused = false;
  int _gained = 0;
  bool _saved = false;

  List<PlanItem> get _items => widget.plan.items;
  PlanItem get _item => _items[_ex];
  int get _setsDone => _done.fold(0, (a, l) => a + l.where((x) => x).length);
  int get _elapsed =>
      (_ended ?? DateTime.now()).difference(_started).inSeconds;
  int get _left {
    if (_paused) return _pausedLeft;
    final u = _until;
    if (u == null) return 0;
    return math.max(0, (u.difference(DateTime.now()).inMilliseconds / 1000).ceil());
  }

  @override
  void initState() {
    super.initState();
    AlarmAudio.keepScreenOn(true);
    _tick = Timer.periodic(const Duration(milliseconds: 250), (_) => _onTick());
    _enterWork(auto: false);
  }

  @override
  void dispose() {
    _tick?.cancel();
    AlarmAudio.keepScreenOn(false);
    super.dispose();
  }

  void _onTick() {
    if (!mounted || _phase == _Phase.done) return;
    if (!_paused && _until != null && _left == 0) {
      triumphBuzz();
      _until = null;
      if (_phase == _Phase.rest) {
        _enterWork();
      } else {
        _completeSet();
      }
      return;
    }
    setState(() {});
  }

  /// Gerakan berwaktu langsung menghitung, kecuali set pertama sesi: user
  /// perlu sempat mengambil posisi, jadi menunggu ditekan.
  void _enterWork({bool auto = true}) {
    setState(() {
      _phase = _Phase.work;
      _until = null;
      _paused = false;
      if (_item.timed) {
        _span = _item.secs;
        if (auto) {
          _until = DateTime.now().add(Duration(seconds: _item.secs));
        } else {
          _paused = true;
          _pausedLeft = _item.secs;
        }
      }
    });
  }

  void _togglePause() {
    iosTapBuzz();
    setState(() {
      if (_paused) {
        _until = DateTime.now().add(Duration(seconds: _pausedLeft));
        _paused = false;
      } else {
        _pausedLeft = _left;
        _until = null;
        _paused = true;
      }
    });
  }

  (int, int)? get _nextSlot {
    if (_set + 1 < _item.sets) return (_ex, _set + 1);
    if (_ex + 1 < _items.length) return (_ex + 1, 0);
    return null;
  }

  void _completeSet() {
    _done[_ex][_set] = true;
    final next = _nextSlot;
    if (next == null) {
      _finish();
      return;
    }
    final rest = _item.rest;
    _ex = next.$1;
    _set = next.$2;
    if (rest <= 0) {
      _enterWork();
      return;
    }
    setState(() {
      _phase = _Phase.rest;
      _paused = false;
      _span = rest;
      _until = DateTime.now().add(Duration(seconds: rest));
    });
  }

  void _shiftRest(int s) {
    iosTapBuzz();
    final left = _left + s;
    if (left <= 0) {
      _enterWork();
      return;
    }
    setState(() {
      _until = DateTime.now().add(Duration(seconds: left));
      _span = math.max(_span, left);
    });
  }

  void _jump(int ex) {
    if (ex < 0 || ex >= _items.length) return;
    iosTapBuzz();
    _ex = ex;
    final open = _done[ex].indexWhere((d) => !d);
    _set = open < 0 ? _items[ex].sets - 1 : open;
    _enterWork(auto: false);
  }

  Future<void> _finish() async {
    _ended = DateTime.now();
    setState(() {
      _phase = _Phase.done;
      _until = null;
    });
    AlarmAudio.keepScreenOn(false);
    triumphBuzz();
    if (_saved || _setsDone == 0) return;
    _saved = true;
    final st = AppState.I;
    final xp = await st.addWorkoutLog(
      WorkoutLog(
        id: _started.millisecondsSinceEpoch,
        date: AppState.todayKey,
        plan: widget.plan.id,
        title: widget.plan.title,
        sets: _setsDone,
        totalSets: widget.plan.totalSets,
        seconds: _elapsed,
        kcal: kcalFor(st.weightKg, _elapsed / 60),
      ),
    );
    if (mounted) setState(() => _gained = xp);
  }

  Future<void> _askExit() async {
    if (_phase == _Phase.done || _setsDone == 0) {
      Navigator.pop(context);
      return;
    }
    final pick = await showSvSheet<String>(
      context,
      (ctx) => SheetFrame(
        title: 'Berhenti sekarang?',
        subtitle:
            '$_setsDone dari ${widget.plan.totalSets} set sudah kamu kerjakan.',
        children: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx, 'simpan'),
            child: const Text('Simpan yang sudah selesai'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Lanjut latihan'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'buang'),
            child: Text(
              'Keluar tanpa menyimpan',
              style: sv(14, w: FontWeight.w700, c: Star.error),
            ),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (pick == 'simpan') await _finish();
    if (pick == 'buang' && mounted) Navigator.pop(context);
  }

  static String clock(int s) =>
      '${s ~/ 60}.${(s % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (did, _) {
      if (!did) _askExit();
    },
    child: Scaffold(
      backgroundColor: _night,
      body: HillPanel(
        padding: EdgeInsets.zero,
        radius: 0,
        horizon: _phase == _Phase.done ? .3 : .52,
        front: const Color(0xFF17495A),
        back: const Color(0xFF1A3A55),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: switch (_phase) {
                _Phase.work => _work(),
                _Phase.rest => _rest(),
                _Phase.done => _summary(),
              },
            ),
          ),
        ),
      ),
    ),
  );

  Widget _top() => Padding(
    padding: const EdgeInsets.fromLTRB(8, 6, 18, 0),
    child: Row(
      children: [
        IconButton(
          tooltip: 'Berhenti',
          onPressed: _askExit,
          icon: const Icon(Icons.close_rounded, color: Colors.white, size: 26),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Row(
            children: [
              for (var i = 0; i < _items.length; i++)
                Expanded(
                  flex: _items[i].sets,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: ProgressLine(
                      _done[i].where((d) => d).length / _items[i].sets,
                      height: 5,
                      color: Star.workoutBright,
                      track: const Color(0x40FFFFFF),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Text(
          clock(_elapsed),
          style: sv(14, w: FontWeight.w700, c: Colors.white, tab: true),
        ),
      ],
    ),
  );

  /// Isi bisa digulir bila teks diperbesar; tombol selalu menempel di bawah.
  Widget _frame({required List<Widget> children, required Widget bottom}) =>
      Column(
        children: [
          _top(),
          Expanded(
            child: LayoutBuilder(
              builder: (_, box) => SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: children,
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
            child: bottom,
          ),
        ],
      );

  Widget _bigButton(String label, VoidCallback onTap, {Key? key}) => SizedBox(
    width: double.infinity,
    child: FilledButton(
      key: key,
      onPressed: onTap,
      style: FilledButton.styleFrom(
        backgroundColor: Star.workoutBright,
        foregroundColor: _night,
        minimumSize: const Size(0, 60),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      child: FittedBox(
        child: Text(label, style: sv(17, w: FontWeight.w800, c: _night)),
      ),
    ),
  );

  Widget _work() {
    final e = _item;
    final timed = e.timed;
    final figW = math.min(300.0, MediaQuery.sizeOf(context).height * .40);
    return _frame(
      children: [
        const SizedBox(height: 8),
        SizedBox(
          width: figW,
          child: MoveFigure.onDark(e.art, animate: !timed || !_paused, at: .5),
        ),
        const SizedBox(height: 18),
        Text(
          e.name,
          textAlign: TextAlign.center,
          style: sv(24, w: FontWeight.w800, c: Colors.white, h: 1.2, ls: -.6),
        ),
        const SizedBox(height: 2),
        Text(e.muscle, textAlign: TextAlign.center, style: sv(14, c: _soft)),
        const SizedBox(height: 14),
        FittedBox(
          child: Text(
            timed ? clock(_left) : '${e.reps}×',
            style: sv(
              64,
              w: FontWeight.w800,
              c: Colors.white,
              h: 1,
              ls: -3,
              tab: true,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          e.sets == 1
              ? 'Gerakan ${_ex + 1} dari ${_items.length}'
              : 'Set ${_set + 1} dari ${e.sets}'
                    '${e.perSide ? ', hitung per sisi' : ''}',
          style: sv(15, w: FontWeight.w600, c: _soft),
        ),
        if (e.cue.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            e.cue,
            textAlign: TextAlign.center,
            style: sv(14, c: Colors.white, h: 1.5),
          ),
        ],
        const SizedBox(height: 12),
      ],
      bottom: Column(
        children: [
          if (timed)
            _bigButton(
              _paused ? 'Mulai hitung' : 'Jeda',
              _togglePause,
              key: const Key('sesi-hitung'),
            )
          else
            _bigButton('Selesai set ini', () {
              iosTapBuzz();
              _completeSet();
            }, key: const Key('sesi-selesai-set')),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _ghost('Sebelumnya', _ex == 0 ? null : () => _jump(_ex - 1)),
              if (timed)
                _ghost('Selesai lebih awal', () {
                  iosTapBuzz();
                  _completeSet();
                }),
              _ghost(
                _ex + 1 < _items.length ? 'Lewati' : 'Akhiri',
                _ex + 1 < _items.length ? () => _jump(_ex + 1) : _askExit,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _ghost(String label, VoidCallback? onTap) => Flexible(
    child: TextButton(
      onPressed: onTap,
      child: FittedBox(
        child: Text(
          label,
          style: sv(
            14,
            w: FontWeight.w700,
            c: onTap == null ? const Color(0x59FFFFFF) : _soft,
          ),
        ),
      ),
    ),
  );

  Widget _rest() {
    final e = _item; // sudah menunjuk ke set berikutnya
    return _frame(
      children: [
        Text(
          'Istirahat',
          style: sv(20, w: FontWeight.w800, c: Colors.white, ls: -.4),
        ),
        const SizedBox(height: 18),
        SizedBox(
          width: 210,
          height: 210,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox.expand(
                child: CircularProgressIndicator(
                  value: (_left / _span).clamp(0.0, 1.0),
                  strokeWidth: 9,
                  strokeCap: StrokeCap.round,
                  backgroundColor: const Color(0x33FFFFFF),
                  valueColor: const AlwaysStoppedAnimation(Star.workoutBright),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(30),
                child: FittedBox(
                  child: Text(
                    clock(_left),
                    style: sv(
                      56,
                      w: FontWeight.w800,
                      c: Colors.white,
                      ls: -2,
                      tab: true,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _pill('−15 detik', () => _shiftRest(-15)),
            const SizedBox(width: 10),
            _pill('+30 detik', () => _shiftRest(30)),
          ],
        ),
        const SizedBox(height: 26),
        Row(
          children: [
            SizedBox(
              width: 104,
              child: MoveFigure.onDark(e.art, animate: true),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Setelah ini', style: sv(13, c: _soft)),
                  Text(
                    e.name,
                    style: sv(17, w: FontWeight.w800, c: Colors.white, h: 1.25),
                  ),
                  Text(
                    e.sets == 1 ? e.amount : 'Set ${_set + 1}, ${e.amount}',
                    style: sv(13.5, c: _soft, h: 1.4),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
      bottom: _bigButton('Lanjut sekarang', () {
        iosTapBuzz();
        _enterWork();
      }, key: const Key('sesi-lanjut')),
    );
  }

  Widget _pill(String label, VoidCallback onTap) => Flexible(
    child: OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        backgroundColor: const Color(0x1FFFFFFF),
        side: BorderSide.none,
        minimumSize: const Size(0, 46),
        shape: const StadiumBorder(),
      ),
      child: FittedBox(
        child: Text(label, style: sv(14, w: FontWeight.w700, c: Colors.white)),
      ),
    ),
  );

  Widget _summary() {
    final st = AppState.I;
    final total = widget.plan.totalSets;
    final minutes = math.max(1, (_elapsed / 60).round());
    final stretch = widget.plan.id.startsWith('stretch');
    final week = st.workoutLogsThisWeek.map((l) => l.date).toSet().length;
    return Column(
      children: [
        const Spacer(),
        SizedBox(
          width: 200,
          child: MoveFigure.onDark(stretch ? 'breathe' : 'jack', animate: true),
        ),
        const SizedBox(height: 22),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Text(
            _setsDone >= total ? 'Sesi selesai' : 'Sesi disimpan',
            textAlign: TextAlign.center,
            style: sv(28, w: FontWeight.w800, c: Colors.white, ls: -.9),
          ),
        ),
        const SizedBox(height: 4),
        Text(widget.plan.title, style: sv(15, c: _soft)),
        const SizedBox(height: 26),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              _fact('$_setsDone/$total', 'set'),
              _fact('$minutes', 'menit'),
              _fact('±${kcalFor(st.weightKg, minutes)}', 'kkal'),
              if (_gained > 0) _fact('+$_gained', 'XP'),
            ],
          ),
        ),
        const SizedBox(height: 22),
        if (!stretch)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              week >= st.workoutReminderDays.length
                  ? 'Target latihan minggu ini sudah tercapai.'
                  : 'Latihan ke-$week dari ${st.workoutReminderDays.length} hari minggu ini.',
              textAlign: TextAlign.center,
              style: sv(14, c: _soft, h: 1.4),
            ),
          ),
        const Spacer(flex: 2),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
          child: _bigButton('Tutup', () => Navigator.pop(context)),
        ),
      ],
    );
  }

  Widget _fact(String v, String label) => Expanded(
    child: Column(
      children: [
        FittedBox(
          child: Text(
            v,
            style: sv(26, w: FontWeight.w800, c: Colors.white, ls: -.8, tab: true),
          ),
        ),
        Text(label, style: sv(13, c: _soft)),
      ],
    ),
  );
}
