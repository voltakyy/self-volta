// Rincian uang satu tanggal, plus catatan makan hari itu (paket, menu lain,
// booster) yang berbagi data dengan halaman Makan.

import 'package:flutter/material.dart';

import '../data.dart';
import '../store.dart';
import '../theme.dart';
import '../ui_kit.dart';
import '../widgets.dart';
import 'money_sheets.dart';

/// Baris transaksi: ketuk = ubah, geser kiri = hapus.
class TxnRow extends StatelessWidget {
  final Txn t;
  const TxnRow(this.t, {super.key});

  @override
  Widget build(BuildContext context) {
    final sign = t.isIncome ? '+' : '−';
    return Dismissible(
      key: ValueKey('txn-${t.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        color: Star.error,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
      ),
      onDismissed: (_) => deleteTxnWithUndo(context, t),
      child: InkWell(
        onTap: () => showMoneyEntry(context, edit: t),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          child: Row(
            children: [
              Icon(
                moneyCatIcon(t.kat),
                size: 20,
                color: t.isIncome ? Star.star : Star.mut,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.ket.isEmpty ? moneyCatLabel(t.kat) : t.ket,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: sv(14.5, w: FontWeight.w600, h: 1.3),
                    ),
                    if (t.ket != moneyCatLabel(t.kat))
                      Text(
                        moneyCatLabel(t.kat),
                        style: sv(12.5, c: Star.mut, h: 1.3),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '$sign${rp(t.jml)}',
                style: sv(
                  14.5,
                  w: FontWeight.w800,
                  c: t.isIncome ? Star.star : Star.ink,
                  tab: true,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

void showMoneyDay(BuildContext context, int day) {
  iosTapBuzz();
  showSvSheet<void>(context, (_) => _DaySheet(day: day));
}

class _DaySheet extends StatefulWidget {
  final int day;
  const _DaySheet({required this.day});

  @override
  State<_DaySheet> createState() => _DaySheetState();
}

class _DaySheetState extends State<_DaySheet> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AppState.I,
    builder: (context, _) {
      final st = AppState.I;
      final day = widget.day;
      final date = DateTime(st.calYear, st.calMonth, day);
      final now = DateTime.now();
      final future = date.isAfter(DateTime(now.year, now.month, now.day));
      final inc = st.txnInByDay(day), out = st.txnByDay(day);
      final list = st.txnsSel.where((t) => t.hari == day).toList();
      return SheetFrame(
        title: '${HARI_ID[date.weekday]}, $day ${BULAN_ID[date.month]}',
        subtitle: list.isEmpty
            ? 'Belum ada catatan uang.'
            : [
                if (out > 0) 'Keluar ${rp(out)}',
                if (inc > 0) 'Masuk ${rp(inc)}',
              ].join(', '),
        footer: future
            ? null
            : FilledButton.icon(
                key: const Key('hari-catat'),
                onPressed: () => showMoneyEntry(context, date: date),
                icon: const Icon(Icons.add_rounded, size: 20),
                label: Text('Catat di tanggal $day'),
              ),
        children: [
          if (list.isNotEmpty)
            Panel(
              color: Star.fill,
              border: false,
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Column(children: [for (final t in list) TxnRow(t)]),
            ),
          const SizedBox(height: 6),
          _meals(st, day),
        ],
      );
    },
  );

  Widget _meals(AppState st, int day) {
    final free = day == 31;
    final k = free ? null : URUTAN[(day - 1) ~/ 2];
    final notes = st.notesByDay(day);
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        key: const Key('hari-makan'),
        tilePadding: EdgeInsets.zero,
        iconColor: Star.mut,
        collapsedIconColor: Star.mut,
        title: Text('Makan hari itu', style: sv(15, w: FontWeight.w800)),
        subtitle: Text(
          free
              ? 'Tanggal 31 bebas, di luar paket'
              : POLA[k]!.t
                    .replaceAll(' (otot)', '')
                    .replaceFirst(RegExp(r'^.*\|\s*'), ''),
          style: sv(12.5, c: Star.mut, h: 1.4),
        ),
        children: [
          if (!free)
            Row(
              children: [
                for (final (i, label) in const [
                  (1, 'Pagi'),
                  (2, 'Siang'),
                  (3, 'Malam'),
                ]) ...[
                  if (i > 1) const SizedBox(width: 8),
                  Expanded(
                    child: FilterChip(
                      label: SizedBox(
                        width: double.infinity,
                        child: Text(label, textAlign: TextAlign.center),
                      ),
                      selected: st.eaten['e$day-$i'] == true,
                      showCheckmark: false,
                      onSelected: (_) {
                        iosTapBuzz();
                        st.toggleEat('e$day-$i');
                      },
                      selectedColor: Star.ink,
                      backgroundColor: Star.fill,
                      side: BorderSide.none,
                      labelStyle: sv(
                        13.5,
                        w: FontWeight.w700,
                        c: st.eaten['e$day-$i'] == true
                            ? Colors.white
                            : Star.ink,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          const SizedBox(height: 6),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: st.hasBoosterDay(day),
            onChanged: (_) => st.toggleBoosterDay(day),
            title: Text('Booster', style: sv(14.5, w: FontWeight.w700)),
            subtitle: Text(
              'Tercatat Rp10.900 sebagai belanja makan',
              style: sv(12.5, c: Star.mut),
            ),
          ),
          TextField(
            controller: _note,
            textCapitalization: TextCapitalization.sentences,
            onSubmitted: (_) => _addNote(day),
            decoration: InputDecoration(
              hintText: 'Menu lain, mis. sate 5 tusuk',
              suffixIcon: IconButton(
                tooltip: 'Tambah menu',
                onPressed: () => _addNote(day),
                icon: const Icon(Icons.add_rounded, color: Star.star),
              ),
            ),
          ),
          for (final n in notes)
            Row(
              children: [
                Expanded(child: Text(n.text, style: sv(14, h: 1.4))),
                IconButton(
                  tooltip: 'Hapus ${n.text}',
                  onPressed: () => st.delNote(n.id),
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: Star.faint,
                  ),
                ),
              ],
            ),
          const SizedBox(height: 6),
        ],
      ),
    );
  }

  void _addNote(int day) {
    AppState.I.addNote(day, _note.text);
    _note.clear();
  }
}
