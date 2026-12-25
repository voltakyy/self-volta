// Pustaka gerakan, program mingguan, dan hitungan durasi/kalori latihan.
// Dipakai bersama oleh halaman Latihan, Choice Plan, dan layar sesi, supaya
// satu gerakan selalu punya nama, peraga, dan petunjuk yang sama.

enum MoveGroup {
  push('Dorong', 'Dada, bahu, trisep'),
  pull('Tarik', 'Punggung, bisep'),
  legs('Kaki', 'Paha, bokong, betis'),
  core('Perut', 'Perut dan punggung bawah'),
  mobility('Peregangan', 'Sendi dan otot kaku');

  final String label, muscles;
  const MoveGroup(this.label, this.muscles);
}

class WorkoutMove {
  final String id, name, muscle, art, cue;
  final MoveGroup group;
  final int sets;

  /// Repetisi per set; 0 bila gerakan memakai waktu ([secs]).
  final int reps;
  final int secs;
  final int rest;
  final bool perSide;
  const WorkoutMove(
    this.id,
    this.name,
    this.muscle,
    this.art,
    this.group,
    this.cue, {
    this.sets = 3,
    this.reps = 0,
    this.secs = 0,
    this.rest = 60,
    this.perSide = false,
  });
}

const kMoves = <WorkoutMove>[
  // --- dorong
  WorkoutMove('pushup', 'Push up', 'Dada dan trisep', 'pushup', MoveGroup.push,
      'Tubuh lurus dari kepala ke tumit. Siku 45 derajat dari badan, turun 2 detik, dorong 1 detik.', reps: 12),
  WorkoutMove('pushup_slow', 'Push up lambat', 'Dada dan trisep', 'pushup', MoveGroup.push,
      'Turun dalam hitungan 3 detik, tahan setengah detik di bawah, lalu dorong cepat.', reps: 10),
  WorkoutMove('diamond', 'Diamond push up', 'Trisep dan dada tengah', 'pushup', MoveGroup.push,
      'Ibu jari dan telunjuk membentuk segitiga tepat di bawah dada. Siku rapat ke badan.', reps: 8),
  WorkoutMove('wide', 'Push up lebar', 'Dada luar', 'pushup', MoveGroup.push,
      'Tangan lebih lebar dari bahu. Rasakan dada meregang di posisi bawah.', reps: 10),
  WorkoutMove('decline', 'Decline push up', 'Dada atas dan bahu', 'decline', MoveGroup.push,
      'Kaki di kursi atau kasur yang tidak bergeser. Perut dikunci, pinggang tidak melorot.', reps: 8),
  WorkoutMove('pike', 'Pike push up', 'Bahu', 'pike', MoveGroup.push,
      'Pinggul tinggi membentuk huruf V terbalik. Turunkan kepala ke depan di antara dua tangan.', reps: 6),
  WorkoutMove('dip', 'Dip kursi', 'Trisep dan bahu', 'dip', MoveGroup.push,
      'Punggung dekat dengan tepi kursi. Turun sampai siku 90 derajat, jangan lebih rendah.', reps: 10, rest: 45),
  // --- tarik
  WorkoutMove('pull_close', 'Pull up rapat', 'Punggung dan bisep', 'pullup', MoveGroup.pull,
      'Pakai kusen beton atau palang kuat, alasi handuk. Tarik dagu melewati palang tanpa mengayun.', reps: 4, rest: 90),
  WorkoutMove('pull_wide', 'Pull up lebar', 'Sayap punggung', 'pullwide', MoveGroup.pull,
      'Genggaman lebih lebar dari bahu. Tarik siku ke arah pinggul, turun pelan 3 detik.', reps: 4, rest: 90),
  WorkoutMove('chin', 'Chin up', 'Bisep dan sayap bawah', 'pullup', MoveGroup.pull,
      'Telapak menghadap wajah. Turun sampai lengan lurus, tanpa sentakan.', reps: 5, rest: 90),
  WorkoutMove('row', 'Tarikan meja', 'Punggung tengah', 'row', MoveGroup.pull,
      'Pegang tepi meja yang kokoh, tarik dada mendekati meja sambil meremas belikat.', reps: 10),
  WorkoutMove('shrug', 'Gantung belikat', 'Belikat dan bahu', 'shrug', MoveGroup.pull,
      'Lengan tetap lurus. Hanya belikat yang turun dan naik.', reps: 10, rest: 45),
  WorkoutMove('prone', 'Prone butterfly', 'Bahu belakang dan postur', 'prone', MoveGroup.pull,
      'Tengkurap, angkat dada sedikit, ayun lengan ke belakang sambil meremas belikat.', reps: 10, rest: 45),
  // --- kaki
  WorkoutMove('squat', 'Squat', 'Paha depan dan bokong', 'squat', MoveGroup.legs,
      'Dorong pinggul ke belakang seperti hendak duduk. Tumit menempel, dada tegap.', reps: 15),
  WorkoutMove('lunge', 'Lunge', 'Paha dan bokong', 'lunge', MoveGroup.legs,
      'Langkah panjang, turun tegak sampai dua lutut membentuk 90 derajat.', reps: 10, perSide: true),
  WorkoutMove('bridge', 'Glute bridge', 'Bokong dan paha belakang', 'bridge', MoveGroup.legs,
      'Dorong pinggul naik dari tumit, remas bokong 1 detik di atas.', reps: 15, rest: 45),
  WorkoutMove('calf', 'Jinjit betis', 'Betis', 'calf', MoveGroup.legs,
      'Jinjit setinggi mungkin, tahan 1 detik, turun pelan 2 detik.', reps: 20, rest: 30),
  // --- perut
  WorkoutMove('plank', 'Plank', 'Perut dan punggung bawah', 'plank', MoveGroup.core,
      'Siku di bawah bahu. Kencangkan perut dan bokong, tetap bernapas.', secs: 30, rest: 45),
  WorkoutMove('deadbug', 'Dead bug', 'Perut dalam', 'deadbug', MoveGroup.core,
      'Pinggang menempel di lantai. Luruskan tangan dan kaki yang berseberangan bergantian.', reps: 8, rest: 45, perSide: true),
  WorkoutMove('birddog', 'Bird dog', 'Punggung bawah dan keseimbangan', 'birddog', MoveGroup.core,
      'Dari posisi merangkak, luruskan tangan dan kaki yang berseberangan. Tahan 1 detik.', reps: 8, rest: 45, perSide: true),
  WorkoutMove('legraise', 'Angkat kaki', 'Perut bawah', 'legraise', MoveGroup.core,
      'Kaki lurus naik pelan, turun tanpa menyentuh lantai. Pinggang tetap menempel.', reps: 10),
  WorkoutMove('hollow', 'Hollow hold', 'Seluruh perut', 'hollow', MoveGroup.core,
      'Angkat bahu dan tumit sekitar 10 cm. Kalau pinggang terangkat, tekuk lutut.', secs: 20, rest: 45),
  // --- peregangan
  WorkoutMove('neck', 'Miringkan leher', 'Leher', 'neck', MoveGroup.mobility,
      'Miring pelan ke kiri dan kanan, bahu tetap turun.', sets: 1, secs: 30, rest: 0),
  WorkoutMove('armcircle', 'Putar lengan', 'Bahu', 'armcircle', MoveGroup.mobility,
      'Putaran kecil dulu, lalu membesar. Balik arah di tengah waktu.', sets: 1, secs: 30, rest: 0),
  WorkoutMove('jack', 'Jumping jack ringan', 'Seluruh tubuh', 'jack', MoveGroup.mobility,
      'Lompat kecil dan ritmis untuk menaikkan suhu tubuh.', sets: 1, secs: 30, rest: 0),
  WorkoutMove('crossarm', 'Tarik lengan silang', 'Bahu belakang', 'crossarm', MoveGroup.mobility,
      'Tarik satu lengan ke dada dengan lengan lain. Ganti sisi di tengah waktu.', sets: 1, secs: 40, rest: 0),
  WorkoutMove('overhead', 'Siku di belakang kepala', 'Trisep', 'overhead', MoveGroup.mobility,
      'Dorong siku pelan ke bawah dengan tangan lain. Ganti sisi di tengah waktu.', sets: 1, secs: 40, rest: 0),
  WorkoutMove('sidebend', 'Miring samping', 'Pinggang', 'sidebend', MoveGroup.mobility,
      'Satu tangan ke atas, condong ke sisi berlawanan. Bergantian.', sets: 1, secs: 40, rest: 0),
  WorkoutMove('catcow', 'Cat cow', 'Tulang belakang', 'catcow', MoveGroup.mobility,
      'Lengkungkan punggung saat buang napas, turunkan perut saat tarik napas.', sets: 1, secs: 45, rest: 0),
  WorkoutMove('fold', 'Cium lutut berdiri', 'Paha belakang', 'fold', MoveGroup.mobility,
      'Lipat dari pinggul, lutut boleh sedikit menekuk. Jangan memantul.', sets: 1, secs: 40, rest: 0),
  WorkoutMove('child', 'Pose anak', 'Punggung dan pinggul', 'child', MoveGroup.mobility,
      'Duduk di tumit, julurkan tangan ke depan, dahi ke lantai.', sets: 1, secs: 45, rest: 0),
  WorkoutMove('twist', 'Putar pinggang rebah', 'Pinggang', 'twist', MoveGroup.mobility,
      'Jatuhkan kedua lutut ke satu sisi, bahu tetap menempel. Ganti sisi di tengah waktu.', sets: 1, secs: 60, rest: 0),
  WorkoutMove('walllegs', 'Kaki di tembok', 'Kaki dan punggung bawah', 'walllegs', MoveGroup.mobility,
      'Rebah dengan kaki bersandar lurus di tembok. Lemaskan bahu.', sets: 1, secs: 60, rest: 0),
  WorkoutMove('breathe', 'Napas dalam', 'Relaksasi', 'breathe', MoveGroup.mobility,
      'Tarik napas lewat hidung 4 hitungan, buang pelan 6 hitungan.', sets: 1, secs: 60, rest: 0),
];

final Map<String, WorkoutMove> _byId = {for (final m in kMoves) m.id: m};
WorkoutMove? moveOf(String id) => _byId[id];

/// Satu baris rencana: gerakan + set/repetisi/jeda yang bisa diubah user.
class PlanItem {
  /// Id gerakan di [kMoves]; kosong untuk gerakan buatan user.
  final String move;
  final String customName;
  final String customCue;
  final int sets, reps, secs, rest;
  const PlanItem({
    this.move = '',
    this.customName = '',
    this.customCue = '',
    required this.sets,
    this.reps = 0,
    this.secs = 0,
    this.rest = 60,
  });

  factory PlanItem.of(String id, {int? sets, int? reps, int? secs, int? rest}) {
    final m = _byId[id]!;
    return PlanItem(
      move: id,
      sets: sets ?? m.sets,
      reps: reps ?? (secs == null ? m.reps : 0),
      secs: secs ?? (reps == null ? m.secs : 0),
      rest: rest ?? m.rest,
    );
  }

  WorkoutMove? get def => _byId[move];
  String get name => def?.name ?? customName;
  String get muscle => def?.muscle ?? 'Gerakan buatanmu';
  String get cue => def?.cue ?? customCue;
  String get art => def?.art ?? 'squat';
  bool get custom => def == null;
  bool get timed => secs > 0;
  bool get perSide => def?.perSide ?? false;

  String get amount => timed ? '$secs detik' : '$reps kali${perSide ? ' per sisi' : ''}';
  String get summary => sets == 1 ? amount : '$sets × $amount';

  /// Detik kerja satu set (repetisi terkontrol ±3 detik).
  int get workSecs => timed ? secs : reps * 3 * (perSide ? 2 : 1);

  PlanItem copyWith({int? sets, int? reps, int? secs, int? rest}) => PlanItem(
    move: move,
    customName: customName,
    customCue: customCue,
    sets: sets ?? this.sets,
    reps: reps ?? this.reps,
    secs: secs ?? this.secs,
    rest: rest ?? this.rest,
  );

  Map<String, dynamic> toJson() => {
    'm': move,
    if (customName.isNotEmpty) 'n': customName,
    if (customCue.isNotEmpty) 'c': customCue,
    's': sets,
    'r': reps,
    't': secs,
    'j': rest,
  };

  static PlanItem? fromJson(Map<String, dynamic> j) {
    final id = j['m'] as String? ?? '';
    final name = j['n'] as String? ?? '';
    if (!_byId.containsKey(id) && name.isEmpty) return null;
    final reps = (j['r'] as int? ?? 0).clamp(0, 100);
    final secs = (j['t'] as int? ?? 0).clamp(0, 600);
    return PlanItem(
      move: _byId.containsKey(id) ? id : '',
      customName: name,
      customCue: j['c'] as String? ?? '',
      sets: (j['s'] as int? ?? 3).clamp(1, 5),
      reps: reps == 0 && secs == 0 ? 10 : reps,
      secs: secs,
      rest: (j['j'] as int? ?? 60).clamp(0, 300),
    );
  }
}

class WorkoutPlan {
  /// Kunci riwayat & XP, mis. 'senin', 'fokus_push', 'choice'.
  final String id;
  final String title, focus, art;
  final List<PlanItem> items;
  const WorkoutPlan({
    required this.id,
    required this.title,
    required this.focus,
    required this.art,
    required this.items,
  });

  int get totalSets => items.fold(0, (a, e) => a + e.sets);
  int get minutes => planMinutes(items);
}

/// Perkiraan durasi: kerja + jeda antar set + 15 detik pindah gerakan.
int planSeconds(List<PlanItem> items) {
  var s = 0;
  for (var i = 0; i < items.length; i++) {
    final e = items[i];
    s += e.workSecs * e.sets + e.rest * (e.sets - 1);
    if (i < items.length - 1) s += e.rest + 15;
  }
  return s;
}

int planMinutes(List<PlanItem> items) =>
    items.isEmpty ? 0 : (planSeconds(items) / 60).ceil();

/// Kalori kasar untuk kalistenik dengan jeda (MET 5).
int kcalFor(double weightKg, num minutes) =>
    (5.0 * 3.5 * weightKg / 200 * minutes).round();

/// Program tetap tiga hari. Urutan = urutan hari latihan dalam seminggu.
final List<WorkoutPlan> kProgram = [
  WorkoutPlan(
    id: 'senin',
    title: 'Tarik rapat + Dorong',
    focus: 'Punggung, dada, paha',
    art: 'pushup',
    items: [
      PlanItem.of('pull_close', sets: 5),
      PlanItem.of('diamond', reps: 10),
      PlanItem.of('squat'),
      PlanItem.of('deadbug'),
    ],
  ),
  WorkoutPlan(
    id: 'rabu',
    title: 'Tarik lebar + Kaki',
    focus: 'Sayap, dada atas, bokong',
    art: 'lunge',
    items: [
      PlanItem.of('pull_wide', sets: 5),
      PlanItem.of('decline', reps: 10),
      PlanItem.of('lunge'),
      PlanItem.of('birddog'),
    ],
  ),
  WorkoutPlan(
    id: 'jumat',
    title: 'Full body',
    focus: 'Seluruh tubuh',
    art: 'pike',
    items: [
      PlanItem.of('pull_close'),
      PlanItem.of('pike', reps: 8),
      PlanItem.of('pushup_slow'),
      PlanItem.of('bridge'),
      PlanItem.of('plank', secs: 25),
      PlanItem.of('prone'),
    ],
  ),
];

/// Sesi program untuk [weekday] berdasarkan hari latihan pilihan user: hari
/// latihan pertama minggu itu = sesi 1, kedua = sesi 2, dan seterusnya.
WorkoutPlan? programFor(int weekday, Set<int> days) {
  final sorted = days.toList()..sort();
  final i = sorted.indexOf(weekday);
  return i < 0 ? null : kProgram[i % kProgram.length];
}

final List<WorkoutPlan> kFocusPlans = [
  WorkoutPlan(id: 'fokus_push', title: 'Dada', focus: 'Dada dan trisep', art: 'pushup', items: [
    PlanItem.of('diamond', reps: 10),
    PlanItem.of('decline', reps: 10),
    PlanItem.of('pushup_slow'),
    PlanItem.of('wide', reps: 12),
  ]),
  WorkoutPlan(id: 'fokus_pull', title: 'Punggung & bahu', focus: 'Sayap, bisep, bahu', art: 'pullwide', items: [
    PlanItem.of('pull_close', sets: 5),
    PlanItem.of('pike', reps: 8),
    PlanItem.of('prone'),
    PlanItem.of('pull_wide', sets: 5),
  ]),
  WorkoutPlan(id: 'fokus_legs', title: 'Kaki', focus: 'Paha, bokong, betis', art: 'squat', items: [
    PlanItem.of('squat', reps: 18),
    PlanItem.of('lunge'),
    PlanItem.of('bridge'),
    PlanItem.of('calf'),
  ]),
  WorkoutPlan(id: 'fokus_core', title: 'Perut', focus: 'Perut dan pinggang', art: 'deadbug', items: [
    PlanItem.of('deadbug'),
    PlanItem.of('birddog'),
    PlanItem.of('plank', secs: 40),
    PlanItem.of('hollow', secs: 25),
  ]),
];

final List<WorkoutPlan> kStretchPlans = [
  WorkoutPlan(id: 'stretch_full', title: 'Seluruh tubuh', focus: 'Hari pemulihan', art: 'catcow', items: [
    PlanItem.of('neck'), PlanItem.of('crossarm'), PlanItem.of('sidebend'),
    PlanItem.of('catcow'), PlanItem.of('fold'), PlanItem.of('child'),
  ]),
  WorkoutPlan(id: 'stretch_warm', title: 'Pemanasan', focus: 'Sebelum latihan', art: 'armcircle', items: [
    PlanItem.of('armcircle'), PlanItem.of('jack'),
    PlanItem.of('squat', sets: 1, reps: 10, rest: 0), PlanItem.of('sidebend'),
  ]),
  WorkoutPlan(id: 'stretch_neck', title: 'Bahu & leher', focus: 'Setelah lama duduk', art: 'overhead', items: [
    PlanItem.of('neck'), PlanItem.of('crossarm'),
    PlanItem.of('overhead'), PlanItem.of('armcircle'),
  ]),
  WorkoutPlan(id: 'stretch_sleep', title: 'Sebelum tidur', focus: 'Menurunkan tegang', art: 'walllegs', items: [
    PlanItem.of('child'), PlanItem.of('twist'),
    PlanItem.of('walllegs'), PlanItem.of('breathe'),
  ]),
];

// --------------------------------------------------------------- Choice Plan

typedef ChoiceFocus = ({
  String id,
  String label,
  String art,
  MoveGroup? group,
  List<String> moves,
});

/// Titik mulai Choice Plan. 'sendiri' mulai kosong.
const kChoiceFocus = <ChoiceFocus>[
  (id: 'push', label: 'Dorong', art: 'pushup', group: MoveGroup.push, moves: ['pushup', 'diamond', 'decline', 'dip']),
  (id: 'pull', label: 'Tarik', art: 'pullup', group: MoveGroup.pull, moves: ['pull_close', 'row', 'chin', 'shrug']),
  (id: 'legs', label: 'Kaki', art: 'squat', group: MoveGroup.legs, moves: ['squat', 'lunge', 'bridge', 'calf']),
  (id: 'core', label: 'Perut', art: 'legraise', group: MoveGroup.core, moves: ['plank', 'deadbug', 'legraise', 'birddog']),
  (id: 'fullbody', label: 'Full body', art: 'jack', group: null, moves: ['pull_close', 'pushup', 'squat', 'plank']),
  (id: 'sendiri', label: 'Dari nol', art: 'breathe', group: null, moves: []),
];

ChoiceFocus choiceFocusOf(String id) =>
    kChoiceFocus.firstWhere((f) => f.id == id, orElse: () => kChoiceFocus.first);

List<PlanItem> defaultChoice(String focus) => [
  for (final m in choiceFocusOf(focus).moves) PlanItem.of(m),
];

/// Batas set per gerakan di Choice Plan.
const kMaxChoiceSets = 3;

/// Sesuaikan rencana ke target menit tanpa mengubah repetisi pilihan user:
/// kurangi/tambah set (1..3) mulai dari bawah, lalu tambah gerakan dari
/// kelompok otot yang sama, atau buang gerakan terakhir bila masih kepanjangan.
List<PlanItem> fitToMinutes(List<PlanItem> src, int target, String focus) {
  if (src.isEmpty) return src;
  final out = List<PlanItem>.of(src);
  var guard = 0;
  while (planMinutes(out) > target && guard++ < 80) {
    var i = -1;
    for (var k = out.length - 1; k >= 0; k--) {
      if (out[k].sets > 1 && (i < 0 || out[k].sets > out[i].sets)) i = k;
    }
    if (i >= 0 && !(out.length > 3 && out.every((e) => e.sets <= 2))) {
      out[i] = out[i].copyWith(sets: out[i].sets - 1);
    } else if (out.length > 1) {
      out.removeLast();
    } else if (i >= 0) {
      out[i] = out[i].copyWith(sets: out[i].sets - 1);
    } else {
      break;
    }
  }
  guard = 0;
  while (guard++ < 80) {
    List<PlanItem>? next;
    for (var k = 0; k < out.length; k++) {
      if (out[k].sets < kMaxChoiceSets &&
          out.every((e) => e.sets >= out[k].sets)) {
        next = List.of(out)..[k] = out[k].copyWith(sets: out[k].sets + 1);
        break;
      }
    }
    if (next == null) {
      final group = choiceFocusOf(focus).group;
      final used = out.map((e) => e.move).toSet();
      final pool = kMoves.where(
        (m) =>
            !used.contains(m.id) &&
            m.group != MoveGroup.mobility &&
            (group == null || m.group == group),
      );
      if (pool.isEmpty) break;
      next = [...out, PlanItem.of(pool.first.id)];
    }
    if (planMinutes(next) > target) break;
    out
      ..clear()
      ..addAll(next);
  }
  return out;
}
