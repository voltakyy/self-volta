// Pop-up catat air minum. Tidak ada halaman tersendiri untuk air: wadah di
// Beranda menampilkan jumlahnya, lembar ini hanya untuk menambah/mengoreksi.

import 'package:flutter/material.dart';

import '../../store.dart';
import '../../theme.dart';
import '../../ui_kit.dart';
import '../../widgets.dart';
import '../task_editor.dart' show timeLabel;
import 'pulau_lembar.dart';

String litres(int ml) =>
    (ml / 1000).toStringAsFixed(ml % 100 == 0 ? 1 : 2).replaceAll('.', ',');

Future<void> showWaterSheet(BuildContext context) {
  iosTapBuzz();
  return showSvSheet<void>(context, (_) => const _WaterSheet());
}

class _WaterSheet extends StatefulWidget {
  const _WaterSheet();
  @override
  State<_WaterSheet> createState() => _WaterSheetState();
}

class _WaterSheetState extends State<_WaterSheet> with SheetUndo {
  Future<void> _add(int ml) async {
    final st = AppState.I;
    final before = st.waterMlToday;
    final e = await st.logWater(ml);
    if (!mounted) return;
    if (e == null) {
      svToast(context, 'Sudah 6 liter, batas catatan sehari.');
      return;
    }
    if (before < st.dailyWaterMl && st.waterMlToday >= st.dailyWaterMl) {
      triumphBuzz();
    }
    offerUndo('${e.ml} ml tercatat', () => st.deleteWater(e.id));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AppState.I,
    builder: (context, _) {
      final st = AppState.I;
      final ml = st.waterMlToday, target = st.dailyWaterMl;
      final left = target - ml;
      final older = ml - st.waterToday.fold<int>(0, (a, e) => a + e.ml);
      return SheetFrame(
        title: 'Air minum hari ini',
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: litres(ml),
                  style: sv(40, w: FontWeight.w800, ls: -1.6, tab: true),
                ),
                TextSpan(
                  text: ' dari ${litres(target)} L',
                  style: sv(16, w: FontWeight.w600, c: Star.mut),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          ProgressLine(ml / target, color: Star.water, height: 10),
          const SizedBox(height: 8),
          Text(
            left > 0
                ? 'Kurang ${litres(left)} L lagi, sekitar ${(left / 250).ceil()} gelas.'
                : 'Target hari ini sudah tercapai.',
            style: sv(13, c: Star.mut),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              for (final (ml, label, icon) in const [
                (250, 'Gelas', Icons.local_cafe_rounded),
                (600, 'Botol', Icons.water_drop_rounded),
                (1000, 'Botol besar', Icons.opacity_rounded),
              ]) ...[
                if (ml != 250) const SizedBox(width: 8),
                Expanded(
                  child: Panel(
                    key: Key('water-add-$ml'),
                    color: Star.waterSoft,
                    border: false,
                    radius: 16,
                    padding: const EdgeInsets.fromLTRB(6, 14, 6, 12),
                    onTap: () => _add(ml),
                    child: Column(
                      children: [
                        Icon(icon, size: 22, color: Star.water),
                        const SizedBox(height: 8),
                        FittedBox(
                          child: Text(
                            '+$ml ml',
                            style: sv(15, w: FontWeight.w800, tab: true),
                          ),
                        ),
                        FittedBox(
                          child: Text(label, style: sv(12, c: Star.mut)),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
          undoBar(),
          const SizedBox(height: 18),
          Text('Tercatat hari ini', style: sv(15, w: FontWeight.w800)),
          if (ml == 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text('Belum ada.', style: sv(14, c: Star.mut)),
            ),
          for (final e in st.waterToday.reversed)
            RecRow(
              key: ValueKey('air-${e.id}'),
              icon: Icons.water_drop_outlined,
              title: '${e.ml} ml',
              sub: timeLabel(e.minute),
              trailing: Row(
                children: [
                  IconButton(
                    tooltip: 'Kurangi 50 ml',
                    onPressed: e.ml <= 50
                        ? null
                        : () => st.updateWater(e.id, e.ml - 50),
                    icon: const Icon(Icons.remove_rounded, size: 20),
                  ),
                  IconButton(
                    tooltip: 'Tambah 50 ml',
                    onPressed: ml >= 6000
                        ? null
                        : () => st.updateWater(e.id, e.ml + 50),
                    icon: const Icon(Icons.add_rounded, size: 20),
                  ),
                ],
              ),
              onDelete: () {
                st.deleteWater(e.id);
                offerUndo(
                  '${e.ml} ml dihapus',
                  () => st.logWater(e.ml, minute: e.minute),
                );
              },
            ),
          if (older > 0)
            RecRow(
              icon: Icons.water_drop_outlined,
              title: '$older ml',
              sub: 'dari versi sebelumnya',
              onDelete: () {
                st.setWaterMlToday(ml - older);
                offerUndo('$older ml dihapus', () => st.setWaterMlToday(ml));
              },
            ),
        ],
      );
    },
  );
}
