// PANDUAN — jawaban singkat per topik. Isinya mengikuti fitur yang ada;
// perbarui di sini setiap kali alur berubah.

import 'package:flutter/material.dart';

import '../theme.dart';
import '../ui_kit.dart';
import '../widgets.dart';

class PanduanPage extends StatelessWidget {
  final ValueChanged<String>? onNavigate;
  const PanduanPage({super.key, this.onNavigate});

  static const _topics = <
    ({
      IconData icon,
      String title,
      String page,
      String open,
      List<(String, String)> items,
    })
  >[
    (
      icon: Icons.home_rounded,
      title: 'Beranda',
      page: 'home',
      open: 'Buka Beranda',
      items: [
        (
          'Mencatat air minum',
          'Ketuk petak Air minum, lalu pilih gelas atau botol. Salah tekan? Ada tombol Urungkan di sana.',
        ),
        (
          'Mengatur suara adzan',
          'Ketuk lonceng di kartu waktu sholat. Ada dua nada: saat waktu sholat masuk, dan 10 menit sebelumnya. Keduanya bisa diganti dengan file audio sendiri.',
        ),
        (
          'Kartu sholat dan cuaca',
          'Ketuk panah atau geser kartunya untuk melihat jadwal lengkap dan perkiraan per jam.',
        ),
      ],
    ),
    (
      icon: Icons.event_note_rounded,
      title: 'Jadwal Harian',
      page: 'jadwal',
      open: 'Buka Jadwal Harian',
      items: [
        (
          'Menambah tugas',
          'Tombol + di kanan bawah. Tugas yang diberi jam muncul di garis waktu, yang tidak masuk ke Kapan saja.',
        ),
        (
          'Mengubah atau menghapus',
          'Ketuk tugas untuk mengubah. Geser ke kiri untuk menghapus.',
        ),
        (
          'Alarm yang membangunkan layar',
          'Saat mengisi tugas, nyalakan Alarm layar penuh. Pastikan izin alarm sudah diberikan di setelan notifikasi.',
        ),
      ],
    ),
    (
      icon: Icons.fitness_center_rounded,
      title: 'Latihan',
      page: 'workout',
      open: 'Buka Latihan',
      items: [
        (
          'Program tiga hari',
          'Hari latihan pertama Tarik rapat + Dorong, kedua Tarik lebar + Kaki, ketiga Full body. Ganti harinya lewat lonceng di halaman Latihan.',
        ),
        (
          'Selama sesi berjalan',
          'Tekan Selesai set ini, jeda dihitung otomatis. Jeda bisa ditambah, dikurangi, atau dilewati.',
        ),
        (
          'Choice Plan',
          'Pilih titik mulai, lalu ubah gerakan, set, dan jedanya. Kalau memilih durasi, isi rencana ikut disesuaikan. Batasnya 3 set per gerakan.',
        ),
        (
          'Kapan dapat XP',
          'Kalau minimal separuh set selesai, sekali sehari untuk tiap jenis sesi.',
        ),
      ],
    ),
    (
      icon: Icons.savings_rounded,
      title: 'Uang',
      page: 'keuangan',
      open: 'Buka Uang',
      items: [
        (
          'Dari mana jatah harian',
          'Sisa budget saat hari dimulai dibagi jumlah hari yang tersisa. Kalau hari ini hemat, jatah besok naik.',
        ),
        (
          'Budget dan pegangan',
          'Budget adalah batas belanja. Pegangan adalah uang yang benar-benar masih ada, termasuk pemasukan tambahan.',
        ),
        (
          'Menabung',
          'Setoran tabungan mengurangi pegangan, tetapi tidak dihitung sebagai belanja.',
        ),
        (
          'Memperbaiki catatan',
          'Ketuk catatan untuk mengubah nominal, kategori, atau tanggalnya.',
        ),
      ],
    ),
    (
      icon: Icons.soup_kitchen_rounded,
      title: 'Makan',
      page: 'planning',
      open: 'Buka Makan',
      items: [
        (
          'Menu mingguan',
          'Senin paket A sampai Minggu paket G. Pilih hari lain untuk melihat resepnya lebih awal.',
        ),
        (
          'Masak 15 menit',
          'Kukus telur atau tempe di atas nasi saat magic com menyala, sambil merebus sayur di panci listrik.',
        ),
        (
          'Listrik kos sering turun',
          'Jangan menyalakan panci listrik bersamaan dengan setrika. Pakai daya rendah, sekitar 300 watt.',
        ),
        (
          'Bahan tanpa kulkas',
          'Taruh telur di tempat berangin dan jangan dicuci dulu. Berdirikan sayur dalam wadah berisi 2 cm air.',
        ),
      ],
    ),
    (
      icon: Icons.person_rounded,
      title: 'Profil dan data',
      page: 'profile',
      open: 'Buka Profil',
      items: [
        (
          'Mengganti foto',
          'Ketuk foto di Profil, pilih dari galeri, lalu geser dan cubit untuk mengatur posisinya.',
        ),
        (
          'Mengganti banner',
          'Ketuk banner di Profil, pilih foto dari galeri, lalu atur potongannya. Halaman Tabungan memakai banner yang sama.',
        ),
        (
          'BMI dan kebutuhan makan',
          'Ada di Profil, menu Kesehatan. Perbarui berat dan tinggi supaya hitungannya ikut benar.',
        ),
        (
          'Pindah HP',
          'Pilih Cadangkan data di HP lama, pindahkan filenya, lalu Pulihkan data di HP baru.',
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
        'Panduan',
        subtitle: 'Pilih bagian yang ingin kamu pahami.',
      ),
      Panel(
        padding: EdgeInsets.zero,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: Column(
            children: [
              for (var i = 0; i < _topics.length; i++) ...[
                if (i > 0) const Divider(height: 1, indent: 16),
                ExpansionTile(
                  key: Key('panduan-${_topics[i].page}'),
                  leading: Icon(_topics[i].icon, size: 22, color: Star.ink),
                  tilePadding: const EdgeInsets.symmetric(horizontal: 16),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  iconColor: Star.mut,
                  collapsedIconColor: Star.mut,
                  expandedCrossAxisAlignment: CrossAxisAlignment.start,
                  title: Text(
                    _topics[i].title,
                    style: sv(16, w: FontWeight.w800, ls: -.2),
                  ),
                  children: [
                    for (final (q, a) in _topics[i].items)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(q, style: sv(14.5, w: FontWeight.w700)),
                            const SizedBox(height: 2),
                            Text(a, style: sv(14, c: Star.mut, h: 1.5)),
                          ],
                        ),
                      ),
                    if (onNavigate != null)
                      TextButton(
                        onPressed: () {
                          iosTapBuzz();
                          onNavigate!(_topics[i].page);
                        },
                        style: TextButton.styleFrom(padding: EdgeInsets.zero),
                        child: Text(_topics[i].open),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    ],
  );
}
