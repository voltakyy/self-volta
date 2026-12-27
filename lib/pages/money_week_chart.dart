// Belanja per hari, satu minggu sekali tampil. Sebulan penuh dalam satu baris
// membuat tiap batang hanya selebar 10 piksel; tujuh kolom cukup lebar untuk
// jari. Deretan minggu di atasnya tetap memberi gambaran sebulan.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data.dart';
import '../store.dart';
import '../theme.dart';
import '../ui_kit.dart';
import '../widgets.dart';
import 'money_day_sheet.dart';
import 'money_sheets.dart';
import 'tabungan_page.dart' show rpShort;

const _short = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
const _long = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];
const _over = Color(0xFFE08A12);
const _overInk = Color(0xFF8A4B00);

/// Angka di atas batang: 245 rb, bukan 245,48 rb. Angka persisnya di rincian.
String _brief(int v) => rpShort(
  v >= 10000000
      ? v ~/ 1000000 * 1000000
      : v >= 1000000
      ? v ~/ 100000 * 100000
      : v >= 10000
      ? v ~/ 1000 * 1000
      : v ~/ 100 * 100,
);

/// Tanggal-tanggal tiap minggu berurutan per 7 hari (1–7, 8–14, 15–21, 22–28, sisa);
/// 0 = slot kosong di akhir bulan.
List<List<int>> monthWeeks(int year, int month) {
  final days = DateTime(year, month + 1, 0).day;
  return [
    for (var start = 1; start <= days; start += 7)
      [for (var c = 0; c < 7; c++) start + c <= days ? start + c : 0],
  ];
}

class MoneyWeekChart extends StatefulWidget {
  final MoneyMonth m;
  const MoneyWeekChart({super.key, required this.m});
  @override
  State<MoneyWeekChart> createState() => _MoneyWeekChartState();
}

class _MoneyWeekChartState extends State<MoneyWeekChart> {
  late int _day = _start();

  MoneyMonth get m => widget.m;

  /// Hari ini; untuk bulan lain, belanja terakhirnya.
  int _start() {
    if (m.isCurrent) return DateTime.now().day;
    final last = m.perDay.lastIndexWhere((x) => x > 0);
    return last < 0 ? 1 : last + 1;
  }

  @override
  void didUpdateWidget(covariant MoneyWeekChart old) {
    super.didUpdateWidget(old);
    if (old.m.year != m.year || old.m.month != m.month) _day = _start();
  }

  void _pick(int day) {
    if (day == 0 || day == _day) return;
    HapticFeedback.selectionClick();
    setState(() => _day = day);
  }

  void _week(List<int> days) {
    if (days.contains(_day)) return;
    // Langsung ke hari yang paling mungkin dicari: belanja terbesar.
    final real = days.where((d) => d > 0).toList();
    final today = DateTime.now().day;
    _pick(
      m.isCurrent && real.contains(today)
          ? today
          : real.reduce((a, b) => m.perDay[b - 1] > m.perDay[a - 1] ? b : a),
    );
  }

  int _sum(List<int> days) =>
      days.fold(0, (a, d) => d == 0 ? a : a + m.perDay[d - 1]);

  @override
  Widget build(BuildContext context) {
    final weeks = monthWeeks(m.year, m.month);
    final week = weeks.firstWhere((w) => w.contains(_day));
    final real = week.where((d) => d > 0).toList();
    final total = _sum(week), safe = m.evenDaily * real.length;
    final month = BULAN_ID[m.month];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _WeekStrip(
          weeks: weeks,
          sums: [for (final w in weeks) _sum(w)],
          safe: m.evenDaily,
          selected: weeks.indexOf(week),
          onPick: (i) => _week(weeks[i]),
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    real.first == real.last
                        ? '${real.first} $month'
                        : '${real.first} sampai ${real.last} $month',
                    style: sv(13.5, c: Star.mut),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      rp(total),
                      style: sv(24, w: FontWeight.w800, tab: true, h: 1.25),
                    ),
                  ),
                ],
              ),
            ),
            if (safe > 0)
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    total > safe
                        ? 'Lewat ${rp(total - safe)} dari batas minggu ini'
                        : 'Masih aman ${rp(safe - total)}',
                    textAlign: TextAlign.right,
                    style: sv(
                      13.5,
                      w: FontWeight.w700,
                      c: total > safe ? _overInk : Star.star,
                      h: 1.3,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (m.evenDaily > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                const SizedBox(
                  width: 16,
                  height: 2,
                  child: CustomPaint(painter: _Dash()),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Batas aman ${rpShort(m.evenDaily)}/hari',
                    style: sv(11.5, w: FontWeight.w600, c: Star.mut, tab: true),
                  ),
                ),
              ],
            ),
          ),
        _Columns(m: m, week: week, day: _day, onPick: _pick),
        const SizedBox(height: 12),
        _DayDetail(m: m, day: _day),
      ],
    );
  }
}

/// Seluruh bulan sebagai deretan minggu; garisnya menunjukkan besar belanja.
class _WeekStrip extends StatelessWidget {
  final List<List<int>> weeks;
  final List<int> sums;
  final int safe, selected;
  final ValueChanged<int> onPick;
  const _WeekStrip({
    required this.weeks,
    required this.sums,
    required this.safe,
    required this.selected,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    final peak = math.max(1, sums.reduce(math.max));
    return Row(
      children: [
        for (var i = 0; i < weeks.length; i++)
          Expanded(
            child: Builder(
              builder: (context) {
                final real = weeks[i].where((d) => d > 0).toList();
                final on = i == selected;
                final over = safe > 0 && sums[i] > safe * real.length;
                final range = real.length == 1
                    ? '${real.first}'
                    : '${real.first}–${real.last}';
                return Padding(
                  padding: EdgeInsets.only(left: i == 0 ? 0 : 5),
                  child: Semantics(
                    button: true,
                    selected: on,
                    label:
                        'Tanggal ${real.first} sampai ${real.last}, ${rp(sums[i])}',
                    excludeSemantics: true,
                    child: Material(
                      color: on ? Star.ink : Star.fill,
                      borderRadius: BorderRadius.circular(14),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        key: Key('minggu-$i'),
                        onTap: () => onPick(i),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 50),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 7,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    range,
                                    style: sv(
                                      14,
                                      w: FontWeight.w800,
                                      c: on ? Colors.white : Star.ink,
                                      tab: true,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(3),
                                  child: SizedBox(
                                    height: 5,
                                    child: ColoredBox(
                                      color: on
                                          ? const Color(0x40FFFFFF)
                                          : Star.fillStrong,
                                      child: FractionallySizedBox(
                                        alignment: Alignment.centerLeft,
                                        widthFactor: sums[i] == 0
                                            ? 0
                                            : math.max(.12, sums[i] / peak),
                                        heightFactor: 1,
                                        child: ColoredBox(
                                          color: over
                                              ? Star.workoutBright
                                              : on
                                              ? const Color(0xFF7FD6CC)
                                              : Star.star,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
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

/// Tujuh kolom setinggi grafik: seluruh kolomnya bisa diketuk, bukan hanya
/// batangnya. Jari yang digeser memilih hari di bawahnya.
class _Columns extends StatelessWidget {
  final MoneyMonth m;
  final List<int> week;
  final int day;
  final ValueChanged<int> onPick;
  const _Columns({
    required this.m,
    required this.week,
    required this.day,
    required this.onPick,
  });

  static const _h = 150.0;

  /// Ruang di puncak untuk angka nominal.
  static const _head = 22.0;

  @override
  Widget build(BuildContext context) {
    final base = m.evenDaily;
    final peak = week.fold(
      0,
      (a, d) => d == 0 ? a : math.max(a, m.perDay[d - 1]),
    );
    // Satu tagihan besar dipotong supaya hari lain tetap terbaca.
    final cap = base > 0 ? math.min(peak, base * 3) : peak;
    final scale = math.max(1, math.max(cap, base * 1.25).ceil());
    const room = _h - _head;
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final now = DateTime.now();
    final text = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.35);
    return LayoutBuilder(
      builder: (context, box) {
        void at(Offset p) =>
            onPick(week[(p.dx / box.maxWidth * 7).floor().clamp(0, 6)]);
        return GestureDetector(
          onHorizontalDragStart: (d) => at(d.localPosition),
          onHorizontalDragUpdate: (d) => at(d.localPosition),
          child: Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: week[i] == 0
                      ? const SizedBox(height: _h + 48)
                      : _column(i, week[i], cap, scale, room, still, now, text),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _column(
    int i,
    int d,
    int cap,
    int scale,
    double room,
    bool still,
    DateTime now,
    TextScaler text,
  ) {
    final wd = DateTime(m.year, m.month, d).weekday - 1;
    final v = m.perDay[d - 1];
    final on = d == day;
    final over = m.evenDaily > 0 && v > m.evenDaily;
    final today = m.isCurrent && d == now.day;
    final future = m.isCurrent ? d > now.day : m.day == 0;
    final height = v == 0
        ? 0.0
        : math.max(8.0, room * math.min(v, cap) / scale);
    return Semantics(
      button: true,
      selected: on,
      label:
          '${_long[wd]} tanggal $d${today ? ', hari ini' : ''}, ${v == 0 ? 'tidak ada belanja' : rp(v)}${over ? ', di atas rata-rata aman' : ''}',
      excludeSemantics: true,
      child: GestureDetector(
        key: Key('batang-$d'),
        behavior: HitTestBehavior.opaque,
        onTap: () => onPick(d),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2.5),
          child: Column(
            children: [
              Container(
                height: _h,
                decoration: BoxDecoration(
                  color: on
                      ? const Color(0xFFDCE8E8)
                      : Star.fill.withValues(alpha: future ? .45 : 1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Stack(
                  alignment: Alignment.bottomCenter,
                  children: [
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: height),
                      duration: Duration(milliseconds: still ? 0 : 420),
                      curve: Curves.easeOutCubic,
                      builder: (_, h, _) => Stack(
                        fit: StackFit.expand,
                        alignment: Alignment.bottomCenter,
                        children: [
                          if (v == 0)
                            Positioned(
                              left: 5,
                              right: 5,
                              bottom: 0,
                              height: 4,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: on
                                      ? Star.ink.withValues(alpha: 0.25)
                                      : Star.line,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                            )
                          else
                            Positioned(
                              left: 3,
                              right: 3,
                              bottom: 0,
                              height: h,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: over
                                      ? (on
                                          ? _over
                                          : _over.withValues(alpha: 0.85))
                                      : (on || today
                                          ? Star.ink
                                          : Star.star.withValues(alpha: 0.62)),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                            ),
                          if (m.evenDaily > 0)
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: room * m.evenDaily / scale - 1,
                              height: 2,
                              child: const CustomPaint(painter: _Dash()),
                            ),
                          // Tanda potong: batang aslinya lebih tinggi lagi.
                          if (v > cap && h > 40)
                            Positioned(
                              left: 3,
                              right: 3,
                              bottom: h - 24,
                              height: 9,
                              child: CustomPaint(
                                painter: _Cut(
                                  on ? const Color(0xFFDCE8E8) : Star.fill,
                                ),
                              ),
                            ),
                          if (v > 0)
                            Positioned(
                              left: 1,
                              right: 1,
                              bottom: h + 3,
                              // Alasnya menutup garis aman di belakang angka.
                              child: ColoredBox(
                                color: on ? const Color(0xFFDCE8E8) : Star.fill,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    _brief(v),
                                    textScaler: text,
                                    style: sv(
                                      12.5,
                                      w: FontWeight.w800,
                                      c: over ? _overInk : Star.ink,
                                      tab: true,
                                      h: 1.2,
                                    ),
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
              const SizedBox(height: 5),
              Container(
                height: 42,
                width: double.infinity,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: on ? Star.ink : null,
                  borderRadius: BorderRadius.circular(12),
                  border: today && !on
                      ? Border.all(color: Star.ink, width: 1.5)
                      : null,
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    children: [
                      Text(
                        _short[wd],
                        style: sv(
                          12,
                          c: on ? Colors.white : Star.mut,
                          w: FontWeight.w600,
                          h: 1.2,
                        ),
                      ),
                      Text(
                        '$d',
                        style: sv(
                          14.5,
                          w: FontWeight.w800,
                          c: on ? Colors.white : Star.ink,
                          h: 1.2,
                          tab: true,
                        ),
                      ),
                    ],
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

class _Dash extends CustomPainter {
  const _Dash();
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = Star.ink
      ..strokeWidth = 1.6;
    for (var x = 0.0; x < s.width; x += 8) {
      c.drawLine(Offset(x, 1), Offset(math.min(x + 4.5, s.width), 1), p);
    }
  }

  @override
  bool shouldRepaint(_Dash o) => false;
}

class _Cut extends CustomPainter {
  final Color color;
  const _Cut(this.color);
  @override
  void paint(Canvas c, Size s) => c.drawLine(
    Offset(-2, s.height),
    Offset(s.width + 2, 0),
    Paint()
      ..color = color
      ..strokeWidth = 4,
  );
  @override
  bool shouldRepaint(_Cut o) => o.color != color;
}

/// Rincian hari terpilih, menetap di bawah grafik: tidak tertutup jari.
class _DayDetail extends StatelessWidget {
  final MoneyMonth m;
  final int day;
  const _DayDetail({required this.m, required this.day});

  @override
  Widget build(BuildContext context) {
    final key = AppState.keyOf(m.year, m.month);
    final list = AppState.I.txns
        .where((t) => t.bln == key && t.hari == day)
        .toList();
    final v = m.perDay[day - 1], base = m.evenDaily;
    final date = DateTime(m.year, m.month, day);
    final future = date.isAfter(DateTime.now());
    final note = v == 0
        ? future
              ? 'Belum sampai harinya'
              : 'Tidak ada belanja'
        : base == 0
        ? '${list.length} catatan'
        : v > base
        ? 'Lewat ${rp(v - base)} dari rata-rata aman'
        : '${rp(base - v)} di bawah rata-rata aman';
    final action = list.isNotEmpty
        ? 'Lihat ${list.length} catatan'
        : future
        ? null
        : 'Catat belanja';
    void open() {
      iosTapBuzz();
      list.isNotEmpty
          ? showMoneyDay(context, day)
          : showMoneyEntry(context, date: date);
    }

    return Material(
      key: const Key('grafik-rincian'),
      color: v > base && base > 0 ? const Color(0xFFFDF0DA) : Star.fill,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: action == null ? null : open,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 11, 8, 11),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${_long[date.weekday - 1]}, $day ${BULAN_ID[m.month]}',
                      style: sv(14.5, w: FontWeight.w700),
                    ),
                  ),
                  if (v > 0)
                    Padding(
                      padding: const EdgeInsets.only(left: 10, right: 6),
                      child: Text(
                        rp(v),
                        style: sv(17, w: FontWeight.w800, tab: true),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                note,
                style: sv(
                  13.5,
                  c: v > base && base > 0 ? _overInk : Star.mut,
                  h: 1.35,
                ),
              ),
              if (action != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: v > base && base > 0
                            ? _over.withValues(alpha: 0.45)
                            : Star.star.withValues(alpha: 0.35),
                        width: 1.2,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            action,
                            style: sv(
                              13.5,
                              w: FontWeight.w800,
                              c: v > base && base > 0 ? _overInk : Star.ink,
                            ),
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: v > base && base > 0 ? _overInk : Star.ink,
                        ),
                      ],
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
