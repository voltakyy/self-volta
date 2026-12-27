// TABUNGAN: satu celengan babi, satu target yang jumlahnya bebas. Setoran
// tercatat juga di halaman Uang; pengambilan bisa langsung dipakai atau
// kembali jadi uang pegangan. Bannernya sama dengan banner Profil.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data.dart';
import '../store.dart';
import '../theme.dart';
import '../ui_kit.dart';
import '../widgets.dart';
import '../widgets/sv_cover.dart';
import 'home/pulau_lembar.dart' show RecRow;
import 'home/pulau_scene.dart' show Pulau, fr;
import 'money_sheets.dart';
import 'tabungan/ayam_bank.dart';
import 'tabungan/lembar.dart';

/// Rp singkat untuk ruang sempit: 750 rb, 1,5 jt.
String rpShort(int v) {
  String cut(double x) => x
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'\.?0+$'), '')
      .replaceAll('.', ',');
  if (v >= 1000000000) return '${cut(v / 1e9)} M';
  if (v >= 1000000) return '${cut(v / 1e6)} jt';
  if (v >= 1000) return '${cut(v / 1e3)} rb';
  return '$v';
}

/// Tiga nominal setoran yang masuk akal untuk besar targetnya.
List<int> quickSavings(int target) {
  const steps = [
    5000, 10000, 20000, 50000, 100000, 200000, 500000, 1000000, 2000000, //
    5000000,
  ];
  final base = target > 0 ? target / 25 : 20000;
  final i = steps.lastIndexWhere((x) => x <= base).clamp(1, steps.length - 2);
  return steps.sublist(i - 1, i + 2);
}

/// Perkiraan tanggal tercapai dari ritme setoran 60 hari terakhir. Null bila
/// catatannya belum cukup (kurang dari seminggu atau dua setoran).
DateTime? savingEta(List<SavingEntry> log, int left, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  var net = 0, count = 0;
  DateTime? first;
  for (final e in log) {
    final d = e.day;
    if (d == null || today.difference(d).inDays > 60) continue;
    net += e.amt;
    if (e.amt > 0) count++;
    if (first == null || d.isBefore(first)) first = d;
  }
  if (first == null || count < 2 || net <= 0 || left <= 0) return null;
  final days = today.difference(first).inDays;
  if (days < 7) return null;
  final need = (left / (net / days)).ceil();
  return need > 3650 ? null : today.add(Duration(days: need));
}

class TabunganPage extends StatefulWidget {
  final ValueChanged<String>? onNavigate;
  const TabunganPage({super.key, this.onNavigate});
  @override
  State<TabunganPage> createState() => _TabunganPageState();
}

class _TabunganPageState extends State<TabunganPage> {
  bool _all = false;

  Future<void> _deposit(int v) async {
    final st = AppState.I, before = st.savingFrac;
    final go = await askOverSaving(context, v);
    if (!mounted || go == OverSaving.cancel) return;
    if (go == OverSaving.income) {
      return showMoneyEntry(context, kind: MoneyKind.masuk, amount: v);
    }
    final e = await st.depositSaving(v);
    if (!mounted || e == null) return;
    final after = st.savingFrac;
    var text = '${rp(v)} masuk celengan';
    if (st.goal.isSet && before < 1 && after >= 1) {
      text = 'Celengan penuh, target tercapai!';
      triumphBuzz();
    } else if ((after * 4).floor() > (before * 4).floor() && before < 1) {
      text = 'Sudah ${(after * 4).floor() * 25}% dari target';
      triumphBuzz();
    } else {
      iosTapBuzz();
    }
    svToast(
      context,
      text,
      action: SnackBarAction(
        label: 'Urungkan',
        onPressed: () => st.deleteSaving(e.id),
      ),
    );
  }

  Future<void> _delete(SavingEntry e) async {
    final st = AppState.I;
    final t = st.txns.where((t) => t.id == e.txnId).firstOrNull;
    if (!await st.deleteSaving(e.id)) {
      if (mounted) svToast(context, kSavingBlocked);
      return;
    }
    if (!mounted) return;
    svToast(
      context,
      '${rp(e.amt.abs())} dihapus dari riwayat',
      action: SnackBarAction(
        label: 'Urungkan',
        onPressed: () => st.restoreSaving(e, t),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AppState.I,
    builder: (context, _) {
      final st = AppState.I;
      final log = st.savingLog;
      final shown = _all ? log : log.take(6).toList();
      return ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 92),
        children: [
          const PageHead('Tabungan'),
          const _Stage(),
          const SizedBox(height: 14),
          _Numbers(st),
          const SizedBox(height: 22),
          if (st.savingReached)
            _Pill(
              'Pecahkan celengan',
              () => showWithdrawSheet(context, all: true),
              key: const Key('celengan-pecah'),
              main: true,
            )
          else
            Column(
              children: [
                _Balance(
                  onOpen: widget.onNavigate == null
                      ? null
                      : () => widget.onNavigate!('keuangan'),
                ),
                const SizedBox(height: 16),
                _Coins(quickSavings(st.goal.target), _deposit),
              ],
            ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _Pill(
                  st.savingReached ? 'Tambah lagi' : 'Nominal lain',
                  () => showMoneyEntry(context, kind: MoneyKind.tabung),
                  key: const Key('setor-lain'),
                ),
              ),
              if (st.savingTotal > 0 && !st.savingReached) ...[
                const SizedBox(width: 9),
                Expanded(
                  child: _Pill(
                    'Ambil',
                    () => showWithdrawSheet(context),
                    key: const Key('celengan-ambil'),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 26),
          const SectionTitle('Riwayat'),
          const SizedBox(height: 4),
          if (log.isEmpty)
            Text(
              'Belum ada setoran. Ketuk salah satu koin untuk mengisi celengan.',
              style: sv(14.5, c: Star.mut, h: 1.45),
            )
          else
            Panel(
              padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
              child: Column(
                children: [
                  for (final e in shown)
                    RecRow(
                      key: ValueKey('tabung-${e.id}'),
                      icon: e.done
                          ? Icons.emoji_events_outlined
                          : e.amt > 0
                          ? Icons.south_west_rounded
                          : Icons.north_east_rounded,
                      title: e.note.isEmpty ? 'Tabungan' : e.note,
                      sub: e.day == null ? e.date : dateId(e.day!),
                      trailing: Text(
                        '${e.amt > 0 ? '+' : '−'}${rp(e.amt.abs())}',
                        style: sv(
                          14.5,
                          w: FontWeight.w800,
                          c: e.amt > 0 ? Star.star : Star.ink,
                          tab: true,
                        ),
                      ),
                      onTap: () {
                        final t = st.txns
                            .where((t) => t.id == e.txnId)
                            .firstOrNull;
                        if (t != null) showMoneyEntry(context, edit: t);
                      },
                      onDelete: () => _delete(e),
                    ),
                ],
              ),
            ),
          if (log.length > 6)
            TextButton(
              onPressed: () {
                iosTapBuzz();
                setState(() => _all = !_all);
              },
              child: Text(
                _all
                    ? 'Tampilkan sedikit saja'
                    : 'Tampilkan semua ${log.length}',
              ),
            ),
        ],
      );
    },
  );
}

/// Celengan ayam jago 3D berdiri kokoh di atas meja bulat kayu planks
/// tepat di bawah tepi banner custom — tidak melayang dan tidak miring.
class _Stage extends StatelessWidget {
  const _Stage();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AppState.I,
    builder: (context, _) => LayoutBuilder(
      builder: (context, box) {
        final st = AppState.I;
        final w = math.min(182.0, box.maxWidth * .50);
        final tableW = w * 1.18;
        final pct = (st.savingFrac * 100).floor();
        return Stack(
          alignment: Alignment.bottomCenter,
          children: [
            // Banner custom pengguna di bagian atas (kaki ayam & meja di bawahnya).
            Padding(
              padding: const EdgeInsets.only(bottom: 50),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: const Stack(
                  children: [
                    SizedBox(width: double.infinity, child: SvCover()),
                    Positioned.fill(
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              stops: [0.0, 0.55, 1.0],
                              colors: [
                                Color(0x00000000),
                                Color(0x14101B31),
                                Color(0x3E101B31),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Meja bulat kayu planks sebagai alas rata tepat di bawah tepi banner.
            Positioned(
              bottom: 0,
              child: RoundPlankTable(width: tableW),
            ),
            // Celengan ayam jago 3D berdiri kokoh di tengah papan meja kayu (tidak melayang).
            Padding(
              padding: EdgeInsets.only(bottom: tableW * 0.068),
              child: Semantics(
                label: st.goal.isSet
                    ? 'Celengan ayam terisi $pct persen'
                    : 'Celengan ayam tanpa target',
                child: RoosterBank(
                  level: st.goal.isSet
                      ? st.savingFrac
                      : st.savingTotal > 0
                      ? .25
                      : 0,
                  width: w,
                  coins: st.savingTotal,
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}

class _Numbers extends StatelessWidget {
  final AppState st;
  const _Numbers(this.st);

  String _plan() {
    final g = st.goal, now = DateTime.now(), left = st.savingLeft;
    if (!g.isSet) return 'Jumlah dan namanya bebas, bisa diubah kapan saja.';
    if (left == 0) return 'Uangnya sudah cukup. Waktunya diwujudkan.';
    if (g.due != null) {
      final need = weeklyNeed(left, g.due!, now);
      return need == null
          ? 'Kurang ${rp(left)}. Tanggal targetnya sudah lewat, geser kalau perlu.'
          : 'Kurang ${rp(left)}. Sisihkan ${rp(need)} per minggu sampai ${dateId(g.due!)}.';
    }
    final eta = savingEta(st.savings, left, now);
    return eta == null
        ? 'Kurang ${rp(left)}.'
        : 'Kurang ${rp(left)}. Dengan ritme sekarang tercapai sekitar ${BULAN_ID[eta.month]} ${eta.year}.';
  }

  @override
  Widget build(BuildContext context) {
    final g = st.goal;
    return Column(
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(rp(st.savingTotal), style: fr(42, w: 700, h: 1.15)),
        ),
        const SizedBox(height: 4),
        if (g.isSet)
          InkWell(
            key: const Key('target-ubah'),
            borderRadius: BorderRadius.circular(22),
            onTap: () => showGoalSheet(context),
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      g.name.isEmpty
                          ? 'dari target ${rp(g.target)}'
                          : 'dari ${rp(g.target)} untuk ${g.name}',
                      textAlign: TextAlign.center,
                      style: fr(17),
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(
                    Icons.edit_outlined,
                    size: 19,
                    color: Pulau.ink,
                    semanticLabel: 'Ubah target',
                  ),
                ],
              ),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: _Pill(
              'Tentukan target',
              () => showGoalSheet(context),
              key: const Key('target-ubah'),
              main: true,
            ),
          ),
        if (g.isSet) ...[
          const SizedBox(height: 10),
          _Steps(st.savingFrac, g.target),
          const SizedBox(height: 10),
        ],
        Text(
          _plan(),
          textAlign: TextAlign.center,
          style: sv(14.5, c: Star.mut, h: 1.45),
        ),
      ],
    );
  }
}

/// Empat perhentian menuju penuh, supaya langkah berikutnya selalu dekat.
class _Steps extends StatelessWidget {
  final double v;
  final int target;
  const _Steps(this.v, this.target);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final cell = box.maxWidth / 4;
      return Stack(
        children: [
          Positioned(
            left: 0,
            right: cell / 2,
            top: 14,
            height: 8,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: ColoredBox(
                color: const Color(0xFFCBD8DC),
                child: AnimatedFractionallySizedBox(
                  duration: Duration(
                    milliseconds:
                        (MediaQuery.maybeDisableAnimationsOf(context) ?? false)
                        ? 0
                        : 1100,
                  ),
                  curve: Curves.easeInOutCubic,
                  alignment: Alignment.centerLeft,
                  // Titik 25% ada di tengah kolom pertama, bukan di ujungnya.
                  widthFactor: v <= .25
                      ? v / .25 * (.5 / 3.5)
                      : (.5 + (v - .25) * 4) / 3.5,
                  child: const ColoredBox(color: Pulau.teal),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (var i = 1; i <= 4; i++)
                Expanded(
                  child: Column(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: v >= i / 4 ? Pulau.gold : Colors.white,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: v >= i / 4
                                ? Pulau.ink
                                : const Color(0xFF7F92A8),
                            width: 3,
                          ),
                        ),
                        child: v >= i / 4
                            ? const Icon(
                                Icons.check_rounded,
                                size: 20,
                                color: Pulau.ink,
                              )
                            : i == 4
                            ? const Icon(
                                Icons.flag_rounded,
                                size: 18,
                                color: Pulau.ink,
                              )
                            : null,
                      ),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          rpShort(target * i ~/ 4),
                          style: fr(14.5, w: v >= i / 4 ? 700 : 500),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      );
    },
  );
}

/// Dari mana uangnya: saldo utama di halaman Uang.
class _Balance extends StatelessWidget {
  final VoidCallback? onOpen;
  const _Balance({this.onOpen});

  @override
  Widget build(BuildContext context) {
    final v = AppState.I.moneyNow.onHand;
    return Material(
      key: const Key('tabung-pegangan'),
      color: Colors.white,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => showOnHandSheet(context, onOpen: onOpen),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: Pulau.room['air'],
                      shape: BoxShape.circle,
                      border: Border.all(color: Pulau.ink, width: 3),
                    ),
                    child: const Icon(
                      Icons.account_balance_wallet_rounded,
                      size: 21,
                      color: Pulau.ink,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Uang pegangan', style: fr(16)),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            rp(v),
                            style: fr(
                              26,
                              w: 700,
                              h: 1.15,
                              c: v < 0 ? Pulau.deepBrick : Pulau.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.help_outline_rounded,
                    size: 24,
                    color: Pulau.ink,
                    semanticLabel: 'Apa itu uang pegangan?',
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const MoneyNote(
                'Saldo utama di halaman Uang. Setiap menabung, saldo ini '
                'berkurang.',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Setoran cepat berbentuk koin; makin besar nominalnya, makin besar koinnya.
class _Coins extends StatelessWidget {
  final List<int> amounts;
  final ValueChanged<int> onPick;
  const _Coins(this.amounts, this.onPick);

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const Key('tabung-koin'),
      children: [
        Text('Ketuk koin untuk menabung', style: fr(17, w: 600)),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, box) {
            final big = math.min(104.0, (box.maxWidth - 24) / 3);
            return Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < 3; i++) ...[
                  if (i > 0) const SizedBox(width: 12),
                  _coin(i, big * (.78 + .11 * i)),
                ],
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _coin(int i, double size) => Semantics(
    button: true,
    label: 'Tabung ${rp(amounts[i])}',
    excludeSemantics: true,
    child: Material(
      color: Pulau.gold,
      shape: const CircleBorder(side: BorderSide(color: Pulau.ink, width: 3.5)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('setor-$i'),
        onTap: () => onPick(amounts[i]),
        child: Container(
          width: size,
          height: size,
          margin: const EdgeInsets.all(3.5),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFF9A6A14), width: 2),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(rpShort(amounts[i]), style: fr(20, w: 700)),
          ),
        ),
      ),
    ),
  );
}

class _Pill extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final bool main;
  const _Pill(this.label, this.onTap, {super.key, this.main = false});

  @override
  Widget build(BuildContext context) => Material(
    color: main ? Pulau.ink : Colors.white,
    borderRadius: BorderRadius.circular(26),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            style: fr(17, w: 600, c: main ? Colors.white : Pulau.ink),
          ),
        ),
      ),
    ),
  );
}
