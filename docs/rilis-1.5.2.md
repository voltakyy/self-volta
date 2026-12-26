# Rilis 1.5.2+46: Tur interaktif dan celengan yang hidup

## Baru

- **Tur interaktif** di sembilan halaman (lib/tour/). Pengguna baru ditawari di
  pembukaan pertama; halaman lain dijelaskan saat pertama kali dibuka. Lewati
  mematikan semuanya, Panduan bisa memutarnya lagi.
- **Celengan babi**: bernapas, berkedip, menoleh ke koin, melompat saat diisi,
  dan bergoyang saat diketuk. Gerak santai berhenti setelah 14 detik.
- **Uang pegangan** tampil sebagai panel di Tabungan, lengkap dengan hitungannya.
  Pop-up menabung dan mengambil menjelaskan perpindahan saldonya dengan teks merah.

## Logika yang diperbaiki

- Pesan dengan tombol Urungkan menetap sampai ditutup (bawaan Flutter baru).
  Kini hilang setelah 3 detik, juga di dalam lembar.
- Menabung melebihi uang pegangan kini ditanyakan dulu, dengan pilihan mencatat
  pemasukan.
