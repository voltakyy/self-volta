# Rilis 1.5.1+45: Tabungan celengan babi dan banner sendiri

Dibangun di atas 1.5.0, jadi tetap butuh Shorebird RELEASE baru, bukan patch.

## Baru

- **Tabungan** menggantikan Tabungan Piano. Celengan babi terisi koin sesuai
  persentase; nama, jumlah, dan tanggal target bebas diatur.
- **Ambil dari celengan**: langsung dipakai (tidak menyentuh budget belanja)
  atau kembali jadi uang pegangan.
- **Banner** di Profil diganti dari galeri dengan pemotong seukuran banner, dan
  dipakai juga di Tabungan. Ikut tersimpan di file cadangan.

## Data lama

Setoran piano tetap ada, dengan target Rp1.500.000 yang kini bisa diubah.

## Logika yang diperbaiki

- Menggabungkan cadangan tidak lagi memutus kaitan setoran dengan catatan uang.
- Mengubah tanggal catatan tabungan ikut mengubah riwayat celengan.
- Setoran yang uangnya sudah diambil tidak bisa dihapus lebih dulu, supaya isi
  celengan tidak minus.
- Setoran bisa dicatat dengan tanggal lampau.
