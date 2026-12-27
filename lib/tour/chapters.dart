// Isi tur: satu bab per halaman. Target dicari lewat Key widgetnya; langkah
// yang targetnya sedang tidak ada di layar otomatis dilewati.

class TourStep {
  final String target, title, text;

  /// Pengguna diajak mengetuk benda yang disorot; ketukannya sungguhan.
  final bool tryIt;
  const TourStep(this.target, this.title, this.text, {this.tryIt = false});
}

const kTours = <String, List<TourStep>>{
  'home': [
    TourStep(
      'hero-bento',
      'Sholat dan cuaca',
      'Ketuk panah untuk jadwal lengkap. Lonceng mengatur nada waktu sholat dan 10 menit sebelumnya.',
    ),
    TourStep(
      'pilar-streak',
      'Hari beruntun',
      'Satu catatan apa saja menyalakan lampu hari ini. Sehari penuh kosong, hitungannya kembali ke 0.',
    ),
    TourStep(
      'tur-pulau',
      'Lima pilar harian',
      'Jadwal, air, latihan, fokus, dan uang. Tiap benda menyala saat targetnya hari ini tercapai.',
    ),
    TourStep(
      'pilar-air',
      'Buka satu ruang',
      'Ketuk Air, lalu lihat ruang di bawahnya berganti.',
      tryIt: true,
    ),
    TourStep(
      'air-minum',
      'Catat langsung',
      'Satu ketukan menambah satu gelas. Salah ketuk? Tombol Urungkan muncul selama 3 detik.',
    ),
    TourStep(
      'tur-nav',
      'Pindah halaman',
      'Latihan, Makan, dan Uang ada di sini. Menu berisi Jadwal, Fokus, Tabungan, dan lainnya.',
    ),
    TourStep(
      'tur-panduan',
      'Butuh diingatkan?',
      'Semua tur bisa diulang dari buku ini. Halaman lain dijelaskan saat pertama kali kamu buka.',
    ),
  ],
  'jadwal': [
    TourStep(
      'tur-minggu',
      'Pilih hari',
      'Ketuk tanggal untuk melihat rencananya. Lingkarannya terisi sesuai tugas yang selesai.',
    ),
    TourStep(
      'jadwal-sisa',
      'Yang tertinggal',
      'Tugas kemarin yang belum selesai dikumpulkan di sini dan bisa dipindah ke hari ini.',
    ),
    TourStep(
      'tur-garis-waktu',
      'Garis waktu',
      'Ketuk tugas untuk mengubah, ketuk lingkarannya bila selesai, geser ke kiri untuk menghapus.',
    ),
    TourStep(
      'jadwal-notif',
      'Nada pengingat',
      'Pilih nada untuk tugas dan alarm, atau pakai file audio sendiri.',
    ),
    TourStep(
      'jadwal-add',
      'Tugas baru',
      'Isi judul dan jam. Pengulangan dan alarm layar penuh bisa dinyalakan bila perlu.',
    ),
  ],
  'workout': [
    TourStep(
      'tur-minggu',
      'Hari latihan',
      'Hari berlingkar adalah jadwal latihanmu. Tandanya berubah setelah sesinya selesai.',
    ),
    TourStep(
      'tur-sesi',
      'Sesi hari ini',
      'Tekan tombolnya untuk mulai. Contoh gerakan, hitungan, dan jeda berjalan otomatis.',
    ),
    TourStep(
      'latihan-choice',
      'Susun sendiri',
      'Choice Plan untuk memilih gerakan, jumlah set, dan durasi sesukamu.',
    ),
    TourStep(
      'tur-program',
      'Program mingguan',
      'Ketuk satu program untuk melihat isinya atau memulainya di hari lain.',
    ),
    TourStep(
      'aktivitas-card',
      'Lari, jalan, sepeda',
      'Rekam jarak, durasi, dan rute dengan GPS. Hasilnya ikut menyalakan pilar Latihan.',
    ),
    TourStep(
      'workout-reminder-btn',
      'Atur pengingat',
      'Pilih hari dan jam latihan. Program di atas mengikuti hari yang kamu pilih.',
    ),
  ],
  'choice_plan': [
    TourStep(
      'tur-fokus',
      'Mulai dari bagian tubuh',
      'Pilih satu, gerakan awalnya langsung terisi. Tiap bagian menyimpan susunannya sendiri.',
    ),
    TourStep(
      'tur-durasi',
      'Sesuaikan waktu',
      'Pilih lamanya, jumlah gerakan dan set menyesuaikan. Bebas berarti kamu atur sendiri.',
    ),
    TourStep(
      'tur-gerakan',
      'Atur gerakan',
      'Ketuk untuk mengubah set dan jeda, geser ke kiri untuk menghapus, tahan untuk mengurutkan.',
    ),
    TourStep(
      'choice-mulai',
      'Mulai sesi',
      'Perkiraan waktu dan kalorinya ada di sebelah kiri.',
    ),
  ],
  'study': [
    TourStep(
      'tur-timer',
      'Sesi fokus',
      'Pilih pelajaran dan lamanya, lalu mulai. Waktunya tetap jalan walau aplikasi ditutup.',
    ),
    TourStep(
      'tur-mapel',
      'Pelajaranmu',
      'Tambahkan pelajaran dan target menit per minggu. Ketuk untuk mengubahnya.',
    ),
    TourStep(
      'tur-grafik',
      'Tujuh hari terakhir',
      'Menit belajar tiap hari. Pilar Fokus menyala mulai 50 menit.',
    ),
  ],
  'planning': [
    TourStep(
      'tur-tab',
      'Tiga bagian',
      'Menu untuk hari ini, Dapur untuk langkah masak, Belanja untuk daftar pasar.',
    ),
    TourStep(
      'tur-hari',
      'Paket tiap hari',
      'Ada tujuh paket, A sampai G. Ketuk satu hari untuk melihat menunya.',
    ),
    TourStep(
      'tur-makan',
      'Centang yang dimakan',
      'Kalori dan proteinnya ikut terhitung menuju kebutuhan harianmu.',
    ),
    TourStep(
      'tur-resep',
      'Resep hari ini',
      'Langkah singkat, timer masak, dan perkiraan biaya sehari.',
    ),
  ],
  'keuangan': [
    TourStep(
      'uang-atur',
      'Mulai dari sini',
      'Isi uang bulanan dan budget belanja. Semua angka di halaman ini mengikutinya.',
    ),
    TourStep(
      'tur-jatah',
      'Jatah hari ini',
      'Sisa budget dibagi sisa hari. Setiap belanja hari ini langsung menguranginya.',
    ),
    TourStep(
      'uang-pegangan',
      'Uang pegangan',
      'Saldo utamamu: uang bulanan dan pemasukan, dikurangi belanja dan tabungan.',
    ),
    TourStep(
      'tur-catat',
      'Catat uang',
      'Keluar untuk belanja, Masuk untuk pemasukan, Tabung untuk mengisi celengan.',
    ),
    TourStep(
      'tur-belanja',
      'Belanja per hari',
      'Pilih minggunya, lalu ketuk atau geser ke satu hari. Oranye berarti melewati garis aman.',
    ),
    TourStep(
      'uang-tabungan',
      'Celengan',
      'Ringkasan tabunganmu. Ketuk untuk menabung atau mengatur targetnya.',
    ),
  ],
  'ingin': [
    TourStep(
      'celengan',
      'Ini celenganmu',
      'Koin di perutnya naik sesuai target. Coba ketuk babinya.',
      tryIt: true,
    ),
    TourStep(
      'target-ubah',
      'Target bebas',
      'Atur nama, jumlah, dan tanggalnya. Bisa diubah kapan saja.',
    ),
    TourStep(
      'tabung-pegangan',
      'Asal uangnya',
      'Menabung mengambil dari uang pegangan, saldo utama di halaman Uang. Ketuk untuk melihat hitungannya.',
    ),
    TourStep(
      'tabung-koin',
      'Menabung cepat',
      'Satu ketukan satu setoran. Untuk jumlah lain, pakai Nominal lain di bawahnya.',
    ),
    TourStep(
      'celengan-ambil',
      'Mengambil uang',
      'Pilih langsung dipakai, atau dikembalikan ke uang pegangan.',
    ),
  ],
  'profile': [
    TourStep(
      'banner',
      'Banner',
      'Ketuk untuk memasang foto dari galeri. Halaman Tabungan memakai banner yang sama.',
    ),
    TourStep(
      'profil-foto',
      'Foto profil',
      'Ketuk untuk mengganti foto, ketuk nama di bawahnya untuk mengganti nama.',
    ),
    TourStep(
      'profil-kesehatan',
      'Kesehatan',
      'Isi berat dan tinggi badan. Target air, kalori, dan protein dihitung dari sini.',
    ),
    TourStep(
      'profil-cadangkan',
      'Cadangkan data',
      'Datamu hanya ada di HP ini. Simpan filenya sebelum ganti HP atau menghapus aplikasi.',
    ),
  ],
};
