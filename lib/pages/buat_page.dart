import 'package:flutter/material.dart';

import '../data.dart';
import '../store.dart';
import '../theme.dart';
import '../ui_kit.dart';
import '../widgets.dart';

class BuatPage extends StatefulWidget {
  final bool openDetail;
  const BuatPage({super.key, this.openDetail = false});
  @override
  State<BuatPage> createState() => _BuatPageState();
}

class _BuatPageState extends State<BuatPage> {
  final name = TextEditingController();
  final note = TextEditingController();
  final sel = <String>{};

  static String _title(String raw) {
    final i = raw.indexOf('|');
    final t = i < 0 ? raw : raw.substring(i + 1);
    return t.replaceAll(RegExp(r'\s*\(.*?\)\s*$'), '').trim();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppState.I,
      builder: (_, _) {
        final st = AppState.I;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
          children: [
            const PageHead(
              'Kombinasi paket',
              subtitle: 'Gabungkan beberapa paket, masing-masing untuk 2 hari.',
            ),
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final k in POLA.keys)
                    InkWell(
                      onTap: () => setState(() {
                        iosTapBuzz();
                        if (!sel.remove(k)) sel.add(k);
                      }),
                      child: Semantics(
                        checked: sel.contains(k),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Row(
                            children: [
                              Icon(
                                sel.contains(k)
                                    ? Icons.check_circle_rounded
                                    : Icons.circle_outlined,
                                size: 24,
                                color: sel.contains(k)
                                    ? Star.star
                                    : Star.faint,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _title(POLA[k]!.t),
                                      style: sv(14.5, w: FontWeight.w700),
                                    ),
                                    Text(
                                      'Paket $k, ${rp(POLA[k]!.b)} sehari',
                                      style: sv(12.5, c: Star.mut, h: 1.4),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  const Divider(height: 24),
                  Text(
                    sel.isEmpty
                        ? 'Belum ada paket dipilih'
                        : '${sel.length * 2} hari, sekitar ${rp(st.comboCost(sel.toList()))}',
                    style: sv(15, w: FontWeight.w800, tab: true),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: name,
                    decoration: const InputDecoration(
                      labelText: 'Nama kombinasi',
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 16,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: note,
                    decoration: const InputDecoration(
                      labelText: 'Catatan',
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 16,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: () async {
                      final polas = sel.toList();
                      if (polas.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Pilih minimal satu paket'),
                          ),
                        );
                        return;
                      }
                      final rawName = name.text.trim();
                      final n = rawName.isEmpty
                          ? 'Kombinasi ${st.combos.length + 1}'
                          : (rawName.length > 40
                                ? rawName.substring(0, 40)
                                : rawName);
                      final rawNote = note.text.trim();
                      final cleanNote = rawNote.length > 100
                          ? rawNote.substring(0, 100)
                          : rawNote;

                      final messenger = ScaffoldMessenger.of(context);
                      await st.saveCombo(n, polas, cleanNote);
                      name.clear();
                      note.clear();
                      sel.clear();
                      if (!mounted) return;
                      setState(() {});
                      messenger.showSnackBar(
                        const SnackBar(
                          content: Text('Kombinasi tersimpan'),
                        ),
                      );
                    },
                    icon: const Icon(Icons.save_rounded),
                    label: const Text('Simpan kombinasi'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const SectionTitle('Tersimpan'),
            const SizedBox(height: 6),
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (st.combos.isEmpty)
                    const EmptyHint('Belum ada kombinasi')
                  else
                    for (final c in st.combos)
                      RowItem(
                        AppIcon(Icons.soup_kitchen_rounded, kolor(), size: 32),
                        c.name,
                        'Paket ${c.polas.join(', ')} untuk ${c.polas.length * 2} hari',
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextButton(
                              onPressed: () => showComboSheet(context, c),
                              child: const Text('Buka'),
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 20,
                              ),
                              onPressed: () {
                                showDialog(
                                  context: context,
                                  builder: (_) => AlertDialog(
                                    title: const Text('Hapus?'),
                                    content: Text(
                                      'Hapus kombinasi "${c.name}"?',
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () => Navigator.pop(context),
                                        child: const Text('Batal'),
                                      ),
                                      TextButton(
                                        onPressed: () {
                                          AppState.I.delCombo(c.id);
                                          Navigator.pop(context);
                                        },
                                        child: const Text('Hapus'),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                  if (widget.openDetail) const SizedBox.shrink(),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Color kolor() => Themes.buat.acc;
}

void showComboSheet(BuildContext context, Combo c) {
  final st = AppState.I;
  final total = st.comboCost(c.polas);
  final hari = c.polas.length * 2;
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Star.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Star.overlay,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(c.name, style: AppText.cardTitle.copyWith(fontSize: 18)),
                Text(
                  'Paket ${c.polas.join(', ')} untuk $hari hari, ${rp(total)}',
                  style: AppText.secondary.copyWith(fontSize: 13),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: Neu.well(r: 12),
                  child: Text(
                    c.note.isEmpty ? '-' : c.note,
                    style: AppText.body.copyWith(fontSize: 13),
                  ),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: () {
                    AppState.I.addTxn("Belanja ${c.name}", total, kat: "sayur");
                    Navigator.pop(context);
                  },
                  child: const Text('Catat sebagai belanja'),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
