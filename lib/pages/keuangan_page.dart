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
import 'tabungan/celengan.dart';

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
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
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
                ? 'Rata-rata aman ${rp(m.evenDaily)} sehari'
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
                _calendar ? _Calendar(m: m) : _DayChart(m: m),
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
    return Panel(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      radius: 24,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: sv(14, w: FontWeight.w700, c: Star.mut)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              rp(big.abs()),
              key: const Key('uang-utama'),
              style: sv(
                42,
                w: FontWeight.w800,
                c: neg ? Paper.amberInk : Star.ink,
                ls: -2,
                h: 1.15,
                tab: true,
              ),
            ),
          ),
          if (hint != null) Text(hint, style: sv(13, c: Star.mut, h: 1.4)),
          const SizedBox(height: 16),
          MoneyPace(m),
          if (cur && m.day >= 5 && m.spent > 0 && m.budget > 0) ...[
            const SizedBox(height: 4),
            Text(
              m.projected > m.budget
                  ? 'Dengan ritme ini belanja akhir bulan sekitar ${rp(m.projected)}, lewat ${rp(m.projected - m.budget)}.'
                  : 'Dengan ritme ini belanja akhir bulan sekitar ${rp(m.projected)}.',
              style: sv(12.5, c: Star.mut, h: 1.4, tab: true),
            ),
          ],
          const SizedBox(height: 14),
          const Divider(height: 1),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _fact('Terpakai', rp(m.spent)),
              const SizedBox(width: 10),
              if (m.saved > 0) ...[
                _fact('Ditabung', rp(m.saved)),
                const SizedBox(width: 10),
              ] else if (m.saved < 0) ...[
                _fact('Dari tabungan', rp(-m.saved)),
                const SizedBox(width: 10),
              ] else ...[
                _fact('Masuk', rp(m.received)),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: InkWell(
                  key: const Key('uang-pegangan'),
                  onTap: m.isCurrent ? () => showOnHandSheet(context) : null,
                  child: Row(
                    children: [_fact('Uang pegangan', rp(m.onHand))],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _fact(String label, String v) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: sv(12.5, c: Star.mut)),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(v, style: sv(15.5, w: FontWeight.w800, ls: -.3, tab: true)),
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
    Widget btn(MoneyKind k, String label, IconData icon, {bool main = false}) =>
        Expanded(
          child: Material(
            color: main ? Star.ink : Star.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: main
                  ? BorderSide.none
                  : const BorderSide(color: Star.lineSoft),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: Key('uang-${k.name}'),
              onTap: () => showMoneyEntry(context, kind: k, date: date),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 6),
                child: Column(
                  children: [
                    Icon(icon, size: 22, color: main ? Colors.white : Star.ink),
                    const SizedBox(height: 5),
                    FittedBox(
                      child: Text(
                        label,
                        style: sv(
                          14,
                          w: FontWeight.w700,
                          c: main ? Colors.white : Star.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
    return Row(
      children: [
        btn(MoneyKind.keluar, 'Keluar', Icons.north_east_rounded, main: true),
        const SizedBox(width: 8),
        btn(MoneyKind.masuk, 'Masuk', Icons.south_west_rounded),
        const SizedBox(width: 8),
        btn(MoneyKind.tabung, 'Tabung', Icons.savings_outlined),
      ],
    );
  }
}

/// Batang per tanggal dengan garis rata-rata aman. Satu tagihan besar (kos,
/// listrik) dipotong di puncak supaya hari lain tetap terbaca.
class _DayChart extends StatelessWidget {
  final MoneyMonth m;
  const _DayChart({required this.m});

  @override
  Widget build(BuildContext context) {
    final base = m.evenDaily;
    final peak = m.perDay.fold<int>(0, math.max);
    if (peak == 0) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 34),
        child: Text(
          'Grafik muncul setelah ada belanja yang dicatat.',
          textAlign: TextAlign.center,
          style: sv(13.5, c: Star.mut, h: 1.4),
        ),
      );
    }
    final top = base > 0 ? math.min(peak, base * 3) : peak;
    final scaleMax = math.max(top, base).toDouble() * 1.05;
    const h = 120.0;
    return Column(
      children: [
        SizedBox(
          height: h,
          child: Stack(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < m.days; i++)
                    Expanded(
                      child: Semantics(
                        button: true,
                        label: 'Tanggal ${i + 1}, ${rp(m.perDay[i])}',
                        child: GestureDetector(
                          key: Key('batang-${i + 1}'),
                          behavior: HitTestBehavior.opaque,
                          onTap: () => showMoneyDay(context, i + 1),
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: Container(
                              margin: const EdgeInsets.symmetric(horizontal: 1),
                              height: m.perDay[i] == 0
                                  ? 3
                                  : math.max(
                                      6,
                                      h * math.min(m.perDay[i], top) / scaleMax,
                                    ),
                              decoration: BoxDecoration(
                                color: m.perDay[i] == 0
                                    ? Star.fillStrong
                                    : base > 0 && m.perDay[i] > base
                                    ? Star.workoutBright
                                    : Star.star,
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              if (base > 0)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: h * base / scaleMax,
                  child: IgnorePointer(
                    child: Container(
                      height: 1.5,
                      color: Star.ink.withValues(alpha: .45),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (final d in ['1', '${m.days ~/ 2}', '${m.days}'])
              Expanded(
                child: Text(
                  d,
                  textAlign: d == '1'
                      ? TextAlign.left
                      : d == '${m.days}'
                      ? TextAlign.right
                      : TextAlign.center,
                  style: sv(12, c: Star.mut, tab: true),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Oranye berarti di atas rata-rata aman. Ketuk batang untuk rinciannya.',
          style: sv(12, c: Star.mut, h: 1.4),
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
                                style: sv(14.5, w: FontWeight.w700),
                              ),
                            ),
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
          PigFigure(level: st.savingFrac, width: 74),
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
