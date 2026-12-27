// TIPS — aturan masak singkat untuk dapur kos (magic com + panci listrik).

import 'package:flutter/material.dart';

import '../theme.dart';
import '../ui_kit.dart';

class TipsPage extends StatelessWidget {
  const TipsPage({super.key});

  static const _groups = <(String, List<(IconData, String)>)>[
    (
      'Saat memasak',
      [
        (Icons.content_cut_rounded, 'Potong tipis supaya cepat empuk.'),
        (
          Icons.rice_bowl_rounded,
          'Magic com: masak nasi sambil mengukus telur, tempe, atau ikan di atasnya. Sekali jalan, hemat listrik.',
        ),
        (
          Icons.soup_kitchen_rounded,
          'Panci listrik: didihkan air dulu, baru masukkan bahan. Garam paling akhir.',
        ),
        (
          Icons.do_not_disturb_on_outlined,
          'Tanpa cabai, santan, gorengan, dan mie instan.',
        ),
      ],
    ),
    (
      'Saat makan',
      [
        (
          Icons.schedule_rounded,
          'Tiga kali makan porsi sedang, ditambah camilan jam 10 dan 15.',
        ),
        (
          Icons.eco_rounded,
          'Menu harian baru memberi sekitar 5 g serat. Tambah pepaya, pisang, atau semangkuk sayur supaya mendekati 25 sampai 30 g.',
        ),
        (
          Icons.bedtime_rounded,
          'Beri jeda 2 sampai 3 jam antara makan malam dan tidur.',
        ),
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) => ListView(
    physics: const BouncingScrollPhysics(),
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
    children: [
      const PageHead(
        'Tips masak',
        subtitle: 'Cukup pisau, magic com, dan panci listrik.',
      ),
      for (final (title, items) in _groups) ...[
        SectionTitle(title),
        const SizedBox(height: 6),
        Panel(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            children: [
              for (final (icon, text) in items)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 11, 16, 11),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(icon, size: 20, color: Star.star),
                      const SizedBox(width: 14),
                      Expanded(child: Text(text, style: sv(14.5, h: 1.45))),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 18),
      ],
    ],
  );
}
