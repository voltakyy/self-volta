// Jam fokus. Satu untuk seluruh aplikasi: Beranda dan halaman Belajar
// menampilkan jam yang sama, dan hitungannya tetap jalan walau halaman
// ditutup karena yang disimpan adalah waktu selesainya, bukan jumlah detak.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../store.dart';
import 'todo_notifications.dart';

class FocusTimer extends ChangeNotifier {
  FocusTimer._();
  static final FocusTimer I = FocusTimer._();

  static const presets = [15, 25, 50];
  static const _notifId = 1990000001;
  static const _pref = 'sv_fokus';

  int preset = 25;
  int? _subject;

  /// Waktu selesai (epoch ms) saat berjalan, 0 saat dijeda.
  int _until = 0;
  int _left = 25 * 60;
  Timer? _tick;

  bool get running => _until > 0;
  int get left => running
      ? math.max(
          0,
          ((_until - DateTime.now().millisecondsSinceEpoch) / 1000).ceil(),
        )
      : _left;
  bool get started => running || _left < preset * 60;

  /// Menit penuh yang sudah dijalani di sesi ini.
  int get spent => (preset * 60 - left) ~/ 60;
  double get progress => 1 - left / (preset * 60);
  String get label =>
      '${(left ~/ 60).toString().padLeft(2, '0')}:${(left % 60).toString().padLeft(2, '0')}';

  /// Pelajaran terpilih; jatuh ke yang pertama bila pilihannya sudah dihapus.
  int? get subject {
    final all = AppState.I.studySubjects;
    if (all.isEmpty) return null;
    return all.any((s) => s.id == _subject) ? _subject : all.first.id;
  }

  Future<void> load() async {
    final v = (await SharedPreferences.getInstance()).getStringList(_pref);
    if (v == null || v.length < 4) return;
    final n = [for (final x in v) int.tryParse(x) ?? 0];
    preset = presets.contains(n[0]) ? n[0] : 25;
    _subject = n[1] == 0 ? null : n[1];
    _until = n[2];
    _left = n[3].clamp(1, preset * 60);
    if (running) {
      if (left == 0) {
        await _finish();
      } else {
        _run();
      }
    }
    notifyListeners();
  }

  void _save() => unawaited(
    SharedPreferences.getInstance().then(
      (p) => p.setStringList(_pref, [
        '$preset',
        '${_subject ?? 0}',
        '$_until',
        '$_left',
      ]),
    ),
  );

  void _run() {
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (left == 0) {
        unawaited(_finish());
      } else {
        notifyListeners();
      }
    });
  }

  /// Ganti pelajaran. Saat sesi berjalan, menitnya ikut pelajaran yang baru
  /// dipilih, jadi ditolak supaya tidak salah catat.
  bool pick(int id) {
    if (started) return false;
    _subject = id;
    _save();
    notifyListeners();
    return true;
  }

  void setPreset(int minutes) {
    if (started) return;
    preset = minutes;
    _left = minutes * 60;
    _save();
    notifyListeners();
  }

  void start() {
    if (running || subject == null) return;
    _subject = subject;
    final end = DateTime.now().add(Duration(seconds: _left));
    _until = end.millisecondsSinceEpoch;
    _run();
    // Pengingat memakai menit penuh, jadi dibulatkan ke atas.
    final at = end.add(const Duration(seconds: 59));
    unawaited(
      TodoNotif.sync(
        id: _notifId,
        title: 'istirahat',
        note: 'Sesi fokus $preset menit selesai.',
        dateKey:
            '${at.year}-${at.month.toString().padLeft(2, '0')}-${at.day.toString().padLeft(2, '0')}',
        timeMin: at.hour * 60 + at.minute,
        reminder: true,
        done: false,
      ),
    );
    _save();
    notifyListeners();
  }

  void pause() {
    if (!running) return;
    _left = math.max(1, left);
    _stop();
    _save();
    notifyListeners();
  }

  void _stop() {
    _tick?.cancel();
    _tick = null;
    _until = 0;
    unawaited(TodoNotif.cancel(_notifId));
  }

  void _clear() {
    _stop();
    _left = preset * 60;
    _save();
    notifyListeners();
  }

  /// Buang sesi tanpa mencatat.
  void reset() => _clear();

  /// Akhiri lebih awal dan simpan menit penuhnya. Mengembalikan menit yang
  /// tercatat; 0 berarti belum sampai semenit.
  Future<int> stopAndLog() async {
    final m = spent, id = subject;
    _clear();
    if (m <= 0 || id == null) return 0;
    await AppState.I.logStudy(id, m);
    return m;
  }

  /// Bertambah tiap sesi selesai penuh; dipakai layar untuk memberi kabar.
  int finished = 0;

  Future<void> _finish() async {
    final id = subject, m = preset;
    // Selesai saat aplikasi tertutup dicatat pada tanggal selesainya.
    final end = DateTime.fromMillisecondsSinceEpoch(_until);
    _clear();
    if (id == null) return;
    await AppState.I.logStudy(id, m, on: end);
    finished++;
    notifyListeners();
  }
}
