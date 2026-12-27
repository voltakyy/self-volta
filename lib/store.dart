import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'data.dart';
import 'services/activity_math.dart';
import 'services/alarm_audio.dart';
import 'services/todo_notifications.dart';
import 'workout/workout_data.dart';

class Txn {
  final int id, hari, jml;
  final String ket, kat, bln;
  Txn(this.id, this.hari, this.ket, this.jml, this.kat, {this.bln = ''});

  bool get isIncome => kat == 'masuk';

  /// Uang yang dipindah ke tabungan: mengurangi pegangan, tetapi BUKAN
  /// belanja, jadi tidak memakan budget maupun jatah harian.
  bool get isSaving => kat == 'tabungan';

  /// Diambil dari celengan dan kembali ke uang pegangan.
  bool get isWithdraw => kat == 'ambil';
  bool get isExpense => !isIncome && !isSaving && !isWithdraw;

  /// Menambah uang pegangan.
  bool get isPlus => isIncome || isWithdraw;

  Map<String, dynamic> toJson() => {
    'id': id,
    'hari': hari,
    'ket': ket,
    'jml': jml,
    'kat': kat,
    'bln': bln,
  };

  /// Setoran piano versi lama tercatat sebagai belanja 'lain'.
  static const _oldSavingNotes = {
    'Setor Tabungan Piano',
    'Dialihkan ke tabungan piano',
  };

  factory Txn.fromJson(Map<String, dynamic> j) {
    final ket = j['ket'] as String? ?? '';
    // Catatan otomatis versi lama menyebut piano.
    final name = switch (ket) {
      'Tabungan piano' ||
      'Tabungan piano dari sisa' ||
      'Setor Tabungan Piano' ||
      'Dialihkan ke tabungan piano' => 'Tabungan',
      _ => ket,
    };
    final kat = j['kat'] as String? ?? 'lain';
    return Txn(
      j['id'] as int,
      j['hari'] as int? ?? 1,
      name,
      j['jml'] as int? ?? 0,
      kat == 'lain' && _oldSavingNotes.contains(ket) ? 'tabungan' : kat,
      bln: j['bln'] as String? ?? '',
    );
  }
}

/// Kategori belanja. Kategori bahan masak lama (protein, sayur, karbo) tetap
/// terbaca dan dikelompokkan sebagai Makan.
const kMoneyCats = <(String, String)>[
  ('makan', 'Makan'),
  ('kos', 'Kos'),
  ('transport', 'Transport'),
  ('belajar', 'Belajar'),
  ('lain', 'Lainnya'),
];

String moneyCatOf(String kat) => switch (kat) {
  'makan' || 'protein' || 'sayur' || 'karbo' || 'booster' || 'bumbu' => 'makan',
  'kos' ||
  'transport' ||
  'belajar' ||
  'masuk' ||
  'tabungan' ||
  'ambil' => kat,
  _ => 'lain',
};

String moneyCatLabel(String kat) => switch (moneyCatOf(kat)) {
  'makan' => 'Makan',
  'kos' => 'Kos',
  'transport' => 'Transport',
  'belajar' => 'Belajar',
  'masuk' => 'Pemasukan',
  'tabungan' => 'Tabungan',
  'ambil' => 'Ambil tabungan',
  _ => 'Lainnya',
};

/// Ringkasan uang satu bulan. SATU-SATUNYA tempat menghitung sisa & jatah,
/// dipakai Beranda dan halaman Uang supaya angkanya tidak pernah berbeda.
class MoneyMonth {
  final int year, month, budget, income, spent, received, saved, spentToday;

  /// Tanggal acuan: hari ini untuk bulan berjalan, akhir bulan untuk bulan
  /// lalu, 0 untuk bulan yang belum datang.
  final int day;
  final bool isCurrent;
  final Map<String, int> byCategory;
  final List<int> perDay; // indeks 0 = tanggal 1

  const MoneyMonth({
    required this.year,
    required this.month,
    required this.budget,
    required this.income,
    required this.spent,
    required this.received,
    required this.saved,
    required this.spentToday,
    required this.day,
    required this.isCurrent,
    required this.byCategory,
    required this.perDay,
  });

  int get days => perDay.length;
  int get daysLeft => (days - day + 1).clamp(1, days);

  /// Budget belanja yang belum terpakai (negatif = jebol).
  int get budgetLeft => budget - spent;

  /// Uang yang masih dipegang: uang bulanan + masuk - keluar - ditabung.
  int get onHand => income + received - spent - saved;

  /// Jatah hari ini, dikunci dari sisa budget saat hari dimulai: belanja
  /// hari ini mengurangi [leftToday], bukan menggeser jatahnya.
  int get allowance {
    final open = budgetLeft + spentToday;
    return open <= 0 ? 0 : open ~/ daysLeft;
  }

  int get leftToday => allowance - spentToday;

  /// Rata-rata aman per hari kalau budget dibagi rata sebulan penuh.
  int get evenDaily => budget <= 0 ? 0 : budget ~/ days;

  double get usedFrac => budget <= 0 ? 0 : spent / budget;
  double get timeFrac => day / days;

  /// Perkiraan total belanja akhir bulan bila ritmenya tetap.
  int get projected => day <= 0 ? spent : (spent / day * days).round();

  bool get over => budgetLeft < 0;
  bool get tooFast => !over && isCurrent && usedFrac > timeFrac + .03;
}

/// Satu sesi latihan yang selesai (program, fokus, Choice Plan, peregangan).
class WorkoutLog {
  final int id;
  final String date, plan, title;
  final int sets, totalSets, seconds, kcal;
  const WorkoutLog({
    required this.id,
    required this.date,
    required this.plan,
    required this.title,
    required this.sets,
    required this.totalSets,
    required this.seconds,
    required this.kcal,
  });

  bool get isStretch => plan.startsWith('stretch');

  Map<String, dynamic> toJson() => {
    'id': id,
    'd': date,
    'p': plan,
    't': title,
    's': sets,
    'ts': totalSets,
    'sec': seconds,
    'k': kcal,
  };

  static WorkoutLog? fromJson(Map<String, dynamic> j) {
    final d = j['d'] as String? ?? '';
    if (DateTime.tryParse(d) == null) return null;
    return WorkoutLog(
      id: j['id'] as int? ?? 0,
      date: d,
      plan: j['p'] as String? ?? '',
      title: j['t'] as String? ?? 'Latihan',
      sets: j['s'] as int? ?? 0,
      totalSets: j['ts'] as int? ?? 0,
      seconds: j['sec'] as int? ?? 0,
      kcal: j['k'] as int? ?? 0,
    );
  }
}

/// Catatan menu makan bebas per tanggal (opsional, boleh >3).
/// bln format "yyyy-MM" agar ikut bulan tampil.
class MealNote {
  final int id, hari;
  final String bln, text;
  MealNote(this.id, this.hari, this.bln, this.text);
  Map<String, dynamic> toJson() => {
    'id': id,
    'hari': hari,
    'bln': bln,
    'text': text,
  };
  factory MealNote.fromJson(Map<String, dynamic> j) => MealNote(
    j['id'] as int,
    j['hari'] as int? ?? 1,
    j['bln'] as String? ?? '',
    j['text'] as String? ?? '',
  );
}

class CustomMeal {
  final String id;
  final String name;
  final String
  mealTime; // 'Sarapan', 'Makan Siang', 'Makan Malam', 'Snack Booster'
  final int dayIndex; // 0..6 (Senin..Minggu)
  final int kalori;
  final int protein;
  final int karbo;
  final List<String> bahan;
  final String langkah;
  final int estimasiBiaya;

  CustomMeal({
    required this.id,
    required this.name,
    this.mealTime = 'Makan Siang',
    this.dayIndex = 0,
    this.kalori = 450,
    this.protein = 20,
    this.karbo = 55,
    this.bahan = const [],
    this.langkah = '',
    this.estimasiBiaya = 8000,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'mealTime': mealTime,
    'dayIndex': dayIndex,
    'kalori': kalori,
    'protein': protein,
    'karbo': karbo,
    'bahan': bahan,
    'langkah': langkah,
    'estimasiBiaya': estimasiBiaya,
  };

  factory CustomMeal.fromJson(Map<String, dynamic> j) => CustomMeal(
    id: j['id'] as String? ?? UniqueKey().toString(),
    name: j['name'] as String? ?? 'Menu Kustom',
    mealTime: j['mealTime'] as String? ?? 'Makan Siang',
    dayIndex: j['dayIndex'] as int? ?? 0,
    kalori: j['kalori'] as int? ?? 450,
    protein: j['protein'] as int? ?? 20,
    karbo: j['karbo'] as int? ?? 55,
    bahan: (j['bahan'] as List?)?.map((e) => e.toString()).toList() ?? const [],
    langkah: j['langkah'] as String? ?? '',
    estimasiBiaya: j['estimasiBiaya'] as int? ?? 8000,
  );
}

/// Satu gerakan di celengan: setoran (positif) atau pengambilan (negatif).
class SavingEntry {
  final int id, amt;

  /// "d-m-yyyy".
  final String date;

  /// Transaksi pasangannya di halaman Uang. 0 = tanpa pasangan: setoran versi
  /// lama, atau tabungan yang langsung dipakai belanja.
  final int txnId;
  final String note;

  /// Pengambilan ini menuntaskan target.
  final bool done;
  const SavingEntry(
    this.id,
    this.amt,
    this.date, {
    this.txnId = 0,
    this.note = '',
    this.done = false,
  });

  DateTime? get day {
    final p = date.split(' ').first.split('-').map(int.tryParse).toList();
    if (p.length != 3 || p.contains(null)) return null;
    if (p[1]! < 1 || p[1]! > 12) return null;
    return DateTime(p[2]!, p[1]!, p[0]!);
  }

  SavingEntry copyWith({int? amt, String? date, int? txnId, String? note}) =>
      SavingEntry(
        id,
        amt ?? this.amt,
        date ?? this.date,
        txnId: txnId ?? this.txnId,
        note: note ?? this.note,
        done: done,
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'amt': amt,
    'date': date,
    if (txnId != 0) 'txn': txnId,
    if (note.isNotEmpty) 'note': note,
    if (done) 'done': true,
  };
  factory SavingEntry.fromJson(Map<String, dynamic> j) => SavingEntry(
    j['id'] as int,
    j['amt'] as int? ?? 0,
    j['date'] as String? ?? '',
    txnId: j['txn'] as int? ?? 0,
    note: j['note'] as String? ?? '',
    done: j['done'] as bool? ?? false,
  );
}

/// Target celengan. [target] 0 = belum ditentukan, [due] boleh kosong.
class SavingGoal {
  final String name;
  final int target;
  final DateTime? due;
  const SavingGoal({this.name = '', this.target = 0, this.due});

  bool get isSet => target > 0;
  String get label => name.isEmpty ? 'Tabungan' : name;

  Map<String, dynamic> toJson() => {
    'n': name,
    't': target,
    if (due != null) 'd': due!.toIso8601String().substring(0, 10),
  };
  factory SavingGoal.fromJson(Map<String, dynamic> j) => SavingGoal(
    name: j['n'] as String? ?? '',
    target: ((j['t'] as num?)?.toInt() ?? 0).clamp(0, 1000000000),
    due: DateTime.tryParse(j['d'] as String? ?? ''),
  );
}

/// Tugas to-do harian (port aplikasi web "Hari").
/// date = "yyyy-MM-dd" ('' = hari ini), timeMin = menit dalam sehari
/// (-1 = tanpa jam), xp = bonus XP saat tuntas (default 10),
/// doneAt = tanggal penyelesaian (pengelompokan tab Selesai).
class SvTask {
  final int id;
  final String title, note, cat;
  final int pri; // 0 Santai | 1 Sedang | 2 Penting
  final String date;
  final int timeMin;
  /// Menit selesai opsional untuk Rentang Aktivitas (-1 = tanpa rentang).
  final int endTimeMin;
  final bool reminder, done;

  /// Nada pengingat khusus tugas. String kosong = ikut setelan global.
  final String sound;

  /// '' | 'harian' | 'mingguan' | 'bulanan'.
  final String repeat;

  /// Tampil sebagai alarm layar penuh (bangunkan layar terkunci).
  final bool alarm;

  /// Ikut dicatat di tracker rutinitas bulanan saat tugas selesai.
  final bool routine;

  /// Kelompok tugas hasil pengulangan. 0 = belum terhubung ke seri.
  final int seriesId;

  /// Tanggal asli tugas bulanan (1..31). Bulan pendek memakai hari terakhir,
  /// lalu bulan berikutnya kembali ke tanggal ini. 0 = ikut tanggal tugas.
  final int monthDay;
  final String doneAt;
  final int xp;

  const SvTask({
    required this.id,
    required this.title,
    this.note = '',
    this.cat = 'Pribadi',
    this.pri = 0,
    this.date = '',
    this.timeMin = -1,
    this.endTimeMin = -1,
    this.reminder = false,
    this.done = false,
    this.sound = '',
    this.repeat = '',
    this.alarm = false,
    this.routine = false,
    this.seriesId = 0,
    this.monthDay = 0,
    this.doneAt = '',
    this.xp = 10,
  });

  SvTask copyWith({
    int? id,
    String? title,
    String? note,
    String? cat,
    int? pri,
    String? date,
    int? timeMin,
    int? endTimeMin,
    bool? reminder,
    bool? done,
    String? sound,
    String? repeat,
    bool? alarm,
    bool? routine,
    int? seriesId,
    int? monthDay,
    String? doneAt,
    int? xp,
  }) => SvTask(
    id: id ?? this.id,
    title: title ?? this.title,
    note: note ?? this.note,
    cat: cat ?? this.cat,
    pri: pri ?? this.pri,
    date: date ?? this.date,
    timeMin: timeMin ?? this.timeMin,
    endTimeMin: endTimeMin ?? this.endTimeMin,
    reminder: reminder ?? this.reminder,
    done: done ?? this.done,
    sound: sound ?? this.sound,
    repeat: repeat ?? this.repeat,
    alarm: alarm ?? this.alarm,
    routine: routine ?? this.routine,
    seriesId: seriesId ?? this.seriesId,
    monthDay: monthDay ?? this.monthDay,
    doneAt: doneAt ?? this.doneAt,
    xp: xp ?? this.xp,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    't': title,
    'n': note,
    'c': cat,
    'p': pri,
    'd': date,
    'tm': timeMin,
    if (endTimeMin >= 0) 'etm': endTimeMin,
    'r': reminder,
    'x': xp,
    'snd': sound,
    'rep': repeat,
    'al': alarm,
    'rout': routine,
    'ser': seriesId,
    if (monthDay > 0) 'md': monthDay,
    'ok': done,
    'okAt': doneAt,
  };

  factory SvTask.fromJson(Map<String, dynamic> j) => SvTask(
    id: j['id'] as int? ?? 0,
    title: j['t'] as String? ?? '',
    note: j['n'] as String? ?? '',
    cat: j['c'] as String? ?? 'Pribadi',
    pri: j['p'] as int? ?? 0,
    date: j['d'] as String? ?? '',
    timeMin: j['tm'] as int? ?? -1,
    endTimeMin: j['etm'] as int? ?? -1,
    reminder: j['r'] == true,
    done: j['ok'] == true,
    sound: j['snd'] as String? ?? '',
    repeat: j['rep'] as String? ?? '',
    alarm: j['al'] == true,
    routine: j['rout'] == true,
    seriesId: j['ser'] as int? ?? 0,
    monthDay: j['md'] as int? ?? 0,
    doneAt: j['okAt'] as String? ?? '',
    xp: j['x'] as int? ?? 10,
  );
}

/// Satu baris di tracker rutinitas bulanan.
class RoutineMark {
  final String date; // yyyy-MM-dd
  final int taskId;
  final String title;

  const RoutineMark({
    required this.date,
    required this.taskId,
    required this.title,
  });

  Map<String, dynamic> toJson() => {'d': date, 'id': taskId, 't': title};

  factory RoutineMark.fromJson(Map<String, dynamic> j) => RoutineMark(
    date: j['d'] as String? ?? '',
    taskId: j['id'] as int? ?? 0,
    title: j['t'] as String? ?? '',
  );
}

/// Mata pelajaran / aktivitas belajar yang dilacak di halaman Study.
/// `targetMin` = target menit per minggu (default 180 = 3 jam).
class StudySubject {
  final int id;
  final String name;
  final int targetMin;

  const StudySubject({
    required this.id,
    required this.name,
    this.targetMin = 180,
  });

  StudySubject copyWith({String? name, int? targetMin}) => StudySubject(
    id: id,
    name: name ?? this.name,
    targetMin: targetMin ?? this.targetMin,
  );

  Map<String, dynamic> toJson() => {'id': id, 'n': name, 't': targetMin};

  factory StudySubject.fromJson(Map<String, dynamic> j) => StudySubject(
    id: j['id'] as int? ?? 0,
    name: j['n'] as String? ?? '',
    targetMin: j['t'] as int? ?? 180,
  );
}

/// Satu sesi belajar yang sudah selesai (menit + tanggal).
/// Satu kali minum yang dicatat.
class WaterEntry {
  final int id, minute, ml;
  final String date;
  const WaterEntry({
    required this.id,
    required this.date,
    required this.minute,
    required this.ml,
  });
  Map<String, dynamic> toJson() => {'id': id, 'd': date, 'm': minute, 'v': ml};
  factory WaterEntry.fromJson(Map<String, dynamic> j) => WaterEntry(
    id: j['id'] as int? ?? 0,
    date: j['d'] as String? ?? '',
    minute: j['m'] as int? ?? 0,
    ml: j['v'] as int? ?? 0,
  );
}

class StudySession {
  final int subjectId;
  final String date; // "yyyy-MM-dd"
  final int minutes;

  const StudySession({
    required this.subjectId,
    required this.date,
    required this.minutes,
  });

  Map<String, dynamic> toJson() => {'s': subjectId, 'd': date, 'm': minutes};

  factory StudySession.fromJson(Map<String, dynamic> j) => StudySession(
    subjectId: j['s'] as int? ?? 0,
    date: j['d'] as String? ?? '',
    minutes: j['m'] as int? ?? 0,
  );
}

/// Satu aktivitas GPS tersimpan (lari / jalan kaki / sepeda).
/// Rute disimpan sebagai encoded polyline per segmen (dipisah jeda) dan
/// sudah disederhanakan maks ±600 titik supaya `sv_v1` tetap ringan.
class GpsActivity {
  final String id;
  final ActivityType type;
  final String name;
  final DateTime start;
  final int elapsedSec; // total sejak mulai, tanpa masa jeda manual
  final int movingSec; // tanpa auto-pause (berhenti di lampu merah dll.)
  final double distanceM;
  final double elevGainM; // perkiraan
  final int kcal; // perkiraan
  final List<int> splits; // detik per km tuntas
  final List<String> route; // encoded polyline per segmen

  const GpsActivity({
    required this.id,
    required this.type,
    required this.name,
    required this.start,
    required this.elapsedSec,
    required this.movingSec,
    required this.distanceM,
    required this.elevGainM,
    required this.kcal,
    this.splits = const [],
    this.route = const [],
  });

  /// "yyyy-MM-dd" tanggal mulai (zona lokal).
  String get date =>
      '${start.year.toString().padLeft(4, '0')}-'
      '${start.month.toString().padLeft(2, '0')}-'
      '${start.day.toString().padLeft(2, '0')}';

  bool get earnsXp => distanceM >= type.xpMinMeters;

  List<List<LatLngLite>> get segments {
    final out = <List<LatLngLite>>[];
    for (final r in route) {
      try {
        final pts = ActivityMath.decode(r);
        if (pts.isNotEmpty) out.add(pts);
      } on FormatException {
        // Segmen rusak dilewati; statistik tetap tampil.
      }
    }
    return out;
  }

  GpsActivity rename(String n) => GpsActivity(
    id: id,
    type: type,
    name: n,
    start: start,
    elapsedSec: elapsedSec,
    movingSec: movingSec,
    distanceM: distanceM,
    elevGainM: elevGainM,
    kcal: kcal,
    splits: splits,
    route: route,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'ty': type.name,
    'n': name,
    'st': start.toIso8601String(),
    'el': elapsedSec,
    'mv': movingSec,
    'd': double.parse(distanceM.toStringAsFixed(1)),
    'eg': double.parse(elevGainM.toStringAsFixed(1)),
    'kc': kcal,
    'sp': splits,
    'rt': route,
  };

  static GpsActivity? fromJson(Map<String, dynamic> j) {
    final id = j['id'] as String?;
    final st = DateTime.tryParse('${j['st']}');
    if (id == null || id.isEmpty || st == null) return null;
    final type = ActivityType.parse(j['ty'] as String?);
    final rawName = (j['n'] as String? ?? '').trim();
    return GpsActivity(
      id: id,
      type: type,
      name: rawName.isNotEmpty ? rawName : type.label,
      start: st,
      elapsedSec: (j['el'] as num?)?.toInt() ?? 0,
      movingSec: (j['mv'] as num?)?.toInt() ?? 0,
      distanceM: (j['d'] as num?)?.toDouble() ?? 0,
      elevGainM: (j['eg'] as num?)?.toDouble() ?? 0,
      kcal: (j['kc'] as num?)?.toInt() ?? 0,
      splits: [
        for (final e in (j['sp'] as List? ?? const []))
          if (e is num) e.toInt(),
      ],
      route: [
        for (final e in (j['rt'] as List? ?? const []))
          if (e is String) e,
      ],
    );
  }
}

/// Informasi pemulihan saat `sv_v1` tidak bisa dibaca (dipakai UI).
class LoadRecovery {
  final String corruptKey;
  final bool recoveredFromBackup;
  final String error;
  final String? backupError;
  const LoadRecovery({
    required this.corruptKey,
    required this.recoveredFromBackup,
    required this.error,
    this.backupError,
  });
}

class AppState extends ChangeNotifier {
  static final AppState I = AppState._();
  AppState._();

  Map<String, bool> workoutDone = {};
  Map<String, int> waterMlByDate = {};

  /// Aktivitas GPS tersimpan, terbaru di depan.
  List<GpsActivity> activities = [];

  /// Riwayat sesi latihan, terbaru dulu. Tidak direset harian.
  List<WorkoutLog> workoutLogs = [];

  /// Choice Plan yang sudah diubah user, per titik mulai.
  Map<String, List<PlanItem>> choicePlans = {};
  String choiceFocus = 'push';
  int choiceMinutes = 0; // 0 = tanpa target durasi

  String profileName = '';
  Uint8List? avatar;

  /// Banner Profil dan Tabungan (JPEG); null = gambar bawaan.
  Uint8List? cover;
  String get displayName => profileName.isEmpty ? 'Volta Warrior' : profileName;
  List<Txn> txns = [];
  List<MealNote> mealNotes = [];
  List<CustomMeal> customMeals = [];
  int budget = 750000;
  int income = 900000;
  List<Combo> combos = List.of(DEFAULT_COMBOS);
  List<SavingEntry> savings = [];
  SavingGoal goal = const SavingGoal();
  bool bumbuStock = false;
  bool bumbuBeras = false;
  bool bumbuFin = false;
  bool berasFin = false;
  // Id Txn pendukung pembelian (anti ORPHAN_LATCH_STATE): hapus riwayat
  // = reset status. -1 = tidak ada.
  int bumbuTxnId = -1;
  int berasTxnId = -1;

  // ---- Anti-cheat: buku besar XP harian (RESET OTOMATIS PUKUL 00.00) ----
  // xpDay = stamp tanggal "yyyy-MM-dd" terakhir buku besar aktif.
  // xpClaimed = sumber XP -> total yang sudah diklaim HARI INI.
  // Saat tanggal berganti: centang latihan & kuota klaim XP direset
  // otomatis; XP, level & streak tidak tersentuh.
  String xpDay = '';
  Map<String, int> xpClaimed = {};

  // ---- To-Do Harian (port aplikasi web Hari) ----
  List<SvTask> todos = [];

  /// Histori ringkas rutinitas yang sudah tuntas, dipakai tracker bulanan.
  List<RoutineMark> routineMarks = [];

  // ---- Profil Fisik, BMI & Kebutuhan Asupan Gizi Harian (Ilmiah) ----
  double weightKg = 62.0;
  double heightCm = 170.0;
  int userAge = 21;
  String userGender = 'pria'; // 'pria' | 'wanita'
  String activityLevel = 'moderate'; // 'sedentary' | 'moderate' | 'active'
  String fitnessGoal =
      'muscle_gain'; // 'muscle_gain' | 'fat_loss' | 'maintenance'

  // ---- Pengingat latihan (notifikasi sistem, jadwal diatur user) ----
  bool workoutReminderOn = true;
  Set<int> workoutReminderDays = {1, 3, 5}; // 1=Senin .. 7=Minggu (Sen/Rab/Jum)
  int workoutReminderMin = 16 * 60 + 30; // menit sejak 00.00 (16.30)

  static const _wdShort = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];

  // ---- Setelan notifikasi (nada & getar) ----
  String notifSound = 'sistem';
  bool notifVibrate = true;

  // Nama file nada audio kustom milik user (bisa untuk notifikasi & alarm).
  String customAlarmName = '';
  // Nama nada bawaan HP yang dipilih via RingtoneManager.
  String customNotifSystemName = '';
  // Content URI untuk memutar nada kustom / nada HP pada notifikasi biasa & alarm.
  String notifCustomUri = '';
  int notifChannelGen = 0;

  // Dua nada sholat: tepat waktu (default adzan) dan 10 menit sebelumnya
  // (default nada pendek). Masing-masing punya file kustom sendiri.
  bool prayerNotifOn = true;
  String prayerNotifSound = 'adzan_mekkah_rost';
  String prayerNotifCustomName = '';
  String prayerNotifCustomUri = '';
  bool prayerPreOn = true;
  String prayerPreSound = 'chime';
  String prayerPreCustomName = '';
  String prayerPreCustomUri = '';
  int prayerChannelGen = 0;

  // ---- musik latar (BGM) ----
  bool bgmEnabled = true;
  // TODO(release): Ganti `android/app/src/main/res/raw/bgm_default.mp3`
  // sebelum rilis publik! File sementara diambil dari:
  // https://youtu.be/CHKfXKt4H5k?si=19CGPR9iOODn7V6T (cek hak cipta).
  double bgmVolume = 0.75;
  String bgmCustomName = '';
  String bgmCustomUri = '';

  Future<void> setBgmPrefs({
    bool? enabled,
    double? volume,
    String? customName,
    String? customUri,
  }) async {
    if (enabled != null) bgmEnabled = enabled;
    if (volume != null) bgmVolume = volume.clamp(0.0, 1.0);
    if (customName != null) bgmCustomName = customName.trim();
    if (customUri != null) bgmCustomUri = customUri.trim();
    if (bgmEnabled) {
      unawaited(
        AlarmAudio.startBgm(customUri: bgmCustomUri, volume: bgmVolume),
      );
    } else {
      unawaited(AlarmAudio.stopBgm());
    }
    notifyListeners();
    await save();
  }

  static const prayerSounds = [
    'adzan_mekkah_rost',
    'adzan_madinah',
    'adzan_alafasy',
    'adzan_thaha',
    'adzan_alaqsa',
    'sistem',
    'kustom',
    'hp',
  ];

  bool get hasCustomAlarm => customAlarmName.trim().isNotEmpty;
  bool get hasCustomSystemNotif => customNotifSystemName.trim().isNotEmpty;
  /// Nada yang boleh dipakai pengingat 10 menit sebelum sholat. Adzan
  /// sengaja tidak ada: adzan hanya menandai waktu yang sudah masuk.
  static const prayerPreSounds = notifSounds;

  PrayerTone get prayerAtTimeTone => PrayerTone(
    sound: prayerNotifSound,
    uri: prayerNotifCustomUri,
    gen: prayerChannelGen,
    on: prayerNotifOn,
  );
  PrayerTone get prayerBeforeTone => PrayerTone(
    sound: prayerPreSound,
    uri: prayerPreCustomUri,
    gen: prayerChannelGen,
    on: prayerPreOn,
  );

  String prayerSoundOf({required bool before}) =>
      before ? prayerPreSound : prayerNotifSound;
  String prayerCustomNameOf({required bool before}) =>
      before ? prayerPreCustomName : prayerNotifCustomName;
  bool prayerToneOn({required bool before}) =>
      before ? prayerPreOn : prayerNotifOn;

  void _configureNotif() => TodoNotif.configure(
    sound: notifSound,
    vibrate: notifVibrate,
    customUri: notifCustomUri,
    channelGen: notifChannelGen,
    atTime: prayerAtTimeTone,
    before: prayerBeforeTone,
  );

  Future<void> _applyPrayerTone() async {
    _configureNotif();
    notifyListeners();
    await save();
    await TodoNotif.syncPrayers();
  }

  Future<void> setPrayerToneOn(bool on, {required bool before}) {
    if (before) {
      prayerPreOn = on;
    } else {
      prayerNotifOn = on;
    }
    return _applyPrayerTone();
  }

  /// Pilih nada bawaan ('chime', 'adzan_madinah', 'sistem', …) untuk salah
  /// satu pengingat. Nada di luar daftar yang diizinkan diabaikan.
  Future<void> setPrayerSound(String sound, {required bool before}) async {
    if (!(before ? prayerPreSounds : prayerSounds).contains(sound)) return;
    if (before) {
      prayerPreSound = sound;
    } else {
      prayerNotifSound = sound;
    }
    await _applyPrayerTone();
  }

  /// Pakai file audio user ([isSystem] false) atau nada bawaan HP.
  Future<void> setPrayerCustomSound(
    String name,
    String uri, {
    required bool before,
    bool isSystem = false,
  }) async {
    final key = isSystem ? 'hp' : 'kustom';
    if (before) {
      prayerPreCustomName = name.trim();
      prayerPreCustomUri = uri.trim();
      prayerPreSound = key;
    } else {
      prayerNotifCustomName = name.trim();
      prayerNotifCustomUri = uri.trim();
      prayerNotifSound = key;
    }
    prayerChannelGen++;
    await _applyPrayerTone();
  }

  static const notifSounds = [
    'sistem',
    'ding',
    'chime',
    'lembut',
    'kristal',
    'pagi',
    'tegas',
    'kustom',
    'hp',
  ];

  String get notifSoundLabel => switch (notifSound) {
    'ding' => 'Ding',
    'chime' => 'Chime',
    'lembut' => 'Lembut',
    'kristal' => 'Kristal',
    'pagi' => 'Pagi cerah',
    'tegas' => 'Tegas',
    'kustom' => hasCustomAlarm ? customAlarmName.trim() : 'Audio kustom',
    'hp' => hasCustomSystemNotif ? customNotifSystemName.trim() : 'Nada dari HP',
    _ => 'Nada sistem',
  };

  /// Simpan nada audio kustom dari file HP (dipakai untuk alarm penuh &
  /// otomatis tersedia untuk notifikasi biasa juga).
  Future<void> setCustomAlarmAudio(
    String name, {
    String uri = '',
    bool activateForNotif = false,
  }) async {
    customAlarmName = name.trim();
    if (uri.isNotEmpty) {
      notifCustomUri = uri.trim();
      notifChannelGen++;
    }
    if (activateForNotif) {
      notifSound = 'kustom';
    }
    _configureNotif();
    notifyListeners();
    await save();
    if (activateForNotif || uri.isNotEmpty) {
      await resyncNotifications();
    }
  }

  /// Kompatibilitas lama.
  Future<void> setCustomAlarmName(String name) => setCustomAlarmAudio(name);

  /// Simpan nada pilihan dari RingtoneManager bawaan HP untuk notifikasi & alarm.
  Future<void> setSystemNotifAudio(String name, String uri) async {
    customNotifSystemName = name.trim();
    notifCustomUri = uri.trim();
    notifChannelGen++;
    notifSound = 'hp';
    _configureNotif();
    notifyListeners();
    await save();
    await resyncNotifications();
  }

  /// Hapus nada alarm kustom dari app sekaligus dari penyimpanan native.
  Future<void> clearCustomAlarm() async {
    customAlarmName = '';
    if (notifSound == 'kustom') {
      notifSound = 'sistem';
      notifCustomUri = '';
    }
    await AlarmAudio.clearCustom();
    _configureNotif();
    notifyListeners();
    await save();
    await resyncNotifications();
  }

  /// Ubah nada/getar lalu jadwalkan ulang semua pengingat.
  Future<void> setNotifPrefs({String? sound, bool? vibrate}) async {
    if (sound != null && notifSounds.contains(sound)) notifSound = sound;
    if (vibrate != null) notifVibrate = vibrate;
    _configureNotif();
    notifyListeners();
    await save();
    await resyncNotifications();
  }

  // ---- Study (pelacak sesi belajar) --------------------------------------
  List<StudySubject> studySubjects = [];
  List<StudySession> studySessions = [];

  static String _mondayKey(DateTime n) {
    final d = DateTime(
      n.year,
      n.month,
      n.day,
    ).subtract(Duration(days: n.weekday - 1));
    return _dateKeyOf(d);
  }

  static String _dateKeyOf(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static const studyDailyTarget = 50;
  int studyMinutesOn(String date) => studySessions
      .where((s) => s.date == date)
      .fold(0, (a, s) => a + s.minutes);

  int get studyMinutesWeek {
    final monday = _mondayKey(DateTime.now());
    var sum = 0;
    for (final s in studySessions) {
      if (s.date.compareTo(monday) >= 0) sum += s.minutes;
    }
    return sum;
  }

  int get studySessionsToday {
    final t = _dateKeyOf(DateTime.now());
    return studySessions.where((s) => s.date == t).length;
  }

  int studyMinutesWeekOf(int subjectId) {
    final monday = _mondayKey(DateTime.now());
    var sum = 0;
    for (final s in studySessions) {
      if (s.subjectId == subjectId && s.date.compareTo(monday) >= 0) {
        sum += s.minutes;
      }
    }
    return sum;
  }

  /// Menit belajar 7 hari terakhir (indeks 0 = 6 hari lalu, 6 = hari ini).
  List<int> get studyLast7Minutes {
    final today = DateTime.now();
    return [
      for (var i = 6; i >= 0; i--)
        studySessions
            .where(
              (s) => s.date == _dateKeyOf(today.subtract(Duration(days: i))),
            )
            .fold<int>(0, (a, s) => a + s.minutes),
    ];
  }

  Future<void> addStudySubject(String name, int targetMin) async {
    final n = name.trim();
    if (n.isEmpty) return;
    studySubjects = [
      ...studySubjects,
      StudySubject(
        id: DateTime.now().millisecondsSinceEpoch,
        name: n,
        targetMin: targetMin.clamp(30, 3000),
      ),
    ];
    notifyListeners();
    await save();
  }

  Future<void> deleteStudySubject(int id) async {
    studySubjects = studySubjects.where((s) => s.id != id).toList();
    studySessions = studySessions.where((s) => s.subjectId != id).toList();
    AlarmAudio.playDelete();
    await _syncStudy();
  }

  Future<void> logStudy(int subjectId, int minutes, {DateTime? on}) async {
    if (minutes <= 0) return;
    studySessions = [
      ...studySessions,
      StudySession(
        subjectId: subjectId,
        date: _dateKeyOf(on ?? DateTime.now()),
        minutes: minutes.clamp(1, 600),
      ),
    ];
    await _syncStudy();
  }

  /// XP dan pilar fokus selalu mengikuti menit yang benar-benar tercatat.
  Future<void> _syncStudy() async {
    if (studyMinutesOn(todayKey) >= studyDailyTarget) {
      claimXp('fokus', 25);
    } else {
      _unclaimXp('fokus');
    }
    recalculateStreak();
    notifyListeners();
    await save();
  }

  List<StudySession> get studyToday => [
    for (final s in studySessions)
      if (s.date == todayKey) s,
  ];

  Future<void> updateStudySession(StudySession old, int minutes) async {
    final i = studySessions.indexWhere((s) => identical(s, old));
    if (i < 0) return;
    studySessions = List.of(studySessions)
      ..[i] = StudySession(
        subjectId: old.subjectId,
        date: old.date,
        minutes: minutes.clamp(1, 600),
      );
    await _syncStudy();
  }

  Future<void> deleteStudySession(StudySession s) async {
    studySessions = [
      for (final x in studySessions)
        if (!identical(x, s)) x,
    ];
    AlarmAudio.playDelete();
    await _syncStudy();
  }

  Future<void> restoreStudySession(StudySession s) async {
    if (studySessions.any((x) => identical(x, s))) return;
    studySessions = [...studySessions, s];
    await _syncStudy();
  }

  String get workoutReminderTimeLabel {
    final h = (workoutReminderMin ~/ 60).toString().padLeft(2, '0');
    final m = (workoutReminderMin % 60).toString().padLeft(2, '0');
    return '$h.$m';
  }

  /// "Sen · Rab · Jum" — urut Senin→Minggu.
  String get workoutReminderDaysLabel {
    final ds = workoutReminderDays.toList()..sort();
    if (ds.isEmpty) return 'Belum dipilih';
    if (ds.length == 7) return 'Setiap hari';
    return ds.map((d) => _wdShort[(d - 1).clamp(0, 6)]).join(' · ');
  }

  /// Label ringkas untuk pil di header halaman Latihan.
  String get workoutReminderShort =>
      workoutReminderOn ? workoutReminderTimeLabel : 'Notif mati';

  /// Ubah jadwal pengingat latihan lalu sinkronkan ke OS. Perubahan
  /// langsung disimpan (jadwal user tidak boleh hilang bila app ditutup).
  Future<void> setWorkoutReminder({
    bool? on,
    Set<int>? days,
    int? timeMin,
  }) async {
    if (on != null) workoutReminderOn = on;
    if (days != null) workoutReminderDays = Set.of(days);
    if (timeMin != null) workoutReminderMin = timeMin.clamp(0, 1439);
    // Minimal satu hari: pengingat tanpa hari = tidak pernah berbunyi.
    if (workoutReminderOn && workoutReminderDays.isEmpty) {
      workoutReminderDays = {DateTime.now().weekday};
    }
    notifyListeners();
    await save();
    await TodoNotif.syncWorkout(
      on: workoutReminderOn,
      days: workoutReminderDays,
      timeMin: workoutReminderMin,
    );
  }

  /// Jadwalkan ulang SEMUA notifikasi (to-do + latihan). Dipanggil tiap app
  /// dibuka: setelah update/izin baru, jadwal lama bisa hilang dan tugas
  /// lama belum punya slot notifikasi.
  Future<void> resyncNotifications() async {
    if (TodoNotif.ready) {
      await TodoNotif.cancelAll();
    }
    for (final t in todos) {
      if (t.alarm || TodoNotif.ready) {
        await _syncNotifFuture(t);
      }
    }
    if (TodoNotif.ready) {
      await TodoNotif.syncWorkout(
        on: workoutReminderOn,
        days: workoutReminderDays,
        timeMin: workoutReminderMin,
      );
      await TodoNotif.syncPrayers();
    }
  }

  double get bmi {
    if (heightCm <= 0) return 0.0;
    final hM = heightCm / 100.0;
    return weightKg / (hM * hM);
  }

  String get bmiCategory {
    final b = bmi;
    if (b <= 0) return '-';
    if (b < 18.5) return 'Kurus (Underweight)';
    if (b < 23.0) return 'Ideal (Normal)';
    if (b < 25.0) return 'Kelebihan (Overweight)';
    return 'Obesitas';
  }

  String get bmiRecommendation {
    final b = bmi;
    if (b < 18.5) {
      return 'Perlu surplus kalori +300 kkal & protein telur/tempe untuk menaikkan massa otot.';
    } else if (b < 23.0) {
      return 'Postur ideal! Pertahankan kalori & tingkatkan repetisi kalistenik untuk definisi otot.';
    } else if (b < 25.0) {
      return 'Kombinasikan latihan kalistenik progresif dengan menu rebus-kukus rendah lemak.';
    } else {
      return 'Fokus defisit kalori teratur, perbanyak jalan kaki & kurangi makanan berminyak.';
    }
  }

  double get minIdealWeight {
    final hM = heightCm / 100.0;
    return 18.5 * hM * hM;
  }

  double get maxIdealWeight {
    final hM = heightCm / 100.0;
    return 22.9 * hM * hM;
  }

  // --- KALKULASI ASUPAN HARIAN (BMR, TDEE & MAKRONUTRIEN) ---
  int get bmr {
    if (weightKg <= 0 || heightCm <= 0) return 1550;
    if (userGender == 'wanita') {
      return ((10 * weightKg) + (6.25 * heightCm) - (5 * userAge) - 161)
          .round();
    }
    return ((10 * weightKg) + (6.25 * heightCm) - (5 * userAge) + 5).round();
  }

  int get tdee {
    double mult = 1.375; // moderate (kalistenik 3x seminggu)
    if (activityLevel == 'sedentary') mult = 1.2;
    if (activityLevel == 'active') mult = 1.55;
    return (bmr * mult).round();
  }

  int get dailyCalories {
    if (fitnessGoal == 'muscle_gain') {
      return tdee + 300; // Surplus bersih hypertrophy
    } else if (fitnessGoal == 'fat_loss') {
      return (tdee - 350).clamp(1200, 4000); // Defisit cutting aman
    }
    return tdee; // Maintenance
  }

  int get dailyProtein {
    double mult = 1.8;
    if (fitnessGoal == 'muscle_gain') {
      mult = 2.0; // 2.0g/kg untuk pertumbuhan otot kalistenik
    }
    if (fitnessGoal == 'fat_loss') {
      mult = 2.2; // 2.2g/kg untuk mencegah atrofi saat defisit
    }
    return (weightKg * mult).round().clamp(60, 250);
  }

  int get dailyFat {
    // 22% kalori harian dari lemak esensial (1g lemak = 9 kkal)
    return ((dailyCalories * 0.22) / 9.0).round().clamp(30, 120);
  }

  int get dailyCarbs {
    // Sisa kalori setelah protein (4 kkal/g) dan lemak (9 kkal/g)
    final calFromProtein = dailyProtein * 4;
    final calFromFat = dailyFat * 9;
    final remainingCal = dailyCalories - calFromProtein - calFromFat;
    return (remainingCal / 4.0).round().clamp(80, 500);
  }

  int get dailyWaterMl {
    int extra = activityLevel == 'active' ? 600 : 400;
    // Dibulatkan ke 0,1 L supaya angkanya sama di semua halaman.
    return ((weightKg * 35 + extra) / 100).round().clamp(20, 45) * 100;
  }

  /// Total air minum hari ini (ml) tersinkron antara Beranda dan halaman Air.
  int get waterMlToday => waterMlByDate[todayKey] ?? 0;

  /// Minuman yang dicatat hari ini, urut waktu. Jumlahnya tidak pernah lebih
  /// dari [waterMlToday]; selisihnya berasal dari data versi lama.
  List<WaterEntry> waterLog = [];
  List<WaterEntry> get waterToday => [
    for (final e in waterLog)
      if (e.date == todayKey) e,
  ];

  /// Catat satu minuman. Mengembalikan catatannya (untuk Urungkan), atau null
  /// bila batas 6 L sehari sudah tercapai.
  Future<WaterEntry?> logWater(int ml, {int? minute}) async {
    final room = 6000 - waterMlToday;
    final v = ml.clamp(0, room < 0 ? 0 : room);
    if (v <= 0) return null;
    final n = DateTime.now();
    final e = WaterEntry(
      id: _maxInt(waterLog.map((x) => x.id)) + 1,
      date: todayKey,
      minute: minute ?? n.hour * 60 + n.minute,
      ml: v,
    );
    waterLog = [...waterToday, e];
    await setWaterMlToday(waterMlToday + v);
    return e;
  }

  Future<void> updateWater(int id, int ml) async {
    final i = waterLog.indexWhere((e) => e.id == id);
    if (i < 0) return;
    final old = waterLog[i];
    final v = ml.clamp(50, 6000 - (waterMlToday - old.ml));
    waterLog = List.of(waterLog)
      ..[i] = WaterEntry(id: id, date: old.date, minute: old.minute, ml: v);
    await setWaterMlToday(waterMlToday - old.ml + v);
  }

  Future<void> deleteWater(int id) async {
    final i = waterLog.indexWhere((e) => e.id == id);
    if (i < 0) return;
    final old = waterLog[i];
    waterLog = List.of(waterLog)..removeAt(i);
    AlarmAudio.playDelete();
    await setWaterMlToday(waterMlToday - old.ml);
  }

  Future<int> setWaterMlToday(int ml) async {
    final next = ml.clamp(0, 6000);
    waterMlByDate[todayKey] = next;
    // Totalnya dikurangi langsung: potong dari catatan terakhir.
    var extra = waterToday.fold(0, (a, e) => a + e.ml) - next;
    while (extra > 0 && waterLog.isNotEmpty) {
      final last = waterLog.last;
      waterLog = List.of(waterLog)..removeLast();
      if (last.ml > extra) {
        waterLog.add(
          WaterEntry(
            id: last.id,
            date: last.date,
            minute: last.minute,
            ml: last.ml - extra,
          ),
        );
      }
      extra -= last.ml;
    }
    final now = DateTime.now();
    final waterKey = 'water_${now.year}_${now.month}_${now.day}';
    final wasDone = eatenNow[waterKey] ?? false;
    final isDone = next >= dailyWaterMl;
    eatenNow[waterKey] = isDone;
    if (isDone != wasDone) {
      if (isDone) {
        claimXp('air', 25);
      } else {
        _unclaimXp('air');
      }
      recalculateStreak();
    }
    notifyListeners();
    await save();
    return next;
  }

  Future<int> addWaterMlToday(int delta) =>
      setWaterMlToday(waterMlToday + delta);

  // Rekomendasi porsi 1 kali makan (1/3 dari target harian)
  int get mealTargetCalories => (dailyCalories / 3.0).round();
  int get mealTargetProtein => (dailyProtein / 3.0).round();
  int get mealTargetCarbs => (dailyCarbs / 3.0).round();

  void updateBodyProfile(double weight, double height) {
    weightKg = weight;
    heightCm = height;
    unawaited(save());
  }

  void updateBiometrics({
    double? weight,
    double? height,
    int? age,
    String? gender,
    String? activity,
    String? goal,
  }) {
    if (weight != null) weightKg = weight;
    if (height != null) heightCm = height;
    if (age != null) userAge = age;
    if (gender != null) userGender = gender;
    if (activity != null) activityLevel = activity;
    if (goal != null) fitnessGoal = goal;
    unawaited(save());
  }

  // ---- Gamifikasi & Leveling Seimbang (Anti-Jumping Bug) ----
  int xp = 0;
  int streak = 0;

  /// Pilar yang selesai per tanggal ("yyyy-MM-dd" -> id pilar). Hari yang
  /// sudah lewat disimpan supaya menghapus tugas lama tidak memutus rentetan.
  Map<String, Set<String>> activeDays = {};

  /// Satu saja dari pilar ini sudah membuat sebuah hari terhitung aktif.
  static const pillars = ['jadwal', 'latihan', 'air', 'fokus', 'uang'];

  static const List<int> _levelThresholds = [
    0, // Level 1: 0 - 249 XP
    250, // Level 2: 250 - 599 XP
    600, // Level 3: 600 - 1099 XP
    1100, // Level 4: 1100 - 1799 XP
    1800, // Level 5: 1800 - 2699 XP
    2700, // Level 6: 2700 - 3799 XP
    3800, // Level 7: 3800 - 5099 XP
    5100, // Level 8: 5100 - 6599 XP
    6600, // Level 9: 6600 - 8299 XP
    8300, // Level 10: 8300+ XP
  ];

  int get level {
    for (int i = _levelThresholds.length - 1; i >= 0; i--) {
      if (xp >= _levelThresholds[i]) {
        return i + 1;
      }
    }
    return 1;
  }

  int get xpForCurrentLevel {
    final lvl = level;
    if (lvl <= 1) return 0;
    return _levelThresholds[(lvl - 1).clamp(0, _levelThresholds.length - 1)];
  }

  int get xpForNextLevel {
    final lvl = level;
    if (lvl >= _levelThresholds.length) {
      return _levelThresholds.last + 1500;
    }
    return _levelThresholds[lvl];
  }

  int get xpInLevel {
    return (xp - xpForCurrentLevel).clamp(0, targetXpInLevel);
  }

  int get targetXpInLevel {
    final diff = xpForNextLevel - xpForCurrentLevel;
    return diff > 0 ? diff : 250;
  }

  double get levelProgress {
    return (xpInLevel / targetXpInLevel).clamp(0.0, 1.0);
  }

  String get levelTitle {
    final l = level;
    if (l <= 1) return 'Pemula Disiplin';
    if (l == 2) return 'Konsisten Kost';
    if (l == 3) return 'Pejuang Nutrisi';
    if (l == 4) return 'Calisthenics Novice';
    if (l == 5) return 'Atlet Kalistenik';
    if (l == 6) return 'Spartan Volta';
    if (l == 7) return 'Master Nutrisi';
    return 'Legenda Volta';
  }

  void addXp(int amount) {
    xp = (xp + amount).clamp(0, 999999);
    recalculateStreak();
    notifyListeners();
    unawaited(save());
  }

  void removeXp(int amount) {
    xp = (xp - amount).clamp(0, 999999);
    recalculateStreak();
    notifyListeners();
    unawaited(save());
  }

  /// Pilar yang selesai per tanggal, dibaca langsung dari catatan aslinya.
  Map<String, Set<String>> _pillarsFromRecords() {
    final out = <String, Set<String>>{};
    void add(String date, String pillar) {
      if (date.length < 10) return;
      (out[date.substring(0, 10)] ??= {}).add(pillar);
    }

    for (final t in todos) {
      if (t.done) add(t.doneAt, 'jadwal');
    }
    for (final m in routineMarks) {
      add(m.date, 'jadwal');
    }
    for (final l in workoutLogs) {
      add(l.date, 'latihan');
    }
    // Aktivitas GPS punya tanggalnya sendiri (workoutDone direset harian).
    for (final a in activities) {
      if (a.earnsXp) add(a.date, 'latihan');
    }
    workoutDone.forEach((k, v) {
      final d = k.split('_').first;
      if (v && DateTime.tryParse(d) != null) add(d, 'latihan');
    });
    for (final x in studySessions) {
      add(x.date, 'fokus');
    }
    // Id catatan uang = waktu mencatat, jadi mengisi tanggal lampau tidak
    // menambal hari yang bolong.
    for (final t in txns) {
      if (t.id > 1000000000000) {
        add(_dKey(DateTime.fromMillisecondsSinceEpoch(t.id)), 'uang');
      }
    }
    // Kunci centang: <jenis>_<tahun>_<bulan>_<tanggal>, di semua bulan.
    for (final month in eatenM.values) {
      month.forEach((k, v) {
        final p = k.split('_');
        if (!v || p.length < 4) return;
        final y = int.tryParse(p[1]);
        final m = int.tryParse(p[2]);
        final d = int.tryParse(p[3]);
        if (y == null || m == null || d == null) return;
        add(_dKey(DateTime(y, m, d)), p[0] == 'water' ? 'air' : 'jadwal');
      });
    }
    return out;
  }

  Set<String> pillarsOn(String date) => activeDays[date] ?? const {};
  bool get activeToday => pillarsOn(todayKey).isNotEmpty;

  /// Rentetan terpanjang yang pernah tercatat.
  int get bestStreak {
    var best = 0, run = 0;
    DateTime? prev;
    for (final k in activeDays.keys.toList()..sort()) {
      final d = DateTime.parse(k);
      final next = prev == null
          ? null
          : DateTime(prev.year, prev.month, prev.day + 1);
      run = d == next ? run + 1 : 1;
      if (run > best) best = run;
      prev = d;
    }
    return best > streak ? best : streak;
  }

  /// Target rentetan berikutnya.
  int get streakGoal => const [
    3,
    7,
    14,
    30,
    60,
    100,
    200,
    365,
  ].firstWhere((g) => g > streak, orElse: () => (streak ~/ 365 + 1) * 365);

  /// Hitung ulang rentetan hari aktif. Hari ini yang belum terisi tidak
  /// memutus rentetan; satu hari penuh tanpa catatan membuatnya kembali ke 0.
  int recalculateStreak() {
    final today = todayKey;
    final fresh = _pillarsFromRecords();
    activeDays.remove(today);
    fresh.forEach((d, p) => (activeDays[d] ??= {}).addAll(p));
    // Tanggal di depan (jam HP pernah salah) tidak ikut dihitung.
    activeDays.removeWhere((d, _) => d.compareTo(today) > 0);

    final now = DateTime.now();
    var back = activeDays.containsKey(today) ? 0 : 1;
    var count = 0;
    while (activeDays.containsKey(
      _dKey(DateTime(now.year, now.month, now.day - back)),
    )) {
      count++;
      back++;
    }
    if (count != streak) {
      streak = count;
      notifyListeners();
      unawaited(save());
    }
    return streak;
  }

  // ---- Aktivitas GPS (lari / jalan / sepeda) ----

  static String _xpKeyOf(ActivityType t) => 'gps_${t.name}';

  /// Simpan aktivitas selesai. XP diberikan sekali per jenis per hari dan
  /// hanya bila jarak memenuhi ambang minimal (anti-grind). Mengembalikan
  /// XP yang diberikan (0 bila tidak ada).
  Future<int> addActivity(GpsActivity a) async {
    activities
      ..removeWhere((x) => x.id == a.id)
      ..add(a)
      ..sort((x, y) => y.start.compareTo(x.start));
    var gained = 0;
    if (a.earnsXp && a.date == todayKey) {
      if (claimXp(_xpKeyOf(a.type), a.type.xpReward)) gained = a.type.xpReward;
    }
    recalculateStreak();
    notifyListeners();
    await flushNow(); // rekaman GPS tidak bisa diulang: tulis segera
    return gained;
  }

  Future<void> renameActivity(String id, String name) async {
    final i = activities.indexWhere((a) => a.id == id);
    final n = name.trim();
    if (i < 0 || n.isEmpty) return;
    activities[i] = activities[i].rename(n);
    notifyListeners();
    await flushNow();
  }

  /// Hapus aktivitas. Simetris dengan klaim: bila XP jenis ini diklaim
  /// hari ini dan tidak ada aktivitas sah lain hari ini, XP ditarik.
  Future<void> deleteActivity(String id) async {
    final i = activities.indexWhere((a) => a.id == id);
    if (i < 0) return;
    AlarmAudio.playDelete();
    final a = activities.removeAt(i);
    final key = _xpKeyOf(a.type);
    if (a.date == todayKey && isClaimed(key)) {
      final stillValid = activities.any(
        (x) => x.type == a.type && x.date == todayKey && x.earnsXp,
      );
      if (!stillValid) {
        final amt = xpClaimed.remove(key) ?? 0;
        if (amt > 0) removeXp(amt);
      }
    }
    notifyListeners();
    await flushNow();
  }

  /// Aktivitas minggu berjalan (Senin 00.00 s/d sekarang).
  List<GpsActivity> get activitiesThisWeek {
    final n = DateTime.now();
    final monday = DateTime(n.year, n.month, n.day - (n.weekday - 1));
    return [
      for (final a in activities)
        if (!a.start.isBefore(monday)) a,
    ];
  }

  double get weekActivityMeters =>
      activitiesThisWeek.fold(0.0, (s, a) => s + a.distanceM);

  /// Hari (1=Senin..7=Minggu) minggu ini yang punya aktivitas GPS.
  Set<int> get weekActivityDays => {
    for (final a in activitiesThisWeek) a.start.weekday,
  };

  List<GpsActivity> get activitiesToday => [
    for (final a in activities)
      if (a.date == todayKey) a,
  ];

  // ---- Buku besar XP harian (anti grinding) ----
  /// Kunci tanggal hari ini "yyyy-MM-dd".
  static String get todayKey {
    final n = DateTime.now();
    return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  /// Rollover otomatis pukul 00.00: saat tanggal berganti, semua centang
  /// latihan (sesi mingguan, choice plan, guard) dan kuota klaim XP
  /// hari-an dihapus. XP, level & streak TIDAK ikut direset.
  /// Dipanggil saat load + timer 30 dtk di shell agar app yang
  /// dibiarkan terbuka lintas tengah malam ikut tereset tepat waktu.
  /// Mengembalikan true bila terjadi reset.
  bool rolloverIfNewDay() {
    final t = todayKey;
    if (xpDay == t) return false;
    xpDay = t;
    xpClaimed.clear();
    workoutDone.clear();
    waterMlByDate.clear();
    waterLog = [];
    todoFiredInApp.clear();
    // Tugas berulang yang terlewat tetap melahirkan jadwal berikutnya,
    // supaya alarm/rutinitas tidak berhenti hanya karena satu hari bolong.
    for (final task in List<SvTask>.of(todos)) {
      if (task.done || task.repeat.isEmpty) continue;
      if (dateOf(task).compareTo(t) >= 0) continue;
      _spawnNextOccurrence(task, fromToday: true);
    }
    recalculateStreak(); // kemarin kosong = rentetan kembali ke 0
    // Pergantian hari = perubahan penting: tulis langsung (tanpa timer
    // debounce) supaya tidak ada sisa timer & data langsung aman.
    unawaited(flushNow());
    return true;
  }

  /// Klaim XP sekali-klaim per sumber per hari. Bila sumber sama sudah
  /// diklaim hari ini, XP TIDAK ditambahkan dan fungsi mengembalikan
  /// false (UI menampilkan pesan "sudah diklaim, besok tersedia lagi").
  bool claimXp(String source, int amount) {
    rolloverIfNewDay(); // no-op bila buku besar sudah hari ini.
    if (xpClaimed.containsKey(source)) return false;
    xpClaimed[source] = amount;
    addXp(amount);
    return true;
  }

  /// Batalkan klaim hari ini karena catatan yang mendasarinya sudah tidak ada.
  void _unclaimXp(String source) {
    if (xpDay != todayKey) return;
    final got = xpClaimed.remove(source);
    if (got != null && got > 0) removeXp(got);
  }

  /// Status sumber XP: true = sudah diklaim hari ini.
  bool isClaimed(String source) {
    if (xpDay != todayKey) return false;
    return xpClaimed.containsKey(source);
  }

  /// Reset total semua data aplikasi kembali ke awal (Fresh Program Start)
  Future<void> resetAllData() async {
    await setAvatar(null);
    await setCover(null);
    // Data saat ini disalin dulu ke `sv_v1_bak` (aturan 1.1) supaya reset
    // yang tidak disengaja masih punya cadangan.
    await flushNow();
    eatenM.clear();
    boughtM.clear();
    workoutDone.clear();
    waterMlByDate.clear();
    waterLog = [];
    activities.clear();
    workoutLogs.clear();
    choicePlans.clear();
    choiceFocus = 'push';
    choiceMinutes = 0;
    profileName = '';
    txns.clear();
    mealNotes.clear();
    customMeals.clear();
    savings.clear();
    goal = const SavingGoal();
    xp = 0;
    streak = 0;
    activeDays = {};
    budget = 750000;
    income = 900000;
    bumbuStock = false;
    bumbuBeras = false;
    bumbuFin = false;
    berasFin = false;
    bumbuTxnId = -1;
    berasTxnId = -1;
    xpDay = '';
    xpClaimed.clear();
    todos = [];
    routineMarks = [];
    // Buang juga jadwal notifikasi to-do yang tersimpan di OS.
    unawaited(TodoNotif.cancelAll());
    final p = await SharedPreferences.getInstance();
    await p.remove(prefKey);
    customAlarmName = '';
    customNotifSystemName = '';
    notifCustomUri = '';
    notifChannelGen = 0;
    prayerNotifOn = true;
    prayerNotifSound = 'adzan_mekkah_rost';
    prayerNotifCustomName = '';
    prayerNotifCustomUri = '';
    prayerPreOn = true;
    prayerPreSound = 'chime';
    prayerPreCustomName = '';
    prayerPreCustomUri = '';
    prayerChannelGen = 0;
    await AlarmAudio.clearCustom();
    notifyListeners();
  }

  // ---- kalender: bulan tampil (default = bulan berjalan) ----
  // Format kunci bulan: "yyyy-MM" (mis. "2026-10").
  int calYear = DateTime.now().year;
  int calMonth = DateTime.now().month;
  String get selKey => '$calYear-${calMonth.toString().padLeft(2, '0')}';
  static String keyOf(int y, int m) => '$y-${m.toString().padLeft(2, '0')}';

  /// Jumlah hari bulan tampil (kabisat otomatis via DateTime).
  int daysInSelMonth() => DateTime(calYear, calMonth + 1, 0).day;
  static int daysIn(int y, int m) => DateTime(y, m + 1, 0).day;

  /// Total slot makan bulan tampil (3/hari; tgl 31 ikut dihitung bila ada).
  int monthMealTotal() => daysInSelMonth() * 3;

  void goMonth(int y, int m) {
    var yy = y, mm = m;
    while (mm < 1) {
      mm += 12;
      yy--;
    }
    while (mm > 12) {
      mm -= 12;
      yy++;
    }
    calYear = yy;
    calMonth = mm;
    unawaited(save());
  }

  void goToday() {
    final n = DateTime.now();
    calYear = n.year;
    calMonth = n.month;
    unawaited(save());
  }

  // ---- tracking per-bulan: tiap tanggal 1 = lembaran baru ----
  // Bucket "yyyy-MM" -> Map key makan/beli format lama (e{h}-{m}, b{id}).
  Map<String, Map<String, bool>> eatenM = {};
  Map<String, Map<String, bool>> boughtM = {};

  /// Proksi bucket bulan tampil — semua kode lama (eatIn, sheets, kartu,
  /// test format e{h}-{m}) tetap jalan tanpa berubah.
  /// Centang bulan BERJALAN, tidak terpengaruh bulan yang sedang dibuka di
  /// kalender Uang/Makan. Dipakai kebiasaan harian & air minum.
  Map<String, bool> get eatenNow {
    final n = DateTime.now();
    return eatenM.putIfAbsent(keyOf(n.year, n.month), () => {});
  }

  Map<String, bool> get eaten => eatenM.putIfAbsent(selKey, () => {});
  Map<String, bool> get bought => boughtM.putIfAbsent(selKey, () => {});

  // ---------------------------------------------------------------
  // PERSISTENSI (Fase 1 — data aman)
  //   sv_v1                  : data utama
  //   sv_v1_bak              : cadangan, ditulis SEBELUM data utama
  //   sv_v1_corrupt_<tgl>    : salinan data yang gagal di-parse
  // ---------------------------------------------------------------
  static const String prefKey = 'sv_v1';
  static const String prefKeyBak = 'sv_v1_bak';
  static const String corruptPrefix = 'sv_v1_corrupt_';

  Timer? _saveDebounce;
  bool _writing = false;
  final List<Completer<void>> _writeWaiters = <Completer<void>>[];
  Object? lastSaveError;

  /// Saat true, penulisan hanya menyentuh `sv_v1` dan membiarkan
  /// `sv_v1_bak` berisi data SEBELUM impor (aturan 1.1).
  bool _preserveBackup = false;

  /// Terisi bila `load()` menemukan data rusak. UI membacanya sekali untuk
  /// menampilkan dialog, lalu mengosongkannya (lihat `shell.dart`).
  LoadRecovery? loadRecovery;

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    loadRecovery = null;
    avatar = _readImage(p, avatarKey);
    cover = _readImage(p, coverKey);
    final raw = p.getString(prefKey);
    if (raw == null) {
      // Instalasi baru: seed tugas contoh + aktifkan buku besar hari ini.
      todos = [for (final t in defaultTodos()) _dated(t)];
      rolloverIfNewDay();
      await flushNow(); // instalasi baru: tulis segera
      return;
    }
    try {
      await _applyJson(jsonDecode(raw) as Map<String, dynamic>);
      recalculateStreak();
    } catch (e, s) {
      // JANGAN telan diam-diam: simpan salinan rusak, coba `sv_v1_bak`,
      // lalu beri tahu pengguna lewat dialog.
      await _recoverFromCorrupt(p, raw, e, s);
    }
  }

  /// Pulihkan dari `sv_v1_bak` setelah `sv_v1` gagal di-parse.
  Future<void> _recoverFromCorrupt(
    SharedPreferences p,
    String raw,
    Object error,
    StackTrace stack,
  ) async {
    debugPrint('[AppState] sv_v1 rusak: $error\n$stack');
    var corruptKey = '$corruptPrefix$todayKey';
    if (p.containsKey(corruptKey)) {
      corruptKey =
          '$corruptPrefix${todayKey}_${DateTime.now().millisecondsSinceEpoch}';
    }
    await p.setString(corruptKey, raw);
    var recovered = false;
    String? backupError;
    _clearAllData(); // jangan biarkan state lama tercampur hasil pemulihan
    final bak = p.getString(prefKeyBak);
    if (bak != null) {
      try {
        await _applyJson(jsonDecode(bak) as Map<String, dynamic>);
        recovered = true;
        debugPrint('[AppState] dipulihkan dari sv_v1_bak');
      } catch (e2) {
        backupError = e2.toString();
        debugPrint('[AppState] sv_v1_bak juga rusak: $e2');
        _clearAllData();
      }
    }
    loadRecovery = LoadRecovery(
      corruptKey: corruptKey,
      recoveredFromBackup: recovered,
      error: error.toString(),
      backupError: backupError,
    );
    await flushNow();
  }

  /// Kosongkan state di memori ke kondisi awal (TIDAK menyentuh disk).
  void _clearAllData() {
    eatenM.clear();
    boughtM.clear();
    workoutDone.clear();
    waterMlByDate.clear();
    waterLog = [];
    activities.clear();
    workoutLogs.clear();
    choicePlans.clear();
    choiceFocus = 'push';
    choiceMinutes = 0;
    profileName = '';
    txns.clear();
    mealNotes.clear();
    customMeals.clear();
    combos.clear();
    savings.clear();
    goal = const SavingGoal();
    todos.clear();
    routineMarks.clear();
    xpClaimed.clear();
    todoFiredInApp.clear();
    budget = 750000;
    income = 900000;
    bumbuStock = false;
    bumbuBeras = false;
    bumbuFin = false;
    berasFin = false;
    bumbuTxnId = -1;
    berasTxnId = -1;
    xp = 0;
    streak = 0;
    activeDays = {};
    xpDay = '';
    weightKg = 62.0;
    heightCm = 170.0;
    userAge = 21;
    userGender = 'pria';
    activityLevel = 'moderate';
    fitnessGoal = 'muscle_gain';
    workoutReminderOn = true;
    workoutReminderDays = {1, 3, 5};
    workoutReminderMin = 16 * 60 + 30;
    notifSound = 'sistem';
    notifVibrate = true;
    customAlarmName = '';
    customNotifSystemName = '';
    notifCustomUri = '';
    notifChannelGen = 0;
    prayerNotifOn = true;
    prayerNotifSound = 'adzan_mekkah_rost';
    prayerNotifCustomName = '';
    prayerNotifCustomUri = '';
    prayerPreOn = true;
    prayerPreSound = 'chime';
    prayerPreCustomName = '';
    prayerPreCustomUri = '';
    prayerChannelGen = 0;
    studySubjects = [];
    studySessions = [];
    final now = DateTime.now();
    calYear = now.year;
    calMonth = now.month;
  }

  /// Terapkan isi JSON ke state. Body migrasi lama dipertahankan apa
  /// adanya; hanya dipindah ke fungsi agar bisa dipakai ulang saat
  /// pemulihan dari cadangan dan saat impor.
  Future<void> _applyJson(Map<String, dynamic> j) async {
    final now = DateTime.now();
    calYear = j['calYear'] as int? ?? now.year;
    calMonth = j['calMonth'] as int? ?? now.month;
    final cur = keyOf(calYear, calMonth);
    // Format baru: bucket per-bulan.
    final em = j['eatenM'];
    if (em is Map && em.isNotEmpty) {
      em.forEach((k, v) {
        eatenM[k.toString()] = _mb(v);
      });
    } else {
      // Migrasi: map datar lama -> bulan tampil (data tidak hilang).
      final legacy = _mb(j['eaten']);
      legacy.removeWhere((k, _) => !RegExp(r'^e\d+-[123]$').hasMatch(k));
      if (legacy.isNotEmpty) eatenM[cur] = legacy;
    }
    final bm = j['boughtM'];
    if (bm is Map && bm.isNotEmpty) {
      bm.forEach((k, v) {
        boughtM[k.toString()] = _mb(v);
      });
    } else {
      final legacy = _mb(j['bought']);
      if (legacy.isNotEmpty) boughtM[cur] = legacy;
    }
    workoutDone = _mb(j['workout']);
    waterLog = [
      for (final e in j['waterLog'] as List? ?? const [])
        WaterEntry.fromJson((e as Map).cast<String, dynamic>()),
    ];
    final wmRaw = j['waterMlByDate'];
    if (wmRaw is Map) {
      waterMlByDate = {
        for (final e in wmRaw.entries)
          if (e.value is num) e.key.toString(): (e.value as num).round(),
      };
    } else {
      waterMlByDate = {};
    }
    workoutLogs = [
      for (final e in (j['workoutLogs'] as List? ?? const []))
        ?WorkoutLog.fromJson(e as Map<String, dynamic>),
    ];
    choicePlans = {
      for (final e
          in (j['choicePlans'] as Map<String, dynamic>? ?? const {}).entries)
        e.key: [
          for (final i in (e.value as List))
            ?PlanItem.fromJson(i as Map<String, dynamic>),
        ],
    };
    choiceFocus = j['choiceFocus'] as String? ?? 'push';
    choiceMinutes = j['choiceMinutes'] as int? ?? 0;
    profileName = j['profileName'] as String? ?? '';
    activities = [
      for (final e in (j['activities'] as List? ?? const []))
        if (e is Map<String, dynamic>) ?GpsActivity.fromJson(e),
    ]..sort((a, b) => b.start.compareTo(a.start));
    budget = j['budget'] as int? ?? 750000;
    income = j['income'] as int? ?? 900000;
    weightKg = (j['weightKg'] as num?)?.toDouble() ?? 62.0;
    heightCm = (j['heightCm'] as num?)?.toDouble() ?? 170.0;
    userAge = j['userAge'] as int? ?? 21;
    userGender = j['userGender'] as String? ?? 'pria';
    activityLevel = j['activityLevel'] as String? ?? 'moderate';
    fitnessGoal = j['fitnessGoal'] as String? ?? 'muscle_gain';
    workoutReminderOn = j['workoutReminderOn'] as bool? ?? true;
    workoutReminderMin = (j['workoutReminderMin'] as int?) ?? (16 * 60 + 30);
    final wdRaw = j['workoutReminderDays'];
    if (wdRaw is List) {
      final wd = <int>{
        for (final e in wdRaw)
          if (e is int && e >= DateTime.monday && e <= DateTime.sunday) e,
      };
      if (wd.isNotEmpty) workoutReminderDays = wd;
    }
    final ns = j['notifSound'] as String?;
    if (ns != null && notifSounds.contains(ns)) notifSound = ns;
    notifVibrate = j['notifVibrate'] as bool? ?? true;
    customAlarmName = (j['customAlarmName'] as String? ?? '').trim();
    customNotifSystemName = (j['customNotifSystemName'] as String? ?? '').trim();
    notifCustomUri = (j['notifCustomUri'] as String? ?? '').trim();
    notifChannelGen = j['notifChannelGen'] as int? ?? 0;
    final ps = j['prayerNotifSound'] as String?;
    prayerNotifSound =
        (ps != null && (prayerSounds.contains(ps) || notifSounds.contains(ps)))
            ? ps
            : 'adzan_mekkah_rost';
    prayerNotifOn = j['prayerNotifOn'] as bool? ?? true;
    prayerPreOn = j['prayerPreOn'] as bool? ?? true;
    final pre = j['prayerPreSound'] as String?;
    prayerPreSound = prayerPreSounds.contains(pre) ? pre! : 'chime';
    prayerPreCustomName = (j['prayerPreCustomName'] as String? ?? '').trim();
    prayerPreCustomUri = (j['prayerPreCustomUri'] as String? ?? '').trim();
    prayerNotifCustomName = (j['prayerNotifCustomName'] as String? ?? '').trim();
    prayerNotifCustomUri = (j['prayerNotifCustomUri'] as String? ?? '').trim();
    prayerChannelGen = j['prayerChannelGen'] as int? ?? 0;
    bgmEnabled = j['bgmEnabled'] as bool? ?? true;
    bgmVolume = ((j['bgmVolume'] as num?)?.toDouble() ?? 0.75).clamp(0.0, 1.0);
    bgmCustomName = (j['bgmCustomName'] as String? ?? '').trim();
    bgmCustomUri = (j['bgmCustomUri'] as String? ?? '').trim();
    _configureNotif();
    studySubjects = (j['studySubjects'] as List? ?? [])
        .map((e) => StudySubject.fromJson(e as Map<String, dynamic>))
        .where((s) => s.name.isNotEmpty)
        .toList();
    studySessions = (j['studySessions'] as List? ?? [])
        .map((e) => StudySession.fromJson(e as Map<String, dynamic>))
        .where((s) => s.minutes > 0 && s.date.isNotEmpty)
        .toList();
    xp = j['xp'] as int? ?? 0;
    streak = j['streak'] as int? ?? 0;
    activeDays = {
      for (final e in (j['activeDays'] as Map? ?? const {}).entries)
        if (DateTime.tryParse('${e.key}') != null)
          '${e.key}': {for (final p in e.value as List) '$p'},
    };
    txns = (j['txns'] as List? ?? [])
        .map((e) => Txn.fromJson(e as Map<String, dynamic>))
        .toList();
    mealNotes = (j['mealNotes'] as List? ?? [])
        .map((e) => MealNote.fromJson(e as Map<String, dynamic>))
        .toList();
    customMeals = (j['customMeals'] as List? ?? [])
        .map((e) => CustomMeal.fromJson(e as Map<String, dynamic>))
        .toList();
    // Migrasi: txn tanpa bulan -> bulan tampil.
    for (var i = 0; i < txns.length; i++) {
      if (txns[i].bln.isEmpty) {
        final t = txns[i];
        txns[i] = Txn(t.id, t.hari, t.ket, t.jml, t.kat, bln: cur);
      }
    }
    combos = (j['combos'] as List? ?? [])
        .map((e) => Combo.fromJson(e as Map<String, dynamic>))
        .toList();
    if (combos.isEmpty) combos = List.of(DEFAULT_COMBOS);
    // Kunci 'piano' dipertahankan supaya cadangan versi lama tetap terbaca.
    savings = (j['piano'] as List? ?? [])
        .map((e) => SavingEntry.fromJson(e as Map<String, dynamic>))
        .toList();
    final g = j['goal'];
    goal = g is Map
        ? SavingGoal.fromJson(g.cast<String, dynamic>())
        // Sebelum 1.5.1 targetnya selalu Rp1.500.000.
        : savings.isEmpty
        ? const SavingGoal()
        : const SavingGoal(target: 1500000);
    final bu = (j['bumbu'] as Map<String, dynamic>?) ?? {};
    bumbuStock = bu['stock'] as bool? ?? false;
    bumbuBeras = bu['beras'] as bool? ?? false;
    bumbuFin = bu['fin'] as bool? ?? false;
    berasFin = bu['berasFin'] as bool? ?? false;
    bumbuTxnId = bu['bumbuTxnId'] as int? ?? -1;
    berasTxnId = bu['berasTxnId'] as int? ?? -1;
    // Buku besar XP harian.
    xpDay = j['xpDay'] as String? ?? '';
    final xc = j['xpClaimed'];
    if (xc is Map) {
      xc.forEach((k, v) => xpClaimed[k.toString()] = v is int ? v : 0);
    }
    // To-Do: key 'todos' absen = instalasi baru sekali seed;
    // key ada (meski list kosong) = ikuti pilihan user.
    if (j.containsKey('todos')) {
      todos = (j['todos'] as List? ?? [])
          .map((e) => SvTask.fromJson(e as Map<String, dynamic>))
          .toList();
      todos = [for (final t in todos) _dated(t)];
    } else {
      todos = [for (final t in defaultTodos()) _dated(t)];
    }
    routineMarks = (j['routineMarks'] as List? ?? [])
        .map((e) => RoutineMark.fromJson(e as Map<String, dynamic>))
        .where((m) => m.date.isNotEmpty)
        .toList();
    // Rolover tengah malam: data lama lintas hari dibersihkan saat load.
    rolloverIfNewDay();
    // Self-healing: flag yatim (tercatat-beli tapi record hilang,
    // mis. data lama sebelum pelacakan id) diperbaiki saat load.
    var repaired = false;
    repaired = _repairOne(true) || repaired;
    repaired = _repairOne(false) || repaired;
    if (repaired) await flushNow(); // perbaikan data: tulis segera
  }

  static Map<String, bool> _mb(dynamic v) {
    final out = <String, bool>{};
    if (v is Map) {
      v.forEach((k, val) => out[k.toString()] = val == true);
    }
    return out;
  }

  Map<String, dynamic> toJson() => {
    'calYear': calYear,
    'calMonth': calMonth,
    'eatenM': eatenM,
    'boughtM': boughtM,
    'workout': workoutDone,
    'waterMlByDate': waterMlByDate,
    'waterLog': waterLog.map((e) => e.toJson()).toList(),
    'activities': activities.map((a) => a.toJson()).toList(),
    'workoutLogs': workoutLogs.map((l) => l.toJson()).toList(),
    'choicePlans': {
      for (final e in choicePlans.entries)
        e.key: [for (final i in e.value) i.toJson()],
    },
    'choiceFocus': choiceFocus,
    'choiceMinutes': choiceMinutes,
    'profileName': profileName,
    'txns': txns.map((t) => t.toJson()).toList(),
    'mealNotes': mealNotes.map((n) => n.toJson()).toList(),
    'customMeals': customMeals.map((m) => m.toJson()).toList(),
    'budget': budget,
    'income': income,
    'combos': combos.map((c) => c.toJson()).toList(),
    'piano': savings.map((d) => d.toJson()).toList(),
    'goal': goal.toJson(),
    'bumbu': {
      'stock': bumbuStock,
      'beras': bumbuBeras,
      'fin': bumbuFin,
      'berasFin': berasFin,
      'bumbuTxnId': bumbuTxnId,
      'berasTxnId': berasTxnId,
    },
    'weightKg': weightKg,
    'heightCm': heightCm,
    'xpDay': xpDay,
    'xpClaimed': xpClaimed,
    'todos': todos.map((t) => t.toJson()).toList(),
    'routineMarks': routineMarks.map((m) => m.toJson()).toList(),
    'userAge': userAge,
    'userGender': userGender,
    'activityLevel': activityLevel,
    'fitnessGoal': fitnessGoal,
    'workoutReminderOn': workoutReminderOn,
    'workoutReminderDays': (workoutReminderDays.toList()..sort()),
    'workoutReminderMin': workoutReminderMin,
    'notifSound': notifSound,
    'notifVibrate': notifVibrate,
    'customAlarmName': customAlarmName,
    'customNotifSystemName': customNotifSystemName,
    'notifCustomUri': notifCustomUri,
    'notifChannelGen': notifChannelGen,
    'prayerNotifOn': prayerNotifOn,
    'prayerPreOn': prayerPreOn,
    'prayerPreSound': prayerPreSound,
    'prayerPreCustomName': prayerPreCustomName,
    'prayerPreCustomUri': prayerPreCustomUri,
    'prayerNotifSound': prayerNotifSound,
    'prayerNotifCustomName': prayerNotifCustomName,
    'prayerNotifCustomUri': prayerNotifCustomUri,
    'prayerChannelGen': prayerChannelGen,
    'bgmEnabled': bgmEnabled,
    'bgmVolume': bgmVolume,
    'bgmCustomName': bgmCustomName,
    'bgmCustomUri': bgmCustomUri,
    'studySubjects': studySubjects.map((s) => s.toJson()).toList(),
    'studySessions': studySessions.map((s) => s.toJson()).toList(),
    'xp': xp,
    'streak': streak,
    'activeDays': activeDays.map((k, v) => MapEntry(k, v.toList())),
  };

  /// Simpan dengan **debounce 300 ms**. Aman dipanggil berulang tanpa
  /// `await`; Future yang dikembalikan tetap selesai setelah data BENAR-
  /// BENAR tertulis ke disk, jadi `await save()` di titik penting sah.
  Future<void> save() {
    notifyListeners();
    _saveDebounce?.cancel();
    final completer = Completer<void>();
    _writeWaiters.add(completer);
    _saveDebounce = Timer(const Duration(milliseconds: 300), () {
      _saveDebounce = null;
      unawaited(_drainWrites());
    });
    return completer.future;
  }

  /// Tulis **sekarang** tanpa menunggu debounce. Wajib di-`await` untuk
  /// data yang tidak boleh hilang: transaksi keuangan, reset, impor.
  Future<void> flushNow() {
    notifyListeners();
    _saveDebounce?.cancel();
    _saveDebounce = null;
    final completer = Completer<void>();
    _writeWaiters.add(completer);
    unawaited(_drainWrites());
    return completer.future;
  }

  /// Antrean tulis serial: selama satu penulisan berjalan, permintaan
  /// berikutnya menunggu (tidak ada dua tulis bersamaan). Setiap permintaan
  /// memakai Completer miliknya sendiri supaya `await` selalu selesai di
  /// zona pemanggil (lihat catatan di `test/data_safety_test.dart`).
  Future<void> _drainWrites() async {
    if (_writing) return; // penulisan yang berjalan akan mengambil waiter ini
    _writing = true;
    try {
      while (_writeWaiters.isNotEmpty) {
        final batch = List<Completer<void>>.of(_writeWaiters);
        _writeWaiters.clear();
        try {
          await _writeToDisk();
        } catch (e, s) {
          // Jangan biarkan pemanggil menggantung: catat error, lanjutkan.
          lastSaveError = e;
          debugPrint('[AppState] gagal menulis sv_v1: $e\n$s');
        }
        for (final c in batch) {
          if (!c.isCompleted) c.complete();
        }
      }
    } finally {
      _writing = false;
      if (_writeWaiters.isNotEmpty) unawaited(_drainWrites());
    }
  }

  Future<void> _writeToDisk() async {
    final p = await SharedPreferences.getInstance();
    final json = jsonEncode(toJson());
    // Cadangan DULU, baru data utama: bila proses mati di tengah tulis,
    // `sv_v1` lama tetap utuh dan `sv_v1_bak` sudah berisi state terbaru.
    // Pengecualian: selama impor, `sv_v1_bak` sengaja dibiarkan berisi
    // data SEBELUM impor agar penimpaan masih bisa dibatalkan.
    if (!_preserveBackup) {
      await p.setString(prefKeyBak, json);
    }
    await p.setString(prefKey, json);
    lastSaveError = null;
    notifyListeners();
  }

  /// JSON lengkap untuk diekspor ke file (format sama dengan `sv_v1`).
  String exportJson() => const JsonEncoder.withIndent('  ').convert({
    ...toJson(),
    if (avatar != null) 'avatar': base64Encode(avatar!),
    if (cover != null) 'cover': base64Encode(cover!),
  });

  /// Impor data hasil ekspor. Data LAMA dicadangkan ke `sv_v1_bak`
  /// sebelum ditimpa. Melempar error bila JSON tidak bisa diterapkan.
  Future<void> importJson(Map<String, dynamic> j) async {
    // 1) Pastikan state sekarang tertulis + tersalin ke `sv_v1_bak`.
    await flushNow();
    // 2) Terapkan secara transaksional: bila file ternyata tidak cocok,
    //    state lama dikembalikan utuh (tidak ada data yang hilang).
    //    Selama proses ini `sv_v1_bak` tidak boleh tertimpa data baru.
    // Salinan DALAM (deep copy): `toJson()` memakai referensi map yang sama,
    // jadi tanpa encode/decode snapshot ikut kosong saat `_clearAllData()`.
    final snapshot = jsonDecode(jsonEncode(toJson())) as Map<String, dynamic>;
    _preserveBackup = true;
    try {
      _clearAllData();
      await _applyJson(j);
    } catch (e) {
      debugPrint('[AppState] impor gagal, rollback: $e');
      _preserveBackup = false;
      _clearAllData();
      await _applyJson(snapshot);
      await flushNow(); // tulis ulang data lama ke disk
      rethrow;
    }
    final photo = j['avatar'];
    if (photo is String && photo.isNotEmpty) {
      try {
        await setAvatar(base64Decode(photo));
      } catch (_) {} // foto rusak tidak menggagalkan impor data
    }
    final banner = j['cover'];
    if (banner is String && banner.isNotEmpty) {
      try {
        await setCover(base64Decode(banner));
      } catch (_) {}
    }
    // 3) Tulis hasil impor. `sv_v1_bak` tetap = data sebelum impor.
    await flushNow();
    _preserveBackup = false;
    // Jadwal notifikasi milik data LAMA sudah tidak relevan: buang lalu
    // jadwalkan ulang dari data hasil impor (to-do + pengingat latihan).
    await resyncNotifications();
  }

  /// Impor mode **GABUNG**: daftar digabung tanpa duplikat, peta harian
  /// (makan/olahraga) digabung, sedangkan nilai tunggal (XP, streak, budget,
  /// pemasukan, profil, bulan tampil, status bumbu) tetap milik data app.
  /// XP/streak TIDAK dijumlahkan supaya tidak dobel.
  /// Data lama tetap dicadangkan ke `sv_v1_bak` seperti mode timpa.
  Future<void> mergeJson(Map<String, dynamic> j) async {
    await flushNow(); // `sv_v1_bak` = kondisi sebelum penggabungan
    final snapshot = jsonDecode(jsonEncode(toJson())) as Map<String, dynamic>;
    _preserveBackup = true;
    try {
      _mergeFrom(j);
    } catch (e) {
      debugPrint('[AppState] gabung gagal, rollback: $e');
      _preserveBackup = false;
      _clearAllData();
      await _applyJson(snapshot);
      await flushNow();
      rethrow;
    }
    await flushNow(); // tulis hasil gabung; `sv_v1_bak` tetap data lama
    _preserveBackup = false;
    await resyncNotifications();
  }

  static int _maxInt(Iterable<int> values) =>
      values.isEmpty ? 0 : values.reduce((a, b) => a > b ? a : b);

  /// Gabungkan isi file ke state saat ini (tanpa menghapus apa pun).
  void _mergeFrom(Map<String, dynamic> j) {
    // ---- transaksi keuangan ----
    final seenTxn = <String>{
      for (final t in txns) '${t.bln}|${t.hari}|${t.ket}|${t.jml}|${t.kat}',
    };
    var nextTxnId = _maxInt(txns.map((t) => t.id)) + 1;
    // Transaksi hasil gabung mendapat id baru; setoran celengan harus
    // menunjuk ke id yang baru itu.
    final moved = <int, int>{};
    for (final e in (j['txns'] as List? ?? const [])) {
      final t = Txn.fromJson(e as Map<String, dynamic>);
      final bln = t.bln.isEmpty ? selKey : t.bln;
      if (!seenTxn.add('$bln|${t.hari}|${t.ket}|${t.jml}|${t.kat}')) continue;
      moved[t.id] = nextTxnId;
      txns.add(Txn(nextTxnId++, t.hari, t.ket, t.jml, t.kat, bln: bln));
    }

    // ---- catatan makan ----
    final seenNote = <String>{
      for (final n in mealNotes) '${n.bln}|${n.hari}|${n.text}',
    };
    var nextNoteId = _maxInt(mealNotes.map((n) => n.id)) + 1;
    for (final e in (j['mealNotes'] as List? ?? const [])) {
      final n = MealNote.fromJson(e as Map<String, dynamic>);
      final bln = n.bln.isEmpty ? selKey : n.bln;
      if (!seenNote.add('$bln|${n.hari}|${n.text}')) continue;
      mealNotes.add(MealNote(nextNoteId++, n.hari, bln, n.text));
    }

    // ---- menu kustom (id string unik) ----
    final mealIds = <String>{for (final m in customMeals) m.id};
    for (final e in (j['customMeals'] as List? ?? const [])) {
      final m = CustomMeal.fromJson(e as Map<String, dynamic>);
      if (!mealIds.add(m.id)) continue;
      customMeals.add(m);
    }

    // ---- celengan (id unik) ----
    final savingIds = <int>{for (final d in savings) d.id};
    for (final e in (j['piano'] as List? ?? const [])) {
      final d = SavingEntry.fromJson(e as Map<String, dynamic>);
      // Pasangannya sudah ada di sini = setoran yang sama.
      if (d.txnId != 0 && !moved.containsKey(d.txnId)) continue;
      if (!savingIds.add(d.id)) continue;
      savings.add(d.copyWith(txnId: moved[d.txnId] ?? 0));
    }
    final g = j['goal'];
    if (!goal.isSet && g is Map) {
      goal = SavingGoal.fromJson(g.cast<String, dynamic>());
    }

    // ---- to-do (dedupe isi; id boleh bentrok karena dibuat ulang) ----
    final seenTodo = <String>{
      for (final t in todos) '${t.title}|${t.date}|${t.timeMin}|${t.cat}',
    };
    var nextTodoId = _maxInt(todos.map((t) => t.id)) + 1;
    for (final e in (j['todos'] as List? ?? const [])) {
      final t = SvTask.fromJson(e as Map<String, dynamic>);
      if (!seenTodo.add('${t.title}|${t.date}|${t.timeMin}|${t.cat}')) continue;
      todos.add(t.copyWith(id: nextTodoId++));
    }

    // ---- tracker rutinitas: gabung berdasarkan tanggal + judul ----
    final seenRoutine = <String>{
      for (final m in routineMarks) '${m.date}|${m.title}',
    };
    for (final e in (j['routineMarks'] as List? ?? const [])) {
      final m = RoutineMark.fromJson(e as Map<String, dynamic>);
      if (m.date.isEmpty || !seenRoutine.add('${m.date}|${m.title}')) continue;
      routineMarks.add(m);
    }

    // ---- peta harian: gabung, true menang ----
    void mergeMap(dynamic src, Map<String, bool> dst) {
      if (src is! Map) return;
      src.forEach((k, v) {
        final key = k.toString();
        if (v == true || !dst.containsKey(key)) dst[key] = v == true;
      });
    }

    final em = j['eatenM'];
    if (em is Map && em.isNotEmpty) {
      em.forEach((k, v) {
        final bucket = eatenM.putIfAbsent(k.toString(), () => <String, bool>{});
        mergeMap(v, bucket);
      });
    }
    final bm = j['boughtM'];
    if (bm is Map && bm.isNotEmpty) {
      bm.forEach((k, v) {
        final bucket = boughtM.putIfAbsent(
          k.toString(),
          () => <String, bool>{},
        );
        mergeMap(v, bucket);
      });
    }
    mergeMap(j['workout'], workoutDone);

    // ---- riwayat latihan (id unik) ----
    final logIds = <int>{for (final l in workoutLogs) l.id};
    for (final e in (j['workoutLogs'] as List? ?? const [])) {
      final l = WorkoutLog.fromJson(e as Map<String, dynamic>);
      if (l != null && logIds.add(l.id)) workoutLogs.add(l);
    }
    workoutLogs.sort((a, b) => b.id.compareTo(a.id));

    // ---- aktivitas GPS (id unik) ----
    final actIds = <String>{for (final a in activities) a.id};
    for (final e in (j['activities'] as List? ?? const [])) {
      if (e is! Map<String, dynamic>) continue;
      final a = GpsActivity.fromJson(e);
      if (a == null || !actIds.add(a.id)) continue;
      activities.add(a);
    }
    activities.sort((a, b) => b.start.compareTo(a.start));

    // ---- buku besar XP: simpan nilai terbesar per sumber ----
    final xc = j['xpClaimed'];
    if (xc is Map) {
      xc.forEach((k, v) {
        final key = k.toString();
        final val = v is int ? v : 0;
        final cur = xpClaimed[key] ?? 0;
        if (!xpClaimed.containsKey(key) || val > cur) xpClaimed[key] = val;
      });
    }
    // Nilai tunggal lain (xp, streak, budget, income, profil, bulan tampil,
    // status bumbu, combos) sengaja TIDAK diubah: data app yang menang.
  }

  // ---- meal ----
  int get eatenCount => eaten.length;
  int get boughtCount => bought.length;
  int eatIn(int paketIndex) {
    final h1 = paketIndex * 2 + 1, h2 = h1 + 1;
    var c = 0;
    for (var h = h1; h <= h2; h++) {
      for (var m = 1; m <= 3; m++) {
        if (eaten['e$h-$m'] == true) c++;
      }
    }
    return c;
  }

  /// Centang 1 tanggal kalender (0..3) di bulan tampil.
  int eatDay(int d) {
    var c = 0;
    for (var m = 1; m <= 3; m++) {
      if (eaten['e$d-$m'] == true) c++;
    }
    return c;
  }

  void addCustomMeal(CustomMeal meal) {
    customMeals.add(meal);
    unawaited(save());
    notifyListeners();
  }

  void deleteCustomMeal(String id) {
    customMeals.removeWhere((m) => m.id == id);
    unawaited(save());
    notifyListeners();
  }

  void toggleEat(String key) {
    eaten[key] = !(eaten[key] ?? false);
    if (eaten[key] == false) eaten.remove(key);
    unawaited(save());
  }

  void toggleBought(String key) {
    bought[key] = !(bought[key] ?? false);
    if (bought[key] == false) bought.remove(key);
    unawaited(save());
  }

  // ---- workout ----
  void toggleWork(String key) {
    workoutDone[key] = !(workoutDone[key] ?? false);
    if (workoutDone[key] == false) workoutDone.remove(key);
    unawaited(save());
  }

  /// Hapus semua centang latihan (fitur "Hapus Progres"). Idealnya
  /// terjadi otomatis saat rollover 00.00; permintaan manual TIDAK
  /// membuka kuota klaim XP harian (buku besar `xpClaimed` utuh).
  Future<void> resetWorkout() async {
    workoutDone.clear();
    await flushNow();
  }

  // ---- riwayat sesi latihan ----
  static const _maxLogs = 500;

  /// Kunci XP per jenis sesi: masing-masing sekali sehari.
  static (String, int) workoutXpOf(String plan) {
    if (plan == 'choice') return ('choice_plan', 60);
    if (plan.startsWith('fokus')) return ('sesi_fokus', 50);
    if (plan.startsWith('stretch')) return ('stretch', 20);
    return ('sesi_program', 60);
  }

  /// Simpan sesi yang selesai. XP hanya diberikan bila minimal separuh set
  /// dikerjakan. Mengembalikan XP yang didapat.
  Future<int> addWorkoutLog(WorkoutLog log) async {
    if (log.sets <= 0) return 0;
    workoutLogs.insert(0, log);
    if (workoutLogs.length > _maxLogs) {
      workoutLogs.removeRange(_maxLogs, workoutLogs.length);
    }
    var gained = 0;
    final (key, amount) = workoutXpOf(log.plan);
    if (log.sets * 2 >= log.totalSets && claimXp(key, amount)) gained = amount;
    recalculateStreak();
    await flushNow();
    return gained;
  }

  Future<void> deleteWorkoutLog(int id) async {
    final i = workoutLogs.indexWhere((l) => l.id == id);
    if (i < 0) return;
    AlarmAudio.playDelete();
    final gone = workoutLogs.removeAt(i);
    final (key, _) = workoutXpOf(gone.plan);
    // XP jenis sesi ini hanya bertahan bila masih ada sesi lain yang layak.
    final earned = workoutLogs.any(
      (l) =>
          l.date == todayKey &&
          l.sets * 2 >= l.totalSets &&
          workoutXpOf(l.plan).$1 == key,
    );
    if (gone.date == todayKey && !earned) _unclaimXp(key);
    recalculateStreak();
    await flushNow();
  }

  /// Kembalikan sesi yang baru dihapus (tombol Urungkan).
  Future<void> restoreWorkoutLog(WorkoutLog log) async {
    if (workoutLogs.any((l) => l.id == log.id)) return;
    workoutLogs
      ..add(log)
      ..sort((a, b) => b.id.compareTo(a.id));
    final (key, amount) = workoutXpOf(log.plan);
    if (log.date == todayKey && log.sets * 2 >= log.totalSets) {
      claimXp(key, amount);
    }
    recalculateStreak();
    await flushNow();
  }

  List<WorkoutLog> workoutLogsOn(String dateKey) => [
    for (final l in workoutLogs)
      if (l.date == dateKey) l,
  ];

  /// Sesi (bukan peregangan) sejak Senin minggu ini.
  List<WorkoutLog> get workoutLogsThisWeek {
    final monday = _mondayKey(DateTime.now());
    return [
      for (final l in workoutLogs)
        if (!l.isStretch && l.date.compareTo(monday) >= 0) l,
    ];
  }

  // ---- Choice Plan ----
  List<PlanItem> choicePlan(String focus) =>
      choicePlans[focus] ?? defaultChoice(focus);

  bool choiceEdited(String focus) => choicePlans.containsKey(focus);

  void setChoicePlan(String focus, List<PlanItem> items) {
    choicePlans[focus] = List.unmodifiable(items);
    notifyListeners();
    unawaited(save());
  }

  void resetChoicePlan(String focus) {
    choicePlans.remove(focus);
    notifyListeners();
    unawaited(save());
  }

  void setChoiceFocus(String focus) {
    choiceFocus = focus;
    notifyListeners();
    unawaited(save());
  }

  void setChoiceMinutes(int minutes) {
    choiceMinutes = minutes;
    notifyListeners();
    unawaited(save());
  }

  // ---- profil ----
  void setProfileName(String name) {
    final n = name.trim();
    profileName = n.length > 30 ? n.substring(0, 30) : n;
    notifyListeners();
    unawaited(save());
  }

  /// Foto profil (PNG kecil, base64) disimpan di kunci sendiri supaya setiap
  /// centang tugas tidak ikut menulis ulang gambarnya.
  static const avatarKey = 'sv_avatar_v1';

  static const coverKey = 'sv_cover_v1';

  Future<bool> setAvatar(Uint8List? png) {
    avatar = png;
    return _writeImage(avatarKey, png);
  }

  Future<bool> setCover(Uint8List? jpg) {
    cover = jpg;
    return _writeImage(coverKey, jpg);
  }

  Future<bool> _writeImage(String key, Uint8List? bytes) async {
    notifyListeners();
    try {
      final p = await SharedPreferences.getInstance();
      return bytes == null
          ? await p.remove(key)
          : await p.setString(key, base64Encode(bytes));
    } catch (e) {
      debugPrint('[AppState] gambar $key gagal disimpan: $e');
      return false;
    }
  }

  static Uint8List? _readImage(SharedPreferences p, String key) {
    try {
      final raw = p.getString(key);
      return raw == null || raw.isEmpty ? null : base64Decode(raw);
    } catch (_) {
      return null;
    }
  }

  // ---- keuangan ----
  // Bulan mengikuti `Txn.bln`. 'masuk' = pemasukan, 'tabungan' = dipindah ke
  // tabungan; selain itu belanja.
  int get totalOut =>
      txns.where((t) => t.isExpense).fold(0, (a, t) => a + t.jml);
  int get totalIn => txns.where((t) => t.isIncome).fold(0, (a, t) => a + t.jml);
  int txnByDay(int h) => txns
      .where((t) => t.bln == selKey && t.hari == h && t.isExpense)
      .fold(0, (a, t) => a + t.jml);
  int txnInByDay(int h) => txns
      .where((t) => t.bln == selKey && t.hari == h && t.isIncome)
      .fold(0, (a, t) => a + t.jml);
  List<Txn> get txnsSel => txns.where((t) => t.bln == selKey).toList();

  MoneyMonth moneyOf(int year, int month, {DateTime? now}) {
    final n = now ?? DateTime.now();
    final key = keyOf(year, month);
    final days = daysIn(year, month);
    final isCurrent = year == n.year && month == n.month;
    final past = year * 12 + month < n.year * 12 + n.month;
    final perDay = List<int>.filled(days, 0);
    final cats = <String, int>{};
    var spent = 0, received = 0, saved = 0;
    for (final t in txns) {
      if (t.bln != key) continue;
      if (t.isIncome) {
        received += t.jml;
      } else if (t.isSaving) {
        saved += t.jml;
      } else if (t.isWithdraw) {
        saved -= t.jml;
      } else {
        spent += t.jml;
        perDay[(t.hari.clamp(1, days)) - 1] += t.jml;
        final c = moneyCatOf(t.kat);
        cats[c] = (cats[c] ?? 0) + t.jml;
      }
    }
    return MoneyMonth(
      year: year,
      month: month,
      budget: budget,
      income: income,
      spent: spent,
      received: received,
      saved: saved,
      spentToday: isCurrent ? perDay[n.day - 1] : 0,
      day: isCurrent ? n.day : (past ? days : 0),
      isCurrent: isCurrent,
      byCategory: cats,
      perDay: perDay,
    );
  }

  MoneyMonth get moneyNow {
    final n = DateTime.now();
    return moneyOf(n.year, n.month, now: n);
  }

  MoneyMonth get moneySel => moneyOf(calYear, calMonth);

  /// Uang pegangan bulan berjalan & sisa budget bulan berjalan.
  int get sisa => moneyNow.onHand;
  int get sisaBudget => moneyNow.budgetLeft;

  /// Bulan tujuan transaksi baru & tanggal bawaannya: hari ini bila bulan
  /// yang tampil adalah bulan berjalan, selain itu tanggal 1.
  int get _defaultDay {
    final n = DateTime.now();
    return calYear == n.year && calMonth == n.month ? n.day : 1;
  }

  /// Mengembalikan id Txn yang dibuat (untuk pelacakan, mis. pembelian bumbu).
  Future<int> addTxn(
    String ket,
    int jml, {
    int? hari,
    String kat = 'makan',
    bool notify = true,
    String? bln,
  }) async {
    var id = DateTime.now().millisecondsSinceEpoch;
    // Dua catatan di milidetik yang sama tidak boleh berbagi id: menghapus
    // yang satu akan ikut menghapus yang lain.
    while (txns.any((t) => t.id == id)) {
      id++;
    }
    txns.insert(
      0,
      Txn(id, hari ?? _defaultDay, ket, jml, kat, bln: bln ?? selKey),
    );
    recalculateStreak();
    await flushNow(); // transaksi keuangan: tulis segera, jangan ditunda
    return id;
  }

  /// Ubah transaksi yang sudah tercatat. Setoran tabungan ikut menyesuaikan
  /// nominal, tanggal, dan catatannya di celengan.
  Future<void> updateTxn(
    int id, {
    required String ket,
    required int jml,
    required int hari,
    required String kat,
  }) async {
    final i = txns.indexWhere((t) => t.id == id);
    if (i < 0) return;
    final old = txns[i];
    final keep = old.isSaving || old.isWithdraw ? old.kat : kat;
    txns[i] = Txn(id, hari, ket, jml, keep, bln: old.bln);
    final d = savings.indexWhere((p) => p.txnId == id);
    if (d >= 0) {
      final ym = old.bln.split('-').map(int.parse).toList();
      savings[d] = savings[d].copyWith(
        amt: old.isWithdraw ? -jml : jml,
        date: '$hari-${ym[1]}-${ym[0]}',
        note: ket,
      );
    }
    await flushNow();
  }

  /// Kembalikan transaksi yang baru dihapus (tombol Urungkan).
  Future<void> restoreTxn(Txn t, {SavingEntry? deposit}) async {
    if (txns.any((x) => x.id == t.id)) return;
    txns.insert(0, t);
    if (deposit != null) savings.add(deposit);
    if (txnsLoggedToday.contains(t)) {
      if (t.isSaving) claimXp('tabung', 20);
      if (t.isIncome || t.isExpense) claimXp('catat_uang', 15);
    }
    recalculateStreak();
    await flushNow();
  }

  /// Catatan uang BERTANGGAL hari ini, terlepas dari bulan yang sedang
  /// dibuka di halaman Uang.
  List<Txn> get txnsToday {
    final n = DateTime.now();
    final key = keyOf(n.year, n.month);
    return [
      for (final t in txns)
        if (t.hari == n.day && t.bln == key) t,
    ];
  }

  /// Catatan uang yang DIBUAT hari ini (tanggal belanjanya boleh lampau).
  List<Txn> get txnsLoggedToday => [
    for (final t in txns)
      if (t.id > 1000000000000 &&
          _dKey(DateTime.fromMillisecondsSinceEpoch(t.id)) == todayKey)
        t,
  ];

  /// Hapus Txn + sinkronkan state yang bergantung padanya (anti ORPHAN_LATCH).
  Future<void> delTxn(int id, {bool playSound = true}) async {
    txns.removeWhere((t) => t.id == id);
    savings.removeWhere((d) => d.txnId != 0 && d.txnId == id);
    if (id == bumbuTxnId && bumbuTxnId != -1) {
      bumbuTxnId = -1;
      bumbuFin = false;
      bumbuStock = false;
    }
    if (id == berasTxnId && berasTxnId != -1) {
      berasTxnId = -1;
      berasFin = false;
      bumbuBeras = false;
    }
    final left = txnsLoggedToday;
    if (!left.any((t) => t.isSaving)) _unclaimXp('tabung');
    if (!left.any((t) => t.isIncome || t.isExpense)) _unclaimXp('catat_uang');
    recalculateStreak();
    if (playSound) AlarmAudio.playDelete();
    await flushNow();
  }

  /// Hapus catatan satu bulan saja (termasuk setoran celengan pasangannya).
  Future<void> clearMonth(String bln) async {
    for (final id in [
      for (final t in txns)
        if (t.bln == bln) t.id,
    ]) {
      await delTxn(id, playSound: false);
    }
    AlarmAudio.playDelete();
  }

  Future<void> clearTxns() async {
    txns.clear();
    savings.removeWhere((d) => d.txnId != 0);
    // Hapus semua = semua status pembelian ikut reset (anti ORPHAN_LATCH).
    bumbuStock = false;
    bumbuBeras = false;
    bumbuFin = false;
    berasFin = false;
    bumbuTxnId = -1;
    berasTxnId = -1;
    _unclaimXp('tabung');
    _unclaimXp('catat_uang');
    recalculateStreak();
    AlarmAudio.playDelete();
    await flushNow();
  }

  // ---- catatan menu luar template (opsional, boleh >3 per hari) ----
  List<MealNote> notesByDay(int h) =>
      mealNotes.where((n) => n.bln == selKey && n.hari == h).toList();

  Future<void> addNote(int hari, String text) async {
    final t = text.trim();
    if (t.isEmpty || hari < 1) return;
    mealNotes.add(
      MealNote(DateTime.now().millisecondsSinceEpoch, hari, selKey, t),
    );
    await save();
  }

  Future<void> delNote(int id) async {
    mealNotes.removeWhere((n) => n.id == id);
    AlarmAudio.playDelete();
    await save();
  }

  // ---- booster harian per tanggal (opsional) ----
  bool hasBoosterDay(int h) => txns.any(
    (t) =>
        t.bln == selKey &&
        t.hari == h &&
        t.kat == 'protein' &&
        t.ket.startsWith('Booster harian'),
  );

  Future<void> toggleBoosterDay(int h) async {
    final i = txns.indexWhere(
      (t) =>
          t.bln == selKey &&
          t.hari == h &&
          t.kat == 'protein' &&
          t.ket.startsWith('Booster harian'),
    );
    if (i >= 0) {
      txns.removeAt(i);
      await flushNow();
    } else {
      await addTxn(
        'Booster harian (±Rp10.900)',
        10900,
        hari: h,
        kat: 'protein',
      );
    }
  }

  // ---- bumbu ----
  /// Bulan ("yyyy-MM") tempat Txn id tercatat, null bila tidak ada.
  String? monthOfTxn(int id) {
    if (id == -1) return null;
    for (final t in txns) {
      if (t.id == id) return t.bln.isEmpty ? null : t.bln;
    }
    return null;
  }

  /// Perbaikan yatim: fin=true tapi record hilang. Coba adopsi record
  /// lama berdasar keterangan; bila tak ada, reset ke belum-beli.
  /// Mengembalikan true bila ada yang berubah. [isBumbu]=true untuk bumbu.
  bool _repairOne(bool isBumbu) {
    final fin = isBumbu ? bumbuFin : berasFin;
    if (!fin) return false;
    var id = isBumbu ? bumbuTxnId : berasTxnId;
    if (id != -1 && txns.any((t) => t.id == id)) return false;
    final ket = isBumbu ? 'Stok bumbu lengkap' : 'Beras 10kg tambahan';
    Txn? found;
    for (final t in txns) {
      if (t.ket.startsWith(ket)) {
        found = t;
        break;
      }
    }
    if (found != null) {
      if (isBumbu) {
        bumbuTxnId = found.id;
      } else {
        berasTxnId = found.id;
      }
      return true;
    }
    if (isBumbu) {
      bumbuTxnId = -1;
      bumbuFin = false;
      bumbuStock = false;
    } else {
      berasTxnId = -1;
      berasFin = false;
      bumbuBeras = false;
    }
    return true;
  }

  /// Dipanggil tombol "+" sebelum lompat ke Keuangan: pastikan record ada,
  /// bila yatim perbaiki dulu. Mengembalikan bulan record atau null.
  Future<String?> resolveBumbuMonth(bool isBumbu) async {
    _repairOne(isBumbu);
    final id = isBumbu ? bumbuTxnId : berasTxnId;
    final m = monthOfTxn(id);
    await save();
    return m;
  }

  Future<void> buyBumbu() async {
    bumbuStock = true;
    if (!bumbuFin) {
      bumbuFin = true;
      bumbuTxnId = await addTxn(
        'Stok bumbu lengkap (garam+gula+bawang)',
        31000,
        kat: 'lain',
      );
      return;
    }
    await save();
  }

  Future<void> buyBeras() async {
    bumbuBeras = true;
    if (!berasFin) {
      berasFin = true;
      berasTxnId = await addTxn(
        'Beras 10kg tambahan',
        150000,
        kat: 'lain',
      );
      return;
    }
    await save();
  }

  // ---- celengan ----
  int get _savingRaw => savings.fold(0, (a, d) => a + d.amt);

  /// Isi celengan sekarang. Tidak pernah tampil minus.
  int get savingTotal => _savingRaw < 0 ? 0 : _savingRaw;
  int get savingLeft =>
      goal.target > savingTotal ? goal.target - savingTotal : 0;
  bool get savingReached => goal.isSet && savingTotal >= goal.target;

  /// 0 sampai 1; 0 bila targetnya belum ditentukan.
  double get savingFrac =>
      goal.isSet ? (savingTotal / goal.target).clamp(0.0, 1.0) : 0;

  /// Target yang sudah dituntaskan (celengan dipecahkan saat penuh).
  int get goalsDone => savings.where((d) => d.done).length;

  /// Riwayat, terbaru di atas.
  List<SavingEntry> get savingLog => List.of(savings)
    ..sort((a, b) {
      final x = a.day, y = b.day;
      final c = x == null || y == null ? 0 : y.compareTo(x);
      return c != 0 ? c : b.id.compareTo(a.id);
    });

  /// Boleh tidaknya [entry] dihapus (atau diubah jadi [amt]) tanpa membuat isi
  /// celengan minus karena uangnya sudah telanjur diambil.
  bool savingAllows(SavingEntry entry, {int amt = 0}) =>
      amt >= entry.amt || _savingRaw - entry.amt + amt >= 0;

  SavingEntry? savingOfTxn(int txnId) {
    for (final d in savings) {
      if (d.txnId != 0 && d.txnId == txnId) return d;
    }
    return null;
  }

  Future<void> setGoal(SavingGoal g) async {
    goal = g;
    notifyListeners();
    await flushNow();
  }

  /// Masukkan uang ke celengan. Selalu tercatat juga di halaman Uang sebagai
  /// tabungan, supaya uang pegangan ikut berkurang.
  Future<SavingEntry?> depositSaving(
    int amt, {
    String note = 'Tabungan',
    DateTime? on,
  }) => _moveSaving(amt, note, 'tabungan', on);

  /// Ambil uang dari celengan. [toCash] = kembali ke uang pegangan; kalau
  /// tidak, uangnya langsung dipakai dan tidak menyentuh budget belanja.
  Future<SavingEntry?> withdrawSaving(
    int amt, {
    required bool toCash,
    String note = '',
  }) async {
    if (amt <= 0 || amt > savingTotal) return null;
    if (toCash) {
      return _moveSaving(
        amt,
        note.isEmpty ? 'Ambil tabungan' : note,
        'ambil',
        null,
      );
    }
    final n = DateTime.now();
    final e = SavingEntry(
      math.max(n.millisecondsSinceEpoch, _maxInt(savings.map((d) => d.id)) + 1),
      -amt,
      '${n.day}-${n.month}-${n.year}',
      note: note.isEmpty ? 'Dipakai' : note,
      done: savingReached && amt >= goal.target,
    );
    savings.add(e);
    await flushNow();
    return e;
  }

  Future<SavingEntry?> _moveSaving(
    int amt,
    String note,
    String kat,
    DateTime? on,
  ) async {
    if (amt <= 0) return null;
    final n = on ?? DateTime.now();
    final id = await addTxn(
      note,
      amt,
      hari: n.day,
      kat: kat,
      bln: keyOf(n.year, n.month),
    );
    final e = SavingEntry(
      math.max(id + 1, _maxInt(savings.map((d) => d.id)) + 1),
      kat == 'ambil' ? -amt : amt,
      '${n.day}-${n.month}-${n.year}',
      txnId: id,
      note: note,
    );
    savings.add(e);
    if (kat == 'tabungan') claimXp('tabung', 20);
    await flushNow();
    return e;
  }

  /// Hapus satu gerakan beserta catatan uangnya. False bila isinya akan minus.
  Future<bool> deleteSaving(int id) async {
    final i = savings.indexWhere((d) => d.id == id);
    if (i < 0 || !savingAllows(savings[i])) return false;
    final d = savings[i];
    if (d.txnId != 0 && txns.any((t) => t.id == d.txnId)) {
      await delTxn(d.txnId);
    } else {
      savings.removeAt(i);
      AlarmAudio.playDelete();
      await flushNow();
    }
    return true;
  }

  Future<void> restoreSaving(SavingEntry d, Txn? t) async {
    if (savings.any((x) => x.id == d.id)) return;
    if (t != null) return restoreTxn(t, deposit: d);
    savings.add(d);
    await flushNow();
  }

  // ---- To-Do Harian (port aplikasi web "Hari") ----
  // XP tuntas lewat buku besar `todo_<id>_<tanggal>`: centang = +xp,
  // batal = mengembalikan xp hari itu; klaim tidak bisa digandakan.

  static String _dKey(DateTime n) =>
      '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';

  /// Tanggal efektif tugas. Data lama menyimpan "hari ini" sebagai kosong;
  /// yang sudah selesai ikut tanggal selesainya, bukan hari ini terus.
  String dateOf(SvTask t) => t.date.isNotEmpty
      ? t.date
      : t.done && t.doneAt.isNotEmpty
      ? t.doneAt
      : todayKey;

  /// Tugas selalu disimpan dengan tanggal pasti, supaya "hari ini" tidak
  /// ikut bergeser setiap tengah malam.
  SvTask _dated(SvTask t) => t.date.isEmpty ? t.copyWith(date: dateOf(t)) : t;

  /// Tugas aktif (belum selesai) untuk tanggal tertentu, terurut:
  /// berjam dulu, tanpa jam di belakangan, lalu prioritas tertinggi.
  List<SvTask> todosForDate(String key) {
    final l = todos.where((t) => !t.done && dateOf(t) == key).toList()
      ..sort((a, b) {
        final ta = a.timeMin < 0 ? 1 : 0, tb = b.timeMin < 0 ? 1 : 0;
        if (ta != tb) return ta - tb;
        if (a.timeMin != b.timeMin) return a.timeMin - b.timeMin;
        return b.pri - a.pri;
      });
    return l;
  }

  List<SvTask> get todosOpenToday => todosForDate(todayKey);

  /// 3 tugas paling depan untuk kartu dashboard.
  List<SvTask> get todosNextToday => todosOpenToday.take(3).toList();

  /// Selesai hari ini (untuk ring & kartu dashboard).
  List<SvTask> get todosDoneToday =>
      todos.where((t) => t.done && t.doneAt == todayKey).toList();

  /// Tembakan-banner-in-app per tugas+jam (setiap sesi; dihapus saat
  /// rollover tengah malam). Notifikasi sistem adalah jalur utama;
  /// banner hanya fallback bila plugin/izin tidak tersedia.
  final Set<String> todoFiredInApp = {};

  /// Tugas ber-pengingat yang jatuh tempo sekarang dan belum ditampilkan
  /// sebagai banner in-app pada jam ini. Menandai sekaligus getter.
  SvTask? popDueTodoReminder() {
    final n = DateTime.now();
    final nowMin = n.hour * 60 + n.minute;
    for (final t in todosOpenToday) {
      if (!t.reminder || t.timeMin < 0 || t.timeMin > nowMin) continue;
      final key = 'todo_${t.id}-${t.timeMin}';
      if (todoFiredInApp.contains(key)) continue;
      todoFiredInApp.add(key);
      return t;
    }
    return null;
  }

  /// Kirim sinkronisasi jadwal OS (awaitable).
  Future<void> _syncNotifFuture(SvTask t) {
    return TodoNotif.sync(
      id: t.id,
      title: t.title,
      note: t.note,
      dateKey: dateOf(t),
      timeMin: t.timeMin,
      reminder: t.reminder,
      done: t.done,
      sound: t.sound,
      alarm: t.alarm,
      repeat: t.repeat,
    );
  }

  /// Kirim sinkronisasi jadwal OS (fire-and-forget).
  void _syncNotif(SvTask t) {
    unawaited(_syncNotifFuture(t));
  }

  Future<void> addTodo(SvTask t) async {
    todos.add(_dated(t));
    await save();
    _syncNotif(_dated(t));
  }

  Future<void> updateTodo(SvTask t) async {
    final i = todos.indexWhere((x) => x.id == t.id);
    if (i < 0) return;
    todos[i] = _dated(t);
    await save();
    _syncNotif(todos[i]);
  }

  Future<void> deleteTodo(int id) async {
    todos.removeWhere((t) => t.id == id);
    _unclaimXp('todo_${id}_$todayKey');
    recalculateStreak();
    AlarmAudio.playDelete();
    await save();
    unawaited(TodoNotif.cancel(id));
  }

  /// Tugas belum selesai dari hari-hari sebelumnya (bukan yang berulang:
  /// itu sudah melahirkan jadwal barunya sendiri).
  List<SvTask> get leftovers => [
    for (final t in todos)
      if (!t.done && t.repeat.isEmpty && dateOf(t).compareTo(todayKey) < 0) t,
  ];

  /// Lewati satu tanggal dari tugas berulang; serinya tetap jalan.
  /// Mengembalikan id jadwal berikutnya yang dibuat (untuk Urungkan).
  Future<int> skipTodo(int id) async {
    final i = todos.indexWhere((t) => t.id == id);
    if (i < 0) return 0;
    final next = _spawnNextOccurrence(todos[i]);
    await deleteTodo(id);
    return next;
  }

  /// Ubah tugas berulang untuk satu tanggal saja: tanggal ini menjadi tugas
  /// biasa, sedangkan serinya berlanjut dengan isi yang lama.
  Future<void> updateTodoOnce(SvTask t) async {
    final i = todos.indexWhere((x) => x.id == t.id);
    if (i < 0) return;
    _spawnNextOccurrence(todos[i]);
    await updateTodo(t.copyWith(repeat: '', seriesId: 0, monthDay: 0));
  }

  /// Pulihkan hasil undo hapus: kembalikan tugas ke posisi semula.
  Future<void> restoreTodo(int index, SvTask t) async {
    final i = index.clamp(0, todos.length);
    todos.insert(i, t);
    if (t.done && t.doneAt == todayKey && t.xp > 0) {
      claimXp('todo_${t.id}_$todayKey', t.xp);
    }
    recalculateStreak();
    await save();
    _syncNotif(t);
  }

  /// Centang / batalkan tugas. Bonus XP hanya sekali per tugas per hari.
  Future<void> toggleTodo(int id) async {
    final i = todos.indexWhere((t) => t.id == id);
    if (i < 0) return;
    final t = todos[i];
    if (t.done) {
      todos[i] = t.copyWith(done: false, doneAt: '');
      final day = t.doneAt.isEmpty ? todayKey : t.doneAt;
      routineMarks.removeWhere(
        (m) => m.taskId == t.id && m.date == day && m.title == t.title,
      );
      // Batalkan juga salinan berikutnya dari seri yang sama supaya tidak
      // ada dua tugas berulang aktif setelah centang dibatalkan.
      final series = t.seriesId == 0 ? t.id : t.seriesId;
      final removed = <int>{};
      for (final x in todos) {
        // Tugas sekali jalan yang dilepas dari serinya tidak boleh
        // menyeret jadwal berulang asalnya.
        if (t.repeat.isEmpty) break;
        // Membatalkan centang tanggal lampau tidak boleh menghapus jadwal
        // hari ini.
        if (dateOf(t).compareTo(todayKey) < 0) break;
        if (x.done || x.seriesId != series) continue;
        if (dateOf(x).compareTo(dateOf(t)) <= 0) continue;
        removed.add(x.id);
      }
      todos.removeWhere((x) => removed.contains(x.id));
      for (final rid in removed) {
        unawaited(TodoNotif.cancel(rid));
      }
      final src = 'todo_${t.id}_$todayKey';
      if (xpClaimed.containsKey(src)) {
        xpClaimed.remove(src);
        removeXp(t.xp);
      } else if (day != todayKey && t.xp > 0) {
        // Buku besar XP dikosongkan tiap tengah malam. Tanpa ini, tugas
        // kemarin bisa dibatalkan lalu dicentang lagi untuk XP kedua.
        removeXp(t.xp);
      }
      await save();
    } else {
      todos[i] = t.copyWith(done: true, doneAt: todayKey);
      if (t.xp > 0) claimXp('todo_${t.id}_$todayKey', t.xp);
      if (t.routine) _addRoutineMark(t, todayKey);
      if (t.repeat.isNotEmpty) _spawnNextOccurrence(t);
      await save();
    }
    recalculateStreak();
    _syncNotif(todos[i]);
  }

  /// Dipakai layar alarm: tandai tugas tuntas dan pastikan rutinitas tercatat.
  /// Alarm yang diselesaikan selalu masuk tracker bulanan, meskipun switch
  /// "Rutinitas bulanan" di editor sedang dimatikan.
  Future<void> completeTodoFromAlarm(int id) async {
    final i = todos.indexWhere((t) => t.id == id);
    if (i < 0) return;
    if (!todos[i].done) {
      await toggleTodo(id);
    }
    _addRoutineMark(todos[i], todayKey);
    await flushNow();
  }

  /// Jika user menutup/menolak alarm berulang tanpa menekan "Selesaikan",
  /// pastikan jadwal pengulangan berikutnya tetap dibuat agar alarm besok tidak hilang.
  Future<void> dismissTodoFromAlarm(int id) async {
    final i = todos.indexWhere((t) => t.id == id);
    if (i < 0) return;
    final t = todos[i];
    if (t.repeat.isNotEmpty) {
      _spawnNextOccurrence(t);
      await flushNow();
    }
  }

  void _addRoutineMark(SvTask t, String date) {
    routineMarks.removeWhere(
      (m) => m.date == date && m.taskId == t.id && m.title == t.title,
    );
    routineMarks.add(RoutineMark(date: date, taskId: t.id, title: t.title));
  }

  /// Jumlah hari berbeda yang punya rutinitas tuntas pada bulan `yyyy-MM`.
  int routineDaysIn(String monthKey) => routineMarks
      .where((m) => m.date.startsWith(monthKey))
      .map((m) => m.date)
      .toSet()
      .length;

  List<RoutineMark> routineMarksIn(String monthKey) {
    final l = routineMarks.where((m) => m.date.startsWith(monthKey)).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    return l;
  }

  /// Tanggal berikutnya untuk tugas berulang (selalu setelah hari ini).
  /// [fromToday] dipakai saat pergantian hari: tugas kemarin yang terlewat
  /// harus muncul HARI INI, bukan melompat ke besok.
  DateTime? _nextRepeatDate(SvTask t, {bool fromToday = false}) {
    final today = DateTime.now();
    final start = DateTime(today.year, today.month, today.day);
    var base = DateTime.tryParse(dateOf(t)) ?? start;
    base = DateTime(base.year, base.month, base.day);
    switch (t.repeat) {
      case 'harian':
        if (fromToday && base.isBefore(start)) {
          base = start;
        } else if (!base.isAfter(start)) {
          base = start.add(const Duration(days: 1));
        } else {
          base = base.add(const Duration(days: 1));
        }
      case 'mingguan':
        // Pertahankan hari-dalam-minggu asli (mis. Selasa tetap Selasa).
        if (!base.isAfter(start)) {
          final daysBehind = start.difference(base).inDays;
          final weeks = fromToday && daysBehind > 0
              ? (daysBehind / 7).ceil()
              : (daysBehind ~/ 7) + 1;
          base = base.add(Duration(days: 7 * weeks));
        } else {
          base = base.add(const Duration(days: 7));
        }
      case 'bulanan':
        final origDay = t.monthDay > 0 ? t.monthDay : base.day;
        var y = base.year;
        var m = base.month;
        do {
          m += 1;
          if (m > 12) {
            m = 1;
            y += 1;
          }
          final last = DateTime(y, m + 1, 0).day;
          base = DateTime(y, m, origDay.clamp(1, last));
        } while (fromToday ? base.isBefore(start) : !base.isAfter(start));
      default:
        return null;
    }
    return DateTime(base.year, base.month, base.day);
  }

  /// Buat salinan tugas berulang untuk tanggal berikutnya. Tidak dobel:
  /// bila seri sudah punya tugas aktif pada tanggal itu, lewati.
  /// Mengembalikan id salinan baru, atau 0 bila tidak ada yang dibuat.
  int _spawnNextOccurrence(SvTask t, {bool fromToday = false}) {
    final next = _nextRepeatDate(t, fromToday: fromToday);
    if (next == null) return 0;
    final series = t.seriesId == 0 ? t.id : t.seriesId;
    final nextKey = _dKey(next);
    final exists = todos.any(
      (x) =>
          !x.done &&
          x.id != t.id &&
          x.seriesId == series &&
          // Sudah ada jadwal berikutnya (tanggal mana pun): jangan dobel.
          dateOf(x).compareTo(dateOf(t)) > 0 &&
          x.repeat == t.repeat,
    );
    if (exists) return 0;
    final id = _maxInt(todos.map((x) => x.id)) + 1;
    final copy = SvTask(
      id: id,
      title: t.title,
      note: t.note,
      cat: t.cat,
      pri: t.pri,
      date: nextKey,
      timeMin: t.timeMin,
      reminder: t.reminder,
      sound: t.sound,
      repeat: t.repeat,
      alarm: t.alarm,
      routine: t.routine,
      seriesId: series,
      monthDay: t.repeat == 'bulanan'
          ? (t.monthDay > 0
                ? t.monthDay
                : (DateTime.tryParse(dateOf(t)) ?? next).day)
          : 0,
      xp: t.xp,
    );
    todos.add(copy);
    _syncNotif(copy);
    return id;
  }

  /// Tunda pengingat T menit dari SEKARANG (jam tugas ikut maju).
  Future<void> snoozeTodo(int id, {int minutes = 10}) async {
    final i = todos.indexWhere((t) => t.id == id);
    if (i < 0) return;
    final n = DateTime.now().add(Duration(minutes: minutes));
    final t = todos[i];
    // Jangan ubah jam asli pada tugas berulang agar alarm besok tetap di jam semula.
    if (t.repeat.isNotEmpty) {
      _spawnNextOccurrence(t);
      await flushNow();
    }
    await TodoNotif.sync(
      id: t.id,
      title: t.title,
      note: t.note,
      dateKey: _dKey(n),
      timeMin: n.hour * 60 + n.minute,
      reminder: true,
      done: false,
      sound: t.sound,
      alarm: t.alarm,
      repeat: t.repeat,
    );
  }

  /// Empat tugas contoh saat pertama kali aplikasi dibuka.
  /// HARUS list biasa (growable): list `const` menyebabkan
  /// toggleTodo/addTodo gagal ("indexed set" unsupported).
  static List<SvTask> defaultTodos() => [
    const SvTask(
      id: 1,
      title: 'Jalan pagi 20 menit',
      note: 'Keliling kompleks, lalu minum air.',
      cat: 'Kesehatan',
      pri: 1,
      timeMin: 6 * 60 + 30,
    ),
    SvTask(
      id: 2,
      title: 'Isi kalender makan hari ini',
      note: 'Cek menu protein di halaman Planning.',
      cat: 'Pribadi',
      pri: 0,
      timeMin: 8 * 60,
    ),
    SvTask(
      id: 3,
      title: 'Latihan sesi fokus utama',
      note: 'Sesuai jadwal hari ini, sesuaikan set & reps.',
      cat: 'Kesehatan',
      pri: 2,
      timeMin: 16 * 60 + 30,
    ),
    SvTask(
      id: 4,
      title: 'Catat pengeluaran hari ini',
      note: 'Jajan, transport, belanja dapur.',
      cat: 'Pekerjaan',
      pri: 0,
    ),
  ];

  // ---- OTA sync (PRD 1A: Lokal -> Remote -> User Overrides) ----
  // 'lokal' = URL placeholder, pakai data.dart | 'ok' = remote dipakai |
  // 'gagal' = fetch gagal, tetap pakai data lokal. User overrides TIDAK ditimpa.
  String syncStatus = 'lokal';
  DateTime? lastSync;

  Future<void> syncData() async {
    if (DATA_URL.contains('ganti-dengan-url')) {
      syncStatus = 'lokal';
      return;
    }
    try {
      final res = await http
          .get(Uri.parse(DATA_URL))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) {
        syncStatus = 'gagal';
        notifyListeners();
        return;
      }
      _applyRemote(jsonDecode(res.body) as Map<String, dynamic>);
      lastSync = DateTime.now();
      syncStatus = 'ok';
      notifyListeners();
    } catch (_) {
      syncStatus = 'gagal';
      notifyListeners();
    }
  }

  void _applyRemote(Map<String, dynamic> j) {
    final pola = j['pola'];
    if (pola is List && pola.isNotEmpty) {
      final m = <String, Pola>{};
      for (final e in pola) {
        final p = Pola.fromJson(e as Map<String, dynamic>);
        if (p.k.isNotEmpty) m[p.k] = p;
      }
      if (m.length >= 7) {
        POLA.clear();
        POLA.addAll(m);
      }
    }
    final macro = j['macro'];
    if (macro is Map && macro.length >= 7) {
      final m = <String, Macro>{};
      macro.forEach(
        (k, v) => m[k.toString()] = Macro.fromJson(
          (v as Map).cast<String, dynamic>(),
        ),
      );
      MACRO_PAKET.clear();
      MACRO_PAKET.addAll(m);
    }
    final booster = j['booster'];
    if (booster is List && booster.isNotEmpty) {
      final l = booster
          .map((e) => BoosterItem.fromJson(e as Map<String, dynamic>))
          .toList();
      BOOSTER_ITEM
        ..clear()
        ..addAll(l);
    }
    final combos = j['combos'];
    if (combos is List && combos.isNotEmpty) {
      DEFAULT_COMBOS
        ..clear()
        ..addAll(combos.map((e) => Combo.fromJson(e as Map<String, dynamic>)));
    }
  }

  // ---- combos ----
  int comboCost(List<String> polas) =>
      polas.fold(0, (a, k) => a + (POLA[k]?.b ?? 0));

  Future<void> saveCombo(String name, List<String> polas, String note) async {
    combos.add(Combo(DateTime.now().millisecondsSinceEpoch, name, polas, note));
    await save();
  }

  Future<void> delCombo(int id) async {
    combos.removeWhere((c) => c.id == id);
    AlarmAudio.playDelete();
    await save();
  }
}

class UI {
  static String toast = '';
  static void msg(String m) {
    toast = m;
  }
}

void msg(String m) => UI.msg(m);
