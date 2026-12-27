// UANG — catat, lihat sisa jatah, pahami ke mana perginya.
//
// Semua angka berasal dari MoneyMonth (store.dart), sumber yang sama dengan
// kartu uang di Beranda. Halaman ini tidak menghitung sisa/jatah sendiri.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../tour/tour.dart';
import '../data.dart';
import '../store.dart';
import '../theme.dart';
import '../ui_kit.dart';
import '../widgets.dart';
import 'home/pilar.dart' show MoneyPace;
import 'money_calc.dart';
import 'money_day_sheet.dart';
import 'money_sheets.dart';
import 'money_week_chart.dart';
import 'tabungan/ayam_bank.dart';

class KeuanganPage extends StatefulWidget {
  final ValueChanged<String>? onNavigate;
  const KeuanganPage({super.key, this.onNavigate});

  @override
  State<KeuanganPage> createState() => _KeuanganPageState();
}

class _KeuanganPageState extends State<KeuanganPage> {
  bool _calendar = false;
  bool _all = false;

  void _month(int d) {
    iosTapBuzz();
    final st = AppState.I;
    st.goMonth(st.calYear, st.calMonth + d);
    setState(() => _all = false);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AppState.I,
    builder: (context, _) {
      final st = AppState.I;
      final m = st.moneySel;
      final now = DateTime.now();
      final txns = st.txnsSel
        ..sort(
          (a, b) => a.hari != b.hari
              ? b.hari.compareTo(a.hari)
              : b.id.compareTo(a.id),
        );
      // Mencatat dari bulan lain memakai tanggal di bulan itu.
      final date = m.isCurrent
          ? null
          : DateTime(m.year, m.month, math.max(1, m.day));
      return ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 92),
        children: [
          PageHead(
            'Uang',
            actions: [
              RoundIcon(
                key: const Key('uang-kalkulator'),
                icon: Icons.calculate_outlined,
                tooltip: 'Kalkulator',
                onTap: () => showMoneyCalc(context),
              ),
              RoundIcon(
                key: const Key('uang-atur'),
                icon: Icons.tune_rounded,
                tooltip: 'Atur uang bulanan dan budget',
                onTap: () =>
                    showSvSheet<void>(context, (_) => const _BudgetSheet()),
              ),
            ],
          ),
          _MonthBar(
            m: m,
            onPrev: () => _month(-1),
            onNext: () => _month(1),
            onToday: m.isCurrent
                ? null
                : () {
                    iosTapBuzz();
                    st.goToday();
                  },
          ),
          const SizedBox(height: 8),
          TourSpot('tur-jatah', child: _Overview(m: m)),
          const SizedBox(height: 10),
          if (m.year * 12 + m.month <= now.year * 12 + now.month)
            TourSpot('tur-catat', child: _Actions(date: date)),
          const SizedBox(height: 18),
          SectionTitle(
            'Belanja per hari',
            note: m.budget > 0
                ? 'Garis putus-putus: rata-rata aman ${rp(m.evenDaily)}'
                : null,
          ),
          const SizedBox(height: 8),
          Panel(
            key: const Key('tur-belanja'),
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
            child: Column(
              children: [
                Segments<bool>(
                  value: _calendar,
                  items: const [(false, 'Grafik'), (true, 'Kalender')],
                  onPick: (v) => setState(() => _calendar = v),
                ),
                const SizedBox(height: 14),
                SegmentReveal(
                  child: KeyedSubtree(
                    key: ValueKey<bool>(_calendar),
                    child: _calendar ? _Calendar(m: m) : MoneyWeekChart(m: m),
                  ),
                ),
              ],
            ),
          ),
          if (m.spent > 0) ...[
            const SizedBox(height: 18),
            const SectionTitle('Ke mana perginya'),
            const SizedBox(height: 4),
            _Categories(m: m),
          ],
          const SizedBox(height: 18),
          SectionTitle(
            'Catatan',
            note: txns.isEmpty ? null : '${txns.length} catatan bulan ini',
          ),
          const SizedBox(height: 4),
          if (txns.isEmpty)
            Panel(
              child: Text(
                'Belum ada catatan. Mulai dari belanja terakhirmu.',
                style: sv(14, c: Star.mut, h: 1.45),
              ),
            )
          else
            _TxnList(
              txns: _all ? txns : txns.take(8).toList(),
              m: m,
            ),
          if (txns.length > 8)
            TextButton(
              onPressed: () {
                iosTapBuzz();
                setState(() => _all = !_all);
              },
              child: Text(
                _all ? 'Tampilkan sedikit saja' : 'Tampilkan semua ${txns.length}',
              ),
            ),
          const SizedBox(height: 18),
          const SectionTitle('Tabungan'),
          const SizedBox(height: 4),
          _SavingPanel(onOpen: () => widget.onNavigate?.call('ingin')),
        ],
      );
    },
  );
}

class _MonthBar extends StatelessWidget {
  final MoneyMonth m;
  final VoidCallback onPrev, onNext;
  final VoidCallback? onToday;
  const _MonthBar({
    required this.m,
    required this.onPrev,
    required this.onNext,
    this.onToday,
  });

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Flexible(
        child: Text(
          '${BULAN_ID[m.month]} ${m.year}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: sv(16, w: FontWeight.w700),
        ),
      ),
      IconButton(
        tooltip: 'Bulan sebelumnya',
        onPressed: onPrev,
        icon: const Icon(Icons.chevron_left_rounded),
      ),
      IconButton(
        tooltip: 'Bulan berikutnya',
        onPressed: onNext,
        icon: const Icon(Icons.chevron_right_rounded),
      ),
      if (onToday != null)
        Flexible(
          child: TextButton(
            onPressed: onToday,
            child: const FittedBox(child: Text('Bulan ini')),
          ),
        ),
    ],
  );
}

class _Overview extends StatelessWidget {
  final MoneyMonth m;
  const _Overview({required this.m});

  @override
  Widget build(BuildContext context) {
    final cur = m.isCurrent;
    final big = cur ? m.leftToday : m.budgetLeft;
    final neg = big < 0;
    final label = cur
        ? (neg ? 'Lewat jatah hari ini' : 'Sisa jatah hari ini')
        : (neg ? 'Lewat budget' : 'Sisa budget');
    final hint = !cur
        ? null
        : m.spentToday > 0
        ? 'Jatah ${rp(m.allowance)}, sudah terpakai ${rp(m.spentToday)}'
        : 'Belum ada belanja hari ini';
    final statusText = cur
        ? (neg ? 'Lewat batas' : 'Aman hari ini')
        : (neg ? 'Lewat budget' : 'Budget aman');
    final gradColors = neg
        ? const [Color(0xFF7C2D12), Color(0xFFB45309)]
        : const [Color(0xFF0F2540), Color(0xFF1D3B63)];
    final glowColor = neg
        ? const Color(0xFFFDE047)
        : const Color(0xFF60A5FA);
    final midLabel = m.saved > 0
        ? 'Ditabung'
        : m.saved < 0
        ? 'Dari tabungan'
        : 'Masuk';
    final midValue = m.saved > 0
        ? rp(m.saved)
        : m.saved < 0
        ? rp(-m.saved)
        : rp(m.received);

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradColors,
        ),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.22),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: (neg ? const Color(0xFF7C2D12) : const Color(0xFF0F2540))
                .withValues(alpha: 0.22),
            offset: const Offset(0, 14),
            blurRadius: 28,
            spreadRadius: -4,
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            offset: const Offset(0, 4),
            blurRadius: 10,
            spreadRadius: -2,
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          // Lapisan kilau kaca diagonal (glassmorphic specular sheen).
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    stops: const [0.0, 0.38, 0.55, 1.0],
                    colors: [
                      Colors.white.withValues(alpha: 0.16),
                      Colors.white.withValues(alpha: 0.04),
                      Colors.white.withValues(alpha: 0.0),
                      Colors.black.withValues(alpha: 0.08),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // Aksen radial glow halus di pojok kanan atas untuk kedalaman ruang.
          Positioned(
            top: -42,
            right: -36,
            child: IgnorePointer(
              child: Container(
                width: 156,
                height: 156,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      glowColor.withValues(alpha: neg ? 0.24 : 0.22),
                      glowColor.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        style: sv(
                          13.5,
                          w: FontWeight.w700,
                          c: Colors.white.withValues(alpha: 0.78),
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.20),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: neg
                                  ? const Color(0xFFFDE047)
                                  : const Color(0xFF86EFAC),
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            statusText,
                            style: sv(
                              11.5,
                              w: FontWeight.w700,
                              c: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    neg ? '−${rp(big.abs())}' : rp(big.abs()),
                    key: const Key('uang-utama'),
                    style: sv(
                      40,
                      w: FontWeight.w800,
                      c: Colors.white,
                      ls: -1.8,
                      h: 1.12,
                      tab: true,
                    ),
                  ),
                ),
                if (hint != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    hint,
                    style: sv(
                      12.5,
                      c: Colors.white.withValues(alpha: 0.76),
                      h: 1.35,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      MoneyPace(m),
                      if (cur && m.day >= 5 && m.spent > 0 && m.budget > 0) ...[
                        const SizedBox(height: 4),
                        Text(
                          m.projected > m.budget
                              ? 'Dengan ritme ini belanja akhir bulan sekitar ${rp(m.projected)}, lewat ${rp(m.projected - m.budget)}.'
                              : 'Dengan ritme ini belanja akhir bulan sekitar ${rp(m.projected)}.',
                          style: sv(12, c: Star.mut, h: 1.35, tab: true),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: _glassFact('Terpakai', rp(m.spent))),
                    const SizedBox(width: 8),
                    Expanded(child: _glassFact(midLabel, midValue)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          key: const Key('uang-pegangan'),
                          borderRadius: BorderRadius.circular(14),
                          onTap: m.isCurrent
                              ? () => showOnHandSheet(context)
                              : null,
                          child: _glassFact(
                            'Uang pegangan',
                            rp(m.onHand),
                            tappable: m.isCurrent,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _glassFact(String label, String v, {bool tappable = false}) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.11),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: Colors.white.withValues(alpha: tappable ? 0.24 : 0.12),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: sv(11.5, w: FontWeight.w600, c: Colors.white70),
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                v,
                style: sv(
                  14.5,
                  w: FontWeight.w800,
                  c: Colors.white,
                  ls: -.2,
                  tab: true,
                ),
              ),
            ),
          ],
        ),
      );
}

class _Actions extends StatelessWidget {
  final DateTime? date;
  const _Actions({this.date});

  @override
  Widget build(BuildContext context) {
    Widget btn(
      MoneyKind k,
      String label,
      IconData icon, {
      bool main = false,
      required Color accent,
    }) => Expanded(
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: main
                ? const [Color(0xFF1A3558), Color(0xFF0E213A)]
                : const [Colors.white, Color(0xFFEDF3FA)],
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: main
                ? Colors.white.withValues(alpha: 0.22)
                : Colors.white.withValues(alpha: 0.9),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: main
                  ? const Color(0xFF0F2540).withValues(alpha: 0.22)
                  : const Color(0xFF0F2540).withValues(alpha: 0.09),
              offset: const Offset(0, 8),
              blurRadius: 18,
              spreadRadius: -3,
            ),
            BoxShadow(
              color: Colors.black.withValues(alpha: main ? 0.12 : 0.04),
              offset: const Offset(0, 2),
              blurRadius: 6,
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: Key('uang-${k.name}'),
            borderRadius: BorderRadius.circular(20),
            onTap: () => showMoneyEntry(context, kind: k, date: date),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
              child: Column(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: main
                          ? Colors.white.withValues(alpha: 0.16)
                          : accent.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: main
                            ? Colors.white.withValues(alpha: 0.24)
                            : accent.withValues(alpha: 0.22),
                      ),
                    ),
                    child: Icon(
                      icon,
                      size: 19,
                      color: main ? Colors.white : accent,
                    ),
                  ),
                  const SizedBox(height: 6),
                  FittedBox(
                    child: Text(
                      label,
                      style: sv(
                        13.5,
                        w: FontWeight.w800,
                        c: main ? Colors.white : Star.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return Row(
      children: [
        btn(
          MoneyKind.keluar,
          'Keluar',
          Icons.north_east_rounded,
          main: true,
          accent: Colors.white,
        ),
        const SizedBox(width: 10),
        btn(
          MoneyKind.masuk,
          'Masuk',
          Icons.south_west_rounded,
          accent: const Color(0xFF15803D),
        ),
        const SizedBox(width: 10),
        btn(
          MoneyKind.tabung,
          'Tabung',
          Icons.savings_outlined,
          accent: const Color(0xFFD97706),
        ),
      ],
    );
  }
}

class _Calendar extends StatelessWidget {
  final MoneyMonth m;
  const _Calendar({required this.m});

  @override
  Widget build(BuildContext context) {
    final st = AppState.I;
    final lead = DateTime(m.year, m.month, 1).weekday - 1;
    final rows = ((lead + m.days) / 7).ceil();
    final now = DateTime.now();
    Widget cell(int day) {
      final out = m.perDay[day - 1];
      final inc = st.txnInByDay(day) > 0;
      final today = m.isCurrent && day == now.day;
      final over = m.evenDaily > 0 && out > m.evenDaily;
      return Semantics(
        button: true,
        label: 'Tanggal $day, keluar ${rp(out)}',
        child: GestureDetector(
          key: Key('kalender-$day'),
          behavior: HitTestBehavior.opaque,
          onTap: () => showMoneyDay(context, day),
          child: Container(
            margin: const EdgeInsets.all(2),
            constraints: const BoxConstraints(minHeight: 42),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: out == 0
                  ? Colors.transparent
                  : over
                  ? const Color(0xFFFBDDA3)
                  : const Color(0xFFCDE8E4),
              borderRadius: BorderRadius.circular(12),
              border: today ? Border.all(color: Star.ink, width: 2) : null,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$day',
                  textScaler: MediaQuery.textScalerOf(
                    context,
                  ).clamp(maxScaleFactor: 1.4),
                  style: sv(
                    14,
                    w: today || out > 0 ? FontWeight.w800 : FontWeight.w500,
                    tab: true,
                  ),
                ),
                if (inc)
                  Container(
                    width: 5,
                    height: 5,
                    margin: const EdgeInsets.only(top: 2),
                    decoration: const BoxDecoration(
                      color: Star.info,
                      shape: BoxShape.circle,
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        Row(
          children: [
            for (final d in const ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'])
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(d, style: sv(12, c: Star.mut)),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        for (var r = 0; r < rows; r++)
          Row(
            children: [
              for (var c = 0; c < 7; c++)
                Expanded(
                  child: r * 7 + c < lead || r * 7 + c >= lead + m.days
                      ? const SizedBox(height: 46)
                      : cell(r * 7 + c - lead + 1),
                ),
            ],
          ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 14,
          runSpacing: 4,
          alignment: WrapAlignment.center,
          children: [
            _key(const Color(0xFFCDE8E4), 'Belanja'),
            _key(const Color(0xFFFBDDA3), 'Di atas rata-rata'),
            _key(Star.info, 'Ada pemasukan', dot: true),
          ],
        ),
      ],
    );
  }

  Widget _key(Color c, String t, {bool dot = false}) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: dot ? 6 : 12,
        height: dot ? 6 : 12,
        decoration: BoxDecoration(
          color: c,
          borderRadius: BorderRadius.circular(dot ? 6 : 4),
        ),
      ),
      const SizedBox(width: 6),
      Text(t, style: sv(12, c: Star.mut)),
    ],
  );
}

class _Categories extends StatelessWidget {
  final MoneyMonth m;
  const _Categories({required this.m});

  @override
  Widget build(BuildContext context) {
    final list = m.byCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Panel(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      child: Column(
        children: [
          for (final e in list)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Row(
                children: [
                  Icon(moneyCatIcon(e.key), size: 21, color: Star.ink),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                moneyCatLabel(e.key),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: sv(14.5, w: FontWeight.w700),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              rp(e.value),
                              style: sv(14.5, w: FontWeight.w800, tab: true),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              child: ProgressLine(
                                e.value / m.spent,
                                height: 6,
                                color: Star.star,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              '${(e.value / m.spent * 100).round()}%',
                              style: sv(12.5, c: Star.mut, tab: true),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _TxnList extends StatelessWidget {
  final List<Txn> txns;
  final MoneyMonth m;
  const _TxnList({required this.txns, required this.m});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    String label(int d) {
      if (m.isCurrent && d == now.day) return 'Hari ini';
      if (m.isCurrent && d == now.day - 1) return 'Kemarin';
      return '${HARI_ID[DateTime(m.year, m.month, d.clamp(1, m.days)).weekday]}, $d ${BULAN_ID[m.month]}';
    }

    return Panel(
      padding: const EdgeInsets.only(bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < txns.length; i++) ...[
            if (i == 0 || txns[i].hari != txns[i - 1].hari)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 13, 16, 3),
                child: Text(
                  label(txns[i].hari),
                  style: sv(12.5, w: FontWeight.w700, c: Star.mut),
                ),
              ),
            TxnRow(txns[i]),
          ],
        ],
      ),
    );
  }
}

class _SavingPanel extends StatelessWidget {
  final VoidCallback onOpen;
  const _SavingPanel({required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final st = AppState.I, g = st.goal;
    return Panel(
      key: const Key('uang-tabungan'),
      onTap: onOpen,
      child: Row(
        children: [
          RoosterBank(
            level: st.savingFrac,
            width: 68,
            coins: st.savingTotal,
            grounded: false,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        g.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: sv(15, w: FontWeight.w800),
                      ),
                    ),
                    if (g.isSet)
                      Text(
                        '${(st.savingFrac * 100).floor()}%',
                        style: sv(14, w: FontWeight.w800, tab: true),
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  !g.isSet
                      ? '${rp(st.savingTotal)} terkumpul. Tentukan targetnya.'
                      : st.savingReached
                      ? 'Target ${rp(g.target)} tercapai'
                      : '${rp(st.savingTotal)} terkumpul, kurang ${rp(st.savingLeft)}',
                  style: sv(13, c: Star.mut, h: 1.35, tab: true),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          const Icon(Icons.chevron_right_rounded, size: 20, color: Star.faint),
        ],
      ),
    );
  }
}

/// Uang bulanan & batas belanja, dengan akibatnya langsung terlihat.
class _BudgetSheet extends StatefulWidget {
  const _BudgetSheet();

  @override
  State<_BudgetSheet> createState() => _BudgetSheetState();
}

class _BudgetSheetState extends State<_BudgetSheet> {
  late final _income = TextEditingController(
    text: ThousandsSeparatorInputFormatter.format('${AppState.I.income}'),
  );
  late final _budget = TextEditingController(
    text: ThousandsSeparatorInputFormatter.format('${AppState.I.budget}'),
  );

  @override
  void dispose() {
    _income.dispose();
    _budget.dispose();
    super.dispose();
  }

  static int _v(TextEditingController c) =>
      (int.tryParse(c.text.replaceAll('.', '').trim()) ?? 0).clamp(
        0,
        1000000000,
      );

  Future<void> _save() async {
    final st = AppState.I
      ..income = _v(_income)
      ..budget = _v(_budget);
    await st.flushNow();
    if (!mounted) return;
    Navigator.pop(context);
  }

  Future<void> _clear() async {
    final st = AppState.I;
    final m = st.moneySel;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Hapus catatan ${BULAN_ID[m.month]} ${m.year}?'),
        content: const Text(
          'Semua pemasukan, pengeluaran, dan setoran di bulan ini hilang. '
          'Bulan lain tidak terpengaruh.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Hapus',
              style: sv(15, w: FontWeight.w700, c: Star.error),
            ),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await st.clearMonth(st.selKey);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final income = _v(_income), budget = _v(_budget);
    final now = DateTime.now();
    final days = AppState.daysIn(now.year, now.month);
    final spare = income - budget;
    return SheetFrame(
      title: 'Atur uang bulanan',
      footer: FilledButton(
        key: const Key('budget-simpan'),
        onPressed: _save,
        child: const Text('Simpan'),
      ),
      children: [
        _field(
          _income,
          'Uang bulanan',
          'Yang kamu terima di awal bulan',
          'budget-income',
        ),
        const SizedBox(height: 14),
        _field(
          _budget,
          'Batas belanja',
          'Yang boleh habis dalam sebulan',
          'budget-batas',
        ),
        const SizedBox(height: 14),
        Text(
          budget <= 0
              ? 'Isi batas belanja supaya jatah harian bisa dihitung.'
              : spare < 0
              ? 'Batas belanja lebih besar ${rp(-spare)} dari uang bulananmu.'
              : 'Rata-rata ${rp(budget ~/ days)} sehari'
                    '${spare > 0 ? ', dan ${rp(spare)} bisa ditabung.' : '.'}',
          style: sv(
            14,
            w: FontWeight.w600,
            c: spare < 0 && budget > 0 ? Paper.amberInk : Star.ink,
            h: 1.45,
          ),
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: _clear,
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            child: Text(
              'Hapus catatan ${BULAN_ID[AppState.I.calMonth]}',
              style: sv(13.5, w: FontWeight.w700, c: Star.error),
            ),
          ),
        ),
      ],
    );
  }

  Widget _field(
    TextEditingController c,
    String label,
    String help,
    String key,
  ) => TextField(
    key: Key(key),
    controller: c,
    keyboardType: TextInputType.number,
    inputFormatters: [
      FilteringTextInputFormatter.digitsOnly,
      ThousandsSeparatorInputFormatter(),
    ],
    onChanged: (_) => setState(() {}),
    style: sv(20, w: FontWeight.w800, tab: true),
    decoration: InputDecoration(
      labelText: label,
      helperText: help,
      prefixText: 'Rp ',
    ),
  );
}
