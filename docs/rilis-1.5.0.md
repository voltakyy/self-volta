# Rilis 1.5.0+44: Desain ulang, dua nada sholat, dan perbaikan logika

| Item | Nilai |
| --- | --- |
| versionName / versionCode | `1.5.0` / `44` |
| Jenis rilis | **Shorebird RELEASE baru** (kode Kotlin berubah), bukan patch |

## Baru

- **Nada sholat**: lonceng di kartu sholat membuka dua pilihan, *Waktu sholat* dan
  *10 menit sebelum*. Keduanya bisa dimatikan, diganti nada bawaan, atau memakai
  file audio sendiri. Adzan bawaan tidak tersedia untuk *10 menit sebelum*.
- **Pilar Harian** baru, Pulau Menyala: lima benda di pulau, satu ruang di
  bawahnya. Tugas, air, latihan, fokus, dan uang dicatat, diubah, dihapus, dan
  diurungkan dari Beranda. Benda menyala saat target pilarnya tercapai.
- **Hari beruntun**: tujuh lampu hari di Beranda. Lampu menyala dengan satu
  catatan apa saja; ketuk untuk kalender empat minggu dan sumber XP.
- **Latihan**: sesi hari ini di depan, rencana seminggu, contoh gerakan bergerak,
  mode sesi layar penuh dengan jeda otomatis.
- **Choice Plan**: mulai dari kelompok otot, urutkan gerakan, sesuaikan ke durasi.
- **Jadwal Harian**: gabungan To-Do dan Jadwal.
- **Uang**: grafik harian, kalender, kategori, kalkulator, ubah catatan, urungkan hapus.
- **Profil**: foto dari galeri, halaman Kesehatan dan Capaian terpisah.

## Logika yang diperbaiki

- Hari beruntun dihitung dari catatan nyata. Sebelumnya mulai dari angka 7 dan
  tidak pernah kembali ke 0, jadi angka lama bisa berubah setelah update.
- Fokus 50 menit kini memberi 25 XP, sekali sehari.
- Pengingat H-10 tidak lagi memakai suara adzan.
- Progres latihan mingguan tidak lagi hilang setiap tengah malam.
- Jatah harian dikunci sejak awal hari dan sama di Beranda dan Uang.
- Setoran tabungan piano dihitung sebagai tabungan, bukan belanja. Setoran lama
  ikut dipindahkan, jadi angka belanja bulan lalu bisa turun.
- Menghapus setoran ikut menghapus catatan uangnya, dan sebaliknya.
- Target kalori, protein, dan air memakai satu sumber di semua halaman.
- Paket menu Beranda dan Makan kini sama (Senin A sampai Minggu G).

- Menghapus catatan uang, sesi latihan, sesi fokus, atau tugas selesai kini ikut
  menghitung ulang pilar, rentetan, dan XP hari itu; Urungkan mengembalikannya.
- Dua catatan uang yang dibuat bersamaan tidak lagi berbagi id.
- Tugas harian atau mingguan yang terlewat muncul lagi di hari yang benar.
  Sebelumnya tugas harian yang bolong kemarin melompat ke besok.
- Tugas selalu punya tanggal pasti, jadi yang selesai kemarin tidak lagi
  terhitung selesai hari ini.
- Jam fokus tetap jalan saat halaman ditutup atau aplikasi dimatikan.

## Dihapus

- Halaman Air dan siklus galon. Data asupan air harian tetap tersimpan.

## Belum diuji di HP

Bunyi notifikasi saat HP terkunci, file audio sendiri, dan izin alarm perlu
dicoba di perangkat sebelum dirilis.
