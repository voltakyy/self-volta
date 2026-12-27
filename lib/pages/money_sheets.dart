// Lembar catat uang: satu formulir untuk keluar, masuk, dan tabung. Dipakai
// Beranda dan halaman Uang, untuk mencatat baru maupun mengubah catatan lama.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data.dart';
import '../store.dart';
import '../theme.dart';
import '../ui_kit.dart';
import '../widgets.dart';

enum MoneyKind { keluar, masuk, tabung }

IconData moneyCatIcon(String kat) => switch (moneyCatOf(kat)) {
  'makan' => Icons.restaurant_rounded,
  'kos' => Icons.home_rounded,
  'transport' => Icons.two_wheeler_rounded,
  'belajar' => Icons.menu_book_rounded,
  'masuk' => Icons.south_west_rounded,
  'tabungan' || 'ambil' => Icons.savings_rounded,
  _ => Icons.shopping_bag_rounded,
};

/// Buka formulir. [edit] = ubah catatan lama; [date] = tanggal bawaan.
Future<void> showMoneyEntry(
  BuildContext context, {
  MoneyKind kind = MoneyKind.keluar,
  DateTime? date,
  Txn? edit,
  int amount = 0,
}) {
  iosTapBuzz();
  return showSvSheet<void>(
    context,
    (_) => _MoneyEntry(
      kind: kind,
      date: date,
      edit: edit,
      amount: amount,
      host: context,
    ),
  );
}

const kSavingBlocked =
    'Uang setoran ini sudah diambil. Hapus dulu pengambilannya.';

/// Setoran yang uangnya sudah diambil tidak boleh dihapus lebih dulu.
bool mayDeleteTxn(BuildContext context, Txn t) {
  final d = AppState.I.savingOfTxn(t.id);
  if (d == null || AppState.I.savingAllows(d)) return true;
  svToast(context, kSavingBlocked);
  return false;
}

/// Catatan merah: ke mana uangnya berpindah.
class MoneyNote extends StatelessWidget {
  final String text;
  const MoneyNote(this.text, {super.key});

  static const ink = Color(0xFF96290F);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
    decoration: BoxDecoration(
      color: const Color(0xFFFBE6DF),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 1),
          child: Icon(Icons.sync_alt_rounded, size: 18, color: ink),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            text,
            style: sv(14, w: FontWeight.w700, c: ink, h: 1.4),
          ),
        ),
      ],
    ),
  );
}

/// Penjelasan uang pegangan dengan angka pengguna sendiri.
Future<void> showOnHandSheet(BuildContext context, {VoidCallback? onOpen}) {
  iosTapBuzz();
  final m = AppState.I.moneyNow;
  Widget row(String label, int v, {bool plus = true, bool total = false}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: sv(15, w: total ? FontWeight.w800 : FontWeight.w500),
              ),
            ),
            Text(
              total ? rp(v) : '${plus ? '+' : '−'}${rp(v)}',
              style: sv(
                total ? 19 : 15,
                w: FontWeight.w800,
                c: total && v < 0 ? MoneyNote.ink : Star.ink,
                tab: true,
              ),
            ),
          ],
        ),
      );
  return showSvSheet<void>(
    context,
    (ctx) => SheetFrame(
      title: 'Uang pegangan',
      footer: onOpen == null
          ? null
          : FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                onOpen();
              },
              child: const Text('Buka halaman Uang'),
            ),
      children: [
        Text(
          'Uang yang masih kamu pegang bulan ini, di dompet maupun rekening.',
          style: sv(15, h: 1.45),
        ),
        const SizedBox(height: 10),
        row('Uang bulanan', m.income),
        if (m.received > 0) row('Pemasukan lain', m.received),
        row('Belanja', m.spent, plus: false),
        if (m.saved > 0)
          row('Masuk celengan', m.saved, plus: false)
        else if (m.saved < 0)
          row('Diambil dari celengan', -m.saved),
        const Divider(height: 14),
        row('Uang pegangan', m.onHand, total: true),
        const SizedBox(height: 10),
        const MoneyNote(
          'Ini saldo utama di halaman Uang. Menabung menguranginya, mengambil '
          'dari celengan menambahnya lagi.',
        ),
      ],
    ),
  );
}

enum OverSaving { cancel, income, anyway }

/// Menabung lebih besar dari uang pegangan: biasanya ada pemasukan yang
/// belum dicatat, jadi tawarkan itu dulu.
Future<OverSaving> askOverSaving(BuildContext context, int v) async {
  final left = AppState.I.moneyNow.onHand;
  if (v <= left) return OverSaving.anyway;
  final r = await showDialog<OverSaving>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Uang pegangan tidak cukup'),
      content: Text(
        'Kamu mau menabung ${rp(v)}, sedangkan uang pegangan di halaman Uang '
        '${left > 0 ? 'tinggal ${rp(left)}' : 'sudah habis'}. '
        'Kalau uangnya dari tempat lain, catat dulu sebagai pemasukan.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, OverSaving.cancel),
          child: const Text('Batal'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, OverSaving.anyway),
          child: const Text('Tetap tabung'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, OverSaving.income),
          child: const Text('Catat pemasukan'),
        ),
      ],
    ),
  );
  return r ?? OverSaving.cancel;
}

/// Hapus catatan dengan tombol Urungkan.
Future<void> deleteTxnWithUndo(BuildContext context, Txn t) async {
  final st = AppState.I;
  if (!mayDeleteTxn(context, t)) return;
  final dep = st.savingOfTxn(t.id);
  await st.delTxn(t.id);
  if (!context.mounted) return;
  svToast(
    context,
    'Catatan "${t.ket}" dihapus',
    action: SnackBarAction(
      label: 'Urungkan',
      onPressed: () => st.restoreTxn(t, deposit: dep),
    ),
  );
}

class _MoneyEntry extends StatefulWidget {
  final MoneyKind kind;
  final DateTime? date;
  final Txn? edit;
  final int amount;
  final BuildContext host;
  const _MoneyEntry({
    required this.kind,
    required this.host,
    this.date,
    this.edit,
    this.amount = 0,
  });

  @override
  State<_MoneyEntry> createState() => _MoneyEntryState();
}

class _MoneyEntryState extends State<_MoneyEntry> {
  late MoneyKind _kind;
  late String _cat;
  late DateTime _date;
  final _amount = TextEditingController();
  final _note = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final e = widget.edit;
    final now = DateTime.now();
    if (e == null) {
      _kind = widget.kind;
      _cat = 'makan';
      _date = widget.date ?? DateTime(now.year, now.month, now.day);
      if (widget.amount > 0) {
        _amount.text = ThousandsSeparatorInputFormatter.format(
          '${widget.amount}',
        );
      }
    } else {
      _kind = e.isIncome
          ? MoneyKind.masuk
          : e.isSaving || e.isWithdraw
          ? MoneyKind.tabung
          : MoneyKind.keluar;
      _cat = e.isExpense ? moneyCatOf(e.kat) : 'makan';
      final p = e.bln.split('-');
      _date = DateTime(int.parse(p[0]), int.parse(p[1]), e.hari);
      _amount.text = ThousandsSeparatorInputFormatter.format('${e.jml}');
      _note.text = e.ket;
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  int get _value => int.tryParse(_amount.text.replaceAll('.', '').trim()) ?? 0;

  void _add(int n) {
    iosTapBuzz();
    setState(() {
      _amount.text = ThousandsSeparatorInputFormatter.format('${_value + n}');
      _error = null;
    });
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final e = widget.edit;
    // Catatan lama hanya boleh pindah tanggal di bulan yang sama.
    final first = e == null
        ? DateTime(now.year - 2)
        : DateTime(_date.year, _date.month);
    final last = e == null ? now : DateTime(_date.year, _date.month + 1, 0);
    final d = await showDatePicker(
      context: context,
      initialDate: _date.isAfter(last) ? last : _date,
      firstDate: first,
      lastDate: last,
    );
    if (d != null) setState(() => _date = d);
  }

  Future<void> _save() async {
    final v = _value;
    if (v <= 0) {
      setState(() => _error = 'Isi nominalnya dulu.');
      return;
    }
    if (v > 1000000000) {
      setState(() => _error = 'Nominal paling besar Rp1 miliar.');
      return;
    }
    if (_busy) return;
    final today = DateTime.now();
    if (widget.edit == null &&
        _kind == MoneyKind.tabung &&
        _date.year == today.year &&
        _date.month == today.month) {
      final go = await askOverSaving(context, v);
      if (!mounted || go == OverSaving.cancel) return;
      if (go == OverSaving.income) {
        setState(() => _kind = MoneyKind.masuk);
        return;
      }
    }
    _busy = true;
    final st = AppState.I;
    final e = widget.edit;
    final kat = switch (_kind) {
      MoneyKind.keluar => _cat,
      MoneyKind.masuk => 'masuk',
      MoneyKind.tabung => 'tabungan',
    };
    final note = _note.text.trim().isNotEmpty
        ? _note.text.trim()
        : switch (_kind) {
            MoneyKind.keluar => moneyCatLabel(_cat),
            MoneyKind.masuk => 'Pemasukan',
            MoneyKind.tabung => moneyCatLabel(e?.kat ?? 'tabungan'),
          };
    if (e != null) {
      final d = st.savingOfTxn(e.id);
      if (d != null && !st.savingAllows(d, amt: e.isWithdraw ? -v : v)) {
        _busy = false;
        setState(() => _error = 'Isi celengan akan jadi minus.');
        return;
      }
      await st.updateTxn(e.id, ket: note, jml: v, hari: _date.day, kat: kat);
    } else if (_kind == MoneyKind.tabung) {
      await st.depositSaving(v, note: note, on: _date);
    } else {
      await st.addTxn(
        note,
        v,
        hari: _date.day,
        kat: kat,
        bln: AppState.keyOf(_date.year, _date.month),
      );
      st.claimXp('catat_uang', 15);
    }
    if (!mounted) return;
    Navigator.pop(context);
    if (widget.host.mounted) {
      svToast(
        widget.host,
        e != null
            ? 'Perubahan disimpan'
            : switch (_kind) {
                MoneyKind.keluar => 'Tercatat keluar ${rp(v)}',
                MoneyKind.masuk => 'Tercatat masuk ${rp(v)}',
                MoneyKind.tabung => '${rp(v)} masuk tabungan',
              },
      );
    }
  }

  /// Akibat langsung dari nominal yang sedang diketik.
  String? get _effect {
    final v = _value;
    final now = DateTime.now();
    if (v <= 0 || widget.edit != null) return null;
    final m = AppState.I.moneyNow;
    if (_kind == MoneyKind.tabung) return null; // dijelaskan catatan merah
    final sameMonth = _date.year == now.year && _date.month == now.month;
    if (!sameMonth) return null;
    if (_kind == MoneyKind.masuk) {
      return 'Uang pegangan jadi ${rp(m.onHand + v)}.';
    }
    if (m.budget <= 0) return null;
    if (_date.day != now.day) {
      return 'Sisa budget bulan ini jadi ${rp(m.budgetLeft - v)}.';
    }
    final left = m.leftToday - v;
    return left >= 0
        ? 'Sisa jatah hari ini jadi ${rp(left)}.'
        : 'Lewat jatah hari ini ${rp(-left)}.';
  }

  String _savingNote(DateTime now) {
    if (_date.year != now.year || _date.month != now.month) {
      return 'Diambil dari uang pegangan bulan ${BULAN_ID[_date.month]} di halaman Uang.';
    }
    final have = AppState.I.moneyNow.onHand, v = _value;
    const from = 'Diambil dari uang pegangan, saldo utama di halaman Uang';
    return v <= 0
        ? '$from (${rp(have)}).'
        : '$from: ${rp(have)} jadi ${rp(have - v)}.';
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.edit != null;
    final now = DateTime.now();
    final isToday =
        _date.year == now.year &&
        _date.month == now.month &&
        _date.day == now.day;
    final effect = _effect;
    return SheetFrame(
      title: editing ? 'Ubah catatan' : 'Catat uang',
      action: editing
          ? IconButton(
              tooltip: 'Hapus catatan',
              onPressed: () {
                Navigator.pop(context);
                deleteTxnWithUndo(widget.host, widget.edit!);
              },
              icon: const Icon(
                Icons.delete_outline_rounded,
                size: 22,
                color: Star.error,
              ),
            )
          : null,
      footer: FilledButton(
        onPressed: _save,
        child: Text(
          editing
              ? 'Simpan perubahan'
              : switch (_kind) {
                  MoneyKind.keluar => 'Simpan pengeluaran',
                  MoneyKind.masuk => 'Simpan pemasukan',
                  MoneyKind.tabung => 'Simpan ke tabungan',
                },
        ),
      ),
      children: [
        if (!editing || _kind != MoneyKind.tabung)
          Segments<MoneyKind>(
            value: _kind,
            items: [
              (MoneyKind.keluar, 'Keluar'),
              (MoneyKind.masuk, 'Masuk'),
              if (!editing) (MoneyKind.tabung, 'Tabung'),
            ],
            onPick: (k) => setState(() => _kind = k),
          ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              'Rp',
              style: sv(20, w: FontWeight.w700, c: Star.mut),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: IntrinsicWidth(
                child: TextField(
                  key: const Key('money-amount'),
                  controller: _amount,
                  autofocus: !editing,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    ThousandsSeparatorInputFormatter(),
                  ],
                  onChanged: (_) => setState(() => _error = null),
                  style: sv(36, w: FontWeight.w800, ls: -1.2, tab: true),
                  decoration: InputDecoration(
                    filled: false,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 6),
                    hintText: '0',
                    hintStyle: sv(
                      36,
                      w: FontWeight.w800,
                      c: Star.overlay,
                      ls: -1.2,
                    ),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                ),
              ),
            ),
          ],
        ),
        SizedBox(
          height: 20 * MediaQuery.textScalerOf(context).scale(1),
          child: (_error ?? effect) == null
              ? null
              : Text(
                  _error ?? effect!,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: sv(
                    12.5,
                    w: FontWeight.w600,
                    c: _error != null
                        ? Star.error
                        : effect!.startsWith('Lewat')
                        ? Paper.amberInk
                        : Star.mut,
                  ),
                ),
        ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final n in const [5000, 10000, 20000, 50000])
              ActionChip(
                label: Text('+${n ~/ 1000} rb'),
                onPressed: () => _add(n),
                backgroundColor: Star.fill,
                side: const BorderSide(color: Star.lineSoft),
                shape: const StadiumBorder(),
                labelStyle: sv(13, w: FontWeight.w700),
              ),
          ],
        ),
        SegmentReveal(
          child: KeyedSubtree(
            key: ValueKey<String>('sheet-${_kind.name}-$editing'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_kind == MoneyKind.tabung && !editing) ...[
                  const SizedBox(height: 16),
                  MoneyNote(_savingNote(now)),
                ],
                if (_kind == MoneyKind.keluar) ...[
                  const SizedBox(height: 18),
                  Text(
                    'Untuk apa?',
                    style: sv(13, w: FontWeight.w700, c: Star.mut),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final (k, label) in kMoneyCats)
                        ChoiceChip(
                          avatar: Icon(
                            moneyCatIcon(k),
                            size: 17,
                            color: _cat == k ? Star.onAccent : Star.mut,
                          ),
                          label: Text(label),
                          selected: _cat == k,
                          showCheckmark: false,
                          onSelected: (_) {
                            iosTapBuzz();
                            setState(() => _cat = k);
                          },
                          selectedColor: Star.ink,
                          backgroundColor: Star.surface,
                          side: BorderSide(
                            color: _cat == k ? Star.ink : Star.line,
                          ),
                          shape: const StadiumBorder(),
                          labelStyle: sv(
                            13,
                            w: FontWeight.w700,
                            c: _cat == k ? Star.onAccent : Star.ink,
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _note,
          maxLength: 60,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            counterText: '',
            hintText: switch (_kind) {
              MoneyKind.keluar => 'Catatan, mis. warteg depan kos',
              MoneyKind.masuk => 'Dari mana, mis. kiriman orang tua',
              MoneyKind.tabung => 'Catatan (boleh kosong)',
            },
          ),
        ),
        ...[
          const SizedBox(height: 4),
          NavRow(
            icon: Icons.event_rounded,
            title: 'Tanggal',
            value: isToday
                ? 'Hari ini'
                : '${_date.day} ${BULAN_ID[_date.month]}',
            last: true,
            onTap: _pickDate,
          ),
        ],
      ],
    );
  }
}
