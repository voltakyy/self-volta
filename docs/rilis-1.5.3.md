# Rilis 1.5.3+47: Pulau 3D dan grafik yang mudah diketuk

## Benda di pulau

| Pilar | Dulu | Sekarang | Alasan |
|---|---|---|---|
| Jadwal | papan tulis | kalender meja | barisnya terisi sesuai tugas selesai |
| Air | botol | gelas bening | isinya naik tiap dicatat |
| Latihan | bendera | dumbel | bendera berarti tujuan, bukan olahraga |
| Fokus | jam weker | buku dan stopwatch | weker berarti alarm; fokus itu belajar berwaktu |
| Uang | lapak | dompet, uang, koin Rp | lapak berarti jualan |

Model dan skripnya di tool/pulau3d (Blender lewat modul Python bpy, lalu
kemas.py). Tiap benda dirender dua kali: cahaya bulan dan cahaya lampu.

## Grafik belanja

Tujuh kolom setinggi grafik menggantikan 31 batang. Deretan minggu di atasnya
tetap memberi gambaran sebulan. Seluruh kolom bisa diketuk atau digeser.

## Lainnya

- Judul tugas dengan huruf hias Unicode tampil memakai huruf aplikasi.
- Catatan tugas hanya diratakan kiri-kanan bila celahnya wajar.
