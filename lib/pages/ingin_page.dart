// TABUNGAN PIANO — satu target, setoran sekali ketuk, riwayat. Tiap setoran
// juga tercatat di halaman Uang sebagai tabungan (AppState.depositPiano).

import 'package:flutter/material.dart';

import '../data.dart';
import '../store.dart';
import '../theme.dart';
import '../ui_kit.dart';
import '../widgets.dart';
import 'money_sheets.dart';

class InginPage extends StatelessWidget {
  const InginPage({super.key});

  static const _amounts = [75000, 90000, 100000, 120000];

  Future<void> _deposit(BuildContext context, int v) async {
    final st = AppState.I;
    await st.depositPiano(v);
    st.claimXp('tabung', 20);
    triumphBuzz();
    if (!context.mounted) return;
    final dep = st.piano.last;
    svToast(
      context,
      '${rp(v)} masuk tabungan',
      action: SnackBarAction(
        label: 'Urungkan',
        onPressed: () => st.delSaving(dep.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AppState.I,
    builder: (context, _) {
      final st = AppState.I;
      final got = st.pianoTotal;
      final left = (PIANO_TARGET - got).clamp(0, PIANO_TARGET);
      // Yang disarankan: nominal terbesar yang masih menyisakan budget
      // belanja bulan ini di uang pegangan.
      final m = st.moneyNow;
      final spare = m.onHand - (m.budgetLeft > 0 ? m.budgetLeft : 0);
      final fits = _amounts.where((v) => v <= spare).toList();
      final best = fits.isEmpty ? null : fits.last;
      return ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
        children: [
          PageHead(
            'Tabungan piano',
            subtitle: 'Target ${rp(PIANO_TARGET)}',
          ),
          HillPanel(
            horizon: .66,
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    rp(got),
                    style: sv(
                      38,
                      w: FontWeight.w800,
                      c: Colors.white,
                      ls: -1.6,
                      h: 1.15,
                      tab: true,
                    ),
                  ),
                ),
                Text(
                  left == 0
                      ? 'Target tercapai. Waktunya beli pianonya.'
                      : 'Kurang ${rp(left)} lagi',
                  style: sv(14.5, c: const Color(0xE6FFFFFF)),
                ),
                const SizedBox(height: 26),
                _Keys(got / PIANO_TARGET),
              ],
            ),
          ),
          if (left > 0) ...[
            const SizedBox(height: 18),
            SectionTitle(
              'Setor sekarang',
              note: best == null
                  ? 'Uang bebas bulan ini belum cukup Rp75.000'
                  : 'Uang bebas di luar budget belanja: ${rp(spare)}',
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < _amounts.length; i += 2)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    for (var j = i; j < i + 2; j++) ...[
                      if (j > i) const SizedBox(width: 8),
                      Expanded(
                        child: Panel(
                          key: Key('setor-${_amounts[j]}'),
                          radius: 18,
                          color: _amounts[j] == best ? Star.ink : Star.surface,
                          border: _amounts[j] != best,
                          padding: const EdgeInsets.all(14),
                          onTap: () => _deposit(context, _amounts[j]),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              FittedBox(
                                child: Text(
                                  rp(_amounts[j]),
                                  style: sv(
                                    18,
                                    w: FontWeight.w800,
                                    c: _amounts[j] == best
                                        ? Colors.white
                                        : Star.ink,
                                    tab: true,
                                  ),
                                ),
                              ),
                              Text(
                                '${(left / _amounts[j]).ceil()} kali lagi',
                                style: sv(
                                  13,
                                  c: _amounts[j] == best
                                      ? const Color(0xCCFFFFFF)
                                      : Star.mut,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            OutlinedButton(
              onPressed: () => showMoneyEntry(context, kind: MoneyKind.tabung),
              child: const Text('Nominal lain'),
            ),
          ],
          const SizedBox(height: 18),
          const SectionTitle('Riwayat setoran'),
          const SizedBox(height: 4),
          if (st.piano.isEmpty)
            Panel(
              child: Text(
                'Belum ada setoran. Rp75.000 sudah cukup untuk memulai.',
                style: sv(14, c: Star.mut, h: 1.45),
              ),
            )
          else
            Panel(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final d in st.piano.reversed)
                    NavRow(
                      title: rp(d.amt),
                      subtitle: _date(d.date),
                      last: d.id == st.piano.first.id,
                      trailing: IconButton(
                        tooltip: 'Hapus setoran',
                        onPressed: () => st.delSaving(d.id),
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 20,
                          color: Star.faint,
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      );
    },
  );

  static String _date(String raw) {
    final p = raw.split(' ').first.split('-').map(int.tryParse).toList();
    if (p.length != 3 || p.any((e) => e == null)) return raw;
    if (p[1]! < 1 || p[1]! > 12) return raw;
    return '${p[0]} ${BULAN_ID[p[1]!]} ${p[2]}';
  }
}

/// Progres berbentuk tuts piano: 14 tuts putih terisi seiring tabungan.
class _Keys extends StatelessWidget {
  final double value;
  const _Keys(this.value);

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 84,
    width: double.infinity,
    child: CustomPaint(painter: _KeysPainter(value.clamp(0.0, 1.0))),
  );
}

class _KeysPainter extends CustomPainter {
  final double v;
  const _KeysPainter(this.v);

  @override
  void paint(Canvas canvas, Size s) {
    const n = 14;
    final w = s.width / n;
    for (var i = 0; i < n; i++) {
      final fill = (v * n - i).clamp(0.0, 1.0);
      final r = RRect.fromRectAndCorners(
        Rect.fromLTWH(i * w + 1, 0, w - 2, s.height),
        bottomLeft: const Radius.circular(5),
        bottomRight: const Radius.circular(5),
      );
      canvas.drawRRect(r, Paint()..color = const Color(0x59FFFFFF));
      if (fill > 0) {
        canvas.save();
        canvas.clipRRect(r);
        canvas.drawRect(
          Rect.fromLTWH(i * w, 0, w * fill, s.height),
          Paint()..color = Colors.white,
        );
        canvas.restore();
      }
    }
    // Tuts hitam mengikuti pola oktaf C-B.
    for (var i = 0; i < n - 1; i++) {
      if (const {2, 6}.contains(i % 7)) continue;
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH((i + 1) * w - w * .3, 0, w * .6, s.height * .58),
          bottomLeft: const Radius.circular(3),
          bottomRight: const Radius.circular(3),
        ),
        Paint()..color = const Color(0xFF14223F),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _KeysPainter old) => old.v != v;
}
