// Lembar Tabungan: menentukan target dan mengambil uang.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data.dart';
import '../../store.dart';
import '../../theme.dart';
import '../../ui_kit.dart';
import '../../widgets.dart';
import '../money_sheets.dart' show MoneyNote;

String dateId(DateTime d) => '${d.day} ${BULAN_ID[d.month]} ${d.year}';

/// Setoran per minggu supaya [left] terkumpul pada [due], dibulatkan ke atas
/// ke ribuan. Null bila tanggalnya sudah lewat.
int? weeklyNeed(int left, DateTime due, DateTime today) {
  final days = DateTime(
    due.year,
    due.month,
    due.day,
  ).difference(DateTime(today.year, today.month, today.day)).inDays;
  if (days < 0) return null;
  final weeks = (days / 7).ceil().clamp(1, 100000);
  return (left / weeks / 1000).ceil() * 1000;
}

int _num(TextEditingController c) =>
    int.tryParse(c.text.replaceAll('.', '').trim()) ?? 0;

class _MoneyField extends StatelessWidget {
  final TextEditingController c;
  final String label;
  final String? error, help;
  final VoidCallback onChanged;
  final Key field;
  const _MoneyField({
    required this.c,
    required this.label,
    required this.onChanged,
    required this.field,
    this.error,
    this.help,
  });

  @override
  Widget build(BuildContext context) => TextField(
    key: field,
    controller: c,
    keyboardType: TextInputType.number,
    inputFormatters: [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(10),
      ThousandsSeparatorInputFormatter(),
    ],
    onChanged: (_) => onChanged(),
    style: sv(24, w: FontWeight.w800, tab: true),
    decoration: InputDecoration(
      labelText: label,
      prefixText: 'Rp',
      prefixStyle: sv(24, w: FontWeight.w800, c: Star.mut),
      errorText: error,
      errorMaxLines: 2,
      helperText: help,
      helperMaxLines: 2,
      helperStyle: sv(13, c: Star.mut),
    ),
  );
}

Widget _chip(String label, VoidCallback onTap) => ActionChip(
  label: Text(label),
  onPressed: () {
    iosTapBuzz();
    onTap();
  },
  backgroundColor: Star.fill,
  side: BorderSide.none,
  shape: const StadiumBorder(),
  labelStyle: sv(14, w: FontWeight.w700),
);

// ------------------------------------------------------------------ target
Future<void> showGoalSheet(BuildContext context) {
  iosTapBuzz();
  return showSvSheet<void>(context, (_) => _GoalSheet(context));
}

class _GoalSheet extends StatefulWidget {
  final BuildContext host;
  const _GoalSheet(this.host);
  @override
  State<_GoalSheet> createState() => _GoalSheetState();
}

class _GoalSheetState extends State<_GoalSheet> {
  final _old = AppState.I.goal;
  late final _name = TextEditingController(text: _old.name);
  late final _target = TextEditingController(
    text: _old.isSet
        ? ThousandsSeparatorInputFormatter.format('${_old.target}')
        : '',
  );
  late DateTime? _due = _old.due;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _target.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final n = DateTime.now();
    final first = DateTime(n.year, n.month, n.day + 1);
    final d = await showDatePicker(
      context: context,
      initialDate: _due != null && !_due!.isBefore(first)
          ? _due!
          : DateTime(n.year, n.month + 3, n.day),
      firstDate: first,
      lastDate: DateTime(n.year + 20, 12, 31),
      helpText: 'Ingin terkumpul kapan?',
    );
    if (d != null) setState(() => _due = d);
  }

  void _set(SavingGoal g, String text) {
    final st = AppState.I, old = _old;
    st.setGoal(g);
    Navigator.pop(context);
    if (!widget.host.mounted) return;
    svToast(
      widget.host,
      text,
      action: SnackBarAction(
        label: 'Urungkan',
        onPressed: () => st.setGoal(old),
      ),
    );
  }

  void _save() {
    final v = _num(_target);
    if (v < 1000) {
      setState(() => _error = 'Isi targetnya, paling kecil Rp1.000.');
      return;
    }
    if (v > 1000000000) {
      setState(() => _error = 'Target paling besar Rp1 miliar.');
      return;
    }
    _set(
      SavingGoal(name: _name.text.trim(), target: v, due: _due),
      'Target ${rp(v)} disimpan',
    );
  }

  @override
  Widget build(BuildContext context) {
    final got = AppState.I.savingTotal, v = _num(_target);
    final left = v - got;
    final need = _due == null || left <= 0
        ? null
        : weeklyNeed(left, _due!, DateTime.now());
    return SheetFrame(
      title: _old.isSet ? 'Ubah target' : 'Tentukan target',
      action: _old.isSet
          ? IconButton(
              tooltip: 'Hapus target',
              onPressed: () => _set(
                const SavingGoal(),
                'Target dihapus, isi celengan tetap',
              ),
              icon: const Icon(
                Icons.delete_outline_rounded,
                size: 22,
                color: Star.error,
              ),
            )
          : null,
      footer: FilledButton(
        key: const Key('target-simpan'),
        onPressed: _save,
        child: const Text('Simpan target'),
      ),
      children: [
        const SizedBox(height: 4),
        TextField(
          key: const Key('target-nama'),
          controller: _name,
          maxLength: 30,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Menabung untuk apa?',
            hintText: 'mis. sepeda, laptop, mudik',
            counterText: '',
          ),
        ),
        const SizedBox(height: 14),
        _MoneyField(
          field: const Key('target-jumlah'),
          c: _target,
          label: 'Jumlah target',
          error: _error,
          help: v <= 0
              ? null
              : left > 0
              ? 'Kurang ${rp(left)} dari isi celengan sekarang.'
              : 'Isi celengan sudah cukup untuk target ini.',
          onChanged: () => setState(() => _error = null),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final (t, n) in const [
              ('500 rb', 500000),
              ('1 jt', 1000000),
              ('3 jt', 3000000),
              ('5 jt', 5000000),
            ])
              _chip(
                t,
                () => setState(() {
                  _error = null;
                  _target.text = ThousandsSeparatorInputFormatter.format('$n');
                }),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: NavRow(
                key: const Key('target-tanggal'),
                icon: Icons.event_rounded,
                title: 'Terkumpul sebelum',
                subtitle: need == null
                    ? _due == null
                          ? 'Boleh dikosongkan'
                          : null
                    : 'Sekitar ${rp(need)} per minggu',
                value: _due == null ? 'Pilih' : dateId(_due!),
                last: true,
                onTap: _pick,
              ),
            ),
            if (_due != null)
              IconButton(
                tooltip: 'Kosongkan tanggal',
                onPressed: () => setState(() => _due = null),
                icon: const Icon(Icons.close_rounded, size: 20),
              ),
          ],
        ),
      ],
    );
  }
}

// ------------------------------------------------------------------- ambil
Future<void> showWithdrawSheet(BuildContext context, {bool all = false}) {
  iosTapBuzz();
  return showSvSheet<void>(context, (_) => _WithdrawSheet(context, all));
}

class _WithdrawSheet extends StatefulWidget {
  final BuildContext host;
  final bool all;
  const _WithdrawSheet(this.host, this.all);
  @override
  State<_WithdrawSheet> createState() => _WithdrawSheetState();
}

class _WithdrawSheetState extends State<_WithdrawSheet> {
  late final _amount = TextEditingController(
    text: widget.all
        ? ThousandsSeparatorInputFormatter.format('${AppState.I.savingTotal}')
        : '',
  );
  late final _note = TextEditingController(
    text: widget.all ? AppState.I.goal.name : '',
  );
  bool _cash = false, _busy = false;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final st = AppState.I, v = _num(_amount);
    if (v <= 0 || v > st.savingTotal) {
      setState(
        () => _error = v <= 0
            ? 'Isi nominalnya dulu.'
            : 'Isi celengan hanya ${rp(st.savingTotal)}.',
      );
      return;
    }
    if (_busy) return;
    _busy = true;
    final old = st.goal;
    final e = await st.withdrawSaving(
      v,
      toCash: _cash,
      note: _note.text.trim(),
    );
    // Target yang uangnya sudah dibelanjakan selesai: siap untuk yang baru.
    if (e != null && e.done) await st.setGoal(const SavingGoal());
    if (!mounted) return;
    Navigator.pop(context);
    if (e == null || !widget.host.mounted) return;
    svToast(
      widget.host,
      e.done
          ? '${old.label} terwujud. Selamat!'
          : _cash
          ? '${rp(v)} masuk lagi ke uang pegangan'
          : '${rp(v)} diambil dari celengan',
      action: SnackBarAction(
        label: 'Urungkan',
        onPressed: () async {
          if (await st.deleteSaving(e.id) && e.done) await st.setGoal(old);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final st = AppState.I, v = _num(_amount);
    final m = st.moneyNow;
    return SheetFrame(
      title: 'Ambil dari celengan',
      subtitle: 'Isinya ${rp(st.savingTotal)}.',
      footer: FilledButton(
        key: const Key('ambil-simpan'),
        onPressed: _save,
        child: const Text('Ambil'),
      ),
      children: [
        Segments<bool>(
          items: const [
            (false, 'Langsung dipakai'),
            (true, 'Masuk uang pegangan'),
          ],
          value: _cash,
          onPick: (x) => setState(() => _cash = x),
        ),
        const SizedBox(height: 8),
        SegmentReveal(
          child: KeyedSubtree(
            key: ValueKey<bool>(_cash),
            child: MoneyNote(
              _cash
                  ? 'Uangnya kembali ke saldo utama di halaman Uang: ${rp(m.onHand)}${v > 0 && v <= st.savingTotal ? ' jadi ${rp(m.onHand + v)}' : ''}.'
                  : 'Uangnya langsung habis dipakai. Saldo dan budget di halaman Uang tidak berubah.',
            ),
          ),
        ),
        const SizedBox(height: 14),
        _MoneyField(
          field: const Key('ambil-jumlah'),
          c: _amount,
          label: 'Jumlah',
          error: _error,
          onChanged: () => setState(() => _error = null),
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: _chip(
            'Ambil semua',
            () => setState(() {
              _error = null;
              _amount.text = ThousandsSeparatorInputFormatter.format(
                '${st.savingTotal}',
              );
            }),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _note,
          maxLength: 40,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: _cash ? 'Catatan (boleh kosong)' : 'Dipakai untuk',
            counterText: '',
          ),
        ),
      ],
    );
  }
}
