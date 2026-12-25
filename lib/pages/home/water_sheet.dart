// Pop-up catat air minum. Tidak ada halaman tersendiri untuk air: wadah di
// Beranda menampilkan jumlahnya, lembar ini hanya untuk menambah/mengoreksi.

import 'package:flutter/material.dart';

import '../../store.dart';
import '../../theme.dart';
import '../../ui_kit.dart';
import '../../widgets.dart';

String litres(int ml) => (ml / 1000)
    .toStringAsFixed(ml % 100 == 0 ? 1 : 2)
    .replaceAll('.', ',');

Future<void> showWaterSheet(BuildContext context) {
  iosTapBuzz();
  return showSvSheet<void>(context, (_) => const _WaterSheet());
}

class _WaterSheet extends StatefulWidget {
  const _WaterSheet();
  @override
  State<_WaterSheet> createState() => _WaterSheetState();
}

class _WaterSheetState extends State<_WaterSheet> {
  int? _before;

  Future<void> _change(int delta) async {
    final st = AppState.I;
    final before = st.waterMlToday;
    final after = await st.addWaterMlToday(delta);
    if (!mounted) return;
    if (before < st.dailyWaterMl && after >= st.dailyWaterMl) triumphBuzz();
    setState(() => _before = before);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AppState.I,
    builder: (context, _) {
      final st = AppState.I;
      final ml = st.waterMlToday, target = st.dailyWaterMl;
      final left = target - ml;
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
                    onTap: () => _change(ml),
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
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextButton(
                  onPressed: ml == 0 ? null : () => _change(-250),
                  child: const FittedBox(child: Text('Kurangi 250 ml')),
                ),
              ),
              Expanded(
                child: TextButton(
                  onPressed: _before == null
                      ? null
                      : () async {
                          iosTapBuzz();
                          await st.setWaterMlToday(_before!);
                          if (mounted) setState(() => _before = null);
                        },
                  child: const FittedBox(child: Text('Urungkan')),
                ),
              ),
            ],
          ),
        ],
      );
    },
  );
}
