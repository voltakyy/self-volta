// KESEHATAN — data tubuh, BMI, dan kebutuhan makan harian. Semua angka
// berasal dari rumus di AppState (Mifflin-St Jeor + sasaran pilihan user).

import 'package:flutter/material.dart';

import '../../store.dart';
import '../../theme.dart';
import '../../ui_kit.dart';
import '../../widgets.dart';

String _d1(double v) => v.toStringAsFixed(1).replaceAll('.', ',');
String _kg(double v) => v == v.roundToDouble() ? '${v.round()}' : _d1(v);

const _goals = {
  'muscle_gain': ('Naik otot', 'Surplus 300 kkal'),
  'maintenance': ('Jaga berat', 'Sesuai kebutuhan'),
  'fat_loss': ('Turun lemak', 'Defisit 350 kkal'),
};

const _levels = {
  'sedentary': 'Jarang bergerak',
  'moderate': 'Latihan 3x seminggu',
  'active': 'Aktif hampir tiap hari',
};

String _goalKey(String g) => _goals.containsKey(g) ? g : 'maintenance';

class KesehatanPage extends StatelessWidget {
  const KesehatanPage({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AppState.I,
    builder: (context, _) {
      final st = AppState.I;
      return SubPage(
        title: 'Kesehatan',
        children: [
          _BmiPanel(onEdit: () => _editBody(context)),
          const SizedBox(height: 18),
          SectionTitle(
            'Kebutuhan harian',
            action: 'Ubah sasaran',
            onAction: () => _editBody(context, goalFirst: true),
          ),
          const SizedBox(height: 4),
          const _NeedPanel(),
          const SizedBox(height: 18),
          const SectionTitle('Sekali makan', note: 'Kalau makan tiga kali sehari'),
          const SizedBox(height: 6),
          Panel(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
            child: Row(
              children: [
                _meal('${st.mealTargetCalories}', 'kkal'),
                _meal('${st.mealTargetProtein} g', 'protein'),
                _meal('${st.mealTargetCarbs} g', 'karbohidrat'),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const SectionTitle('Data tubuh'),
          const SizedBox(height: 4),
          Panel(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                NavRow(
                  title: 'Usia',
                  value: '${st.userAge} tahun',
                  onTap: () => _editBody(context),
                ),
                NavRow(
                  title: 'Jenis kelamin',
                  value: st.userGender == 'wanita' ? 'Perempuan' : 'Laki-laki',
                  onTap: () => _editBody(context),
                ),
                NavRow(
                  title: 'Keseharian',
                  value: _levels[st.activityLevel] ?? _levels['moderate'],
                  last: true,
                  onTap: () => _editBody(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Angka ini perkiraan umum (BMI Asia-Pasifik dan rumus Mifflin-St Jeor), '
            'bukan pengganti saran dokter atau ahli gizi.',
            style: sv(12.5, c: Star.mut, h: 1.5),
          ),
        ],
      );
    },
  );

  static Widget _meal(String v, String label) => Expanded(
    child: Column(
      children: [
        FittedBox(
          child: Text(
            v,
            style: sv(19, w: FontWeight.w800, ls: -.4, tab: true),
          ),
        ),
        FittedBox(child: Text(label, style: sv(12.5, c: Star.mut))),
      ],
    ),
  );
}

class _BmiPanel extends StatelessWidget {
  final VoidCallback onEdit;
  const _BmiPanel({required this.onEdit});

  static (String, Color) _status(double b) {
    if (b < 18.5) return ('Kurus', Paper.amberInk);
    if (b < 23) return ('Ideal', Star.star);
    if (b < 25) return ('Sedikit berlebih', Paper.amberInk);
    return ('Berlebih', Paper.coralInk);
  }

  static String _advice(AppState st) {
    final b = st.bmi;
    if (b < 18.5) {
      final need = st.minIdealWeight - st.weightKg;
      return 'Tambah sekitar ${_d1(need)} kg untuk masuk rentang ideal. '
          'Perbanyak telur, tempe, dan karbohidrat di sekitar jam latihan.';
    }
    if (b < 23) {
      return 'Berat ideal untuk tinggimu ${_d1(st.minIdealWeight)} sampai '
          '${_d1(st.maxIdealWeight)} kg.';
    }
    final over = st.weightKg - st.maxIdealWeight;
    return 'Sekitar ${_d1(over)} kg di atas rentang ideal. '
        'Kurangi gorengan dan tambah jalan kaki.';
  }

  @override
  Widget build(BuildContext context) {
    final st = AppState.I;
    final (label, color) = _status(st.bmi);
    return Panel(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: _d1(st.bmi),
                        style: sv(44, w: FontWeight.w800, ls: -2, h: 1.1, tab: true),
                      ),
                      TextSpan(
                        text: '  $label',
                        style: sv(17, w: FontWeight.w800, c: color),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          Text('Indeks massa tubuh (BMI)', style: sv(13, c: Star.mut)),
          const SizedBox(height: 18),
          _BmiScale(st.bmi),
          const SizedBox(height: 14),
          Text(_advice(st), style: sv(14, h: 1.5)),
          const SizedBox(height: 14),
          Row(
            children: [
              _body('${_kg(st.weightKg)} kg', 'Berat'),
              const SizedBox(width: 22),
              _body('${_kg(st.heightCm)} cm', 'Tinggi'),
              const Spacer(),
              FilledButton(
                key: const Key('kesehatan-ubah'),
                onPressed: onEdit,
                style: FilledButton.styleFrom(
                  backgroundColor: Star.ink,
                  minimumSize: const Size(0, 46),
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                ),
                child: const Text('Perbarui'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _body(String v, String label) => Flexible(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          child: Text(v, style: sv(18, w: FontWeight.w800, ls: -.4, tab: true)),
        ),
        Text(label, style: sv(12.5, c: Star.mut)),
      ],
    ),
  );
}

/// Skala BMI 16..30 dengan batas Asia-Pasifik; posisi penanda proporsional.
class _BmiScale extends StatelessWidget {
  final double bmi;
  const _BmiScale(this.bmi);

  static const _lo = 16.0, _hi = 30.0;
  static double _x(double b) => ((b - _lo) / (_hi - _lo)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    const zones = [
      (16.0, 18.5, Color(0xFFF6D9A0)),
      (18.5, 23.0, Star.star),
      (23.0, 25.0, Color(0xFFF6D9A0)),
      (25.0, 30.0, Color(0xFFEFB4A6)),
    ];
    return LayoutBuilder(
      builder: (_, box) {
        final w = box.maxWidth;
        return SizedBox(
          height: 24 + 18 * MediaQuery.textScalerOf(context).scale(1),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                top: 6,
                left: 0,
                right: 0,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Row(
                    children: [
                      for (final (a, b, c) in zones) ...[
                        Expanded(
                          flex: ((b - a) * 10).round(),
                          child: Container(height: 10, color: c),
                        ),
                        if (b < 30) const SizedBox(width: 2),
                      ],
                    ],
                  ),
                ),
              ),
              Positioned(
                left: (_x(bmi) * w - 11).clamp(0.0, w - 22),
                top: 0,
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: Star.ink,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 4),
                    boxShadow: const [
                      BoxShadow(color: Color(0x33143E48), blurRadius: 6),
                    ],
                  ),
                ),
              ),
              for (final b in const [18.5, 23.0, 25.0])
                Positioned(
                  left: _x(b) * w - 22,
                  width: 44,
                  bottom: 0,
                  child: Text(
                    _kg(b),
                    textAlign: TextAlign.center,
                    style: sv(12, w: FontWeight.w600, c: Star.mut, tab: true),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _NeedPanel extends StatelessWidget {
  const _NeedPanel();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AppState.I,
    builder: (context, _) {
      final st = AppState.I;
      final goal = _goals[_goalKey(st.fitnessGoal)]!;
    final pro = st.dailyProtein * 4, fat = st.dailyFat * 9;
    final carb = st.dailyCarbs * 4;
    const cPro = Star.star, cCarb = Star.workoutBright, cFat = Color(0xFF7C93A8);
    return Panel(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '${st.dailyCalories}',
                  style: sv(36, w: FontWeight.w800, ls: -1.6, h: 1.1, tab: true),
                ),
                TextSpan(
                  text: ' kkal',
                  style: sv(16, w: FontWeight.w700, c: Star.mut),
                ),
              ],
            ),
          ),
          Text(
            '${goal.$1}: ${goal.$2.toLowerCase()} dari ${st.tdee} kkal yang terpakai sehari.',
            style: sv(13, c: Star.mut, h: 1.45),
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Row(
              children: [
                Expanded(flex: carb, child: Container(height: 12, color: cCarb)),
                const SizedBox(width: 2),
                Expanded(flex: pro, child: Container(height: 12, color: cPro)),
                const SizedBox(width: 2),
                Expanded(flex: fat, child: Container(height: 12, color: cFat)),
              ],
            ),
          ),
          const SizedBox(height: 8),
          _row(cCarb, 'Karbohidrat', '${st.dailyCarbs} g', 'Nasi, ubi, pisang'),
          _row(cPro, 'Protein', '${st.dailyProtein} g', 'Telur, tempe, tahu, ayam'),
          _row(cFat, 'Lemak', '${st.dailyFat} g', 'Kacang, ikan, telur'),
          _row(
            Star.water,
            'Air putih',
            '${_d1(st.dailyWaterMl / 1000)} L',
            'Sekitar ${(st.dailyWaterMl / 250).round()} gelas',
            last: true,
          ),
        ],
      ),
    );
    },
  );

  Widget _row(Color c, String title, String v, String sub, {bool last = false}) =>
      Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          border: last
              ? null
              : const Border(bottom: BorderSide(color: Star.lineSoft)),
        ),
        child: Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: c,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: sv(14.5, w: FontWeight.w700, h: 1.3)),
                  Text(sub, style: sv(12.5, c: Star.mut, h: 1.3)),
                ],
              ),
            ),
            Text(v, style: sv(16, w: FontWeight.w800, tab: true)),
          ],
        ),
      );
}

void _editBody(BuildContext context, {bool goalFirst = false}) {
  iosTapBuzz();
  showSvSheet<void>(context, (_) => _BodySheet(goalFirst: goalFirst));
}

class _BodySheet extends StatefulWidget {
  final bool goalFirst;
  const _BodySheet({required this.goalFirst});

  @override
  State<_BodySheet> createState() => _BodySheetState();
}

class _BodySheetState extends State<_BodySheet> {
  final st = AppState.I;
  late final _w = TextEditingController(text: _kg(st.weightKg));
  late final _h = TextEditingController(text: _kg(st.heightCm));
  late int _age = st.userAge;
  late String _sex = st.userGender;
  late String _act = _levels.containsKey(st.activityLevel)
      ? st.activityLevel
      : 'moderate';
  late String _goal = _goalKey(st.fitnessGoal);
  String? _errW, _errH;

  @override
  void dispose() {
    _w.dispose();
    _h.dispose();
    super.dispose();
  }

  static double? _num(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceAll(',', '.'));

  void _save() {
    final w = _num(_w), h = _num(_h);
    setState(() {
      _errW = w == null || w < 25 || w > 250 ? 'Isi 25 sampai 250' : null;
      _errH = h == null || h < 100 || h > 230 ? 'Isi 100 sampai 230' : null;
    });
    if (_errW != null || _errH != null) return;
    st.updateBiometrics(
      weight: w,
      height: h,
      age: _age,
      gender: _sex,
      activity: _act,
      goal: _goal,
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final body = [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: _field(_w, 'Berat', 'kg', _errW, 'tubuh-berat')),
          const SizedBox(width: 10),
          Expanded(child: _field(_h, 'Tinggi', 'cm', _errH, 'tubuh-tinggi')),
        ],
      ),
      const SizedBox(height: 8),
      Stepper2(
        label: 'Usia',
        value: '$_age',
        onMinus: _age > 13 ? () => setState(() => _age--) : null,
        onPlus: _age < 90 ? () => setState(() => _age++) : null,
      ),
      const SizedBox(height: 10),
      Segments<String>(
        value: _sex == 'wanita' ? 'wanita' : 'pria',
        items: const [('pria', 'Laki-laki'), ('wanita', 'Perempuan')],
        onPick: (v) => setState(() => _sex = v),
      ),
      const SizedBox(height: 16),
      _label('Keseharian'),
      for (final e in _levels.entries)
        _option(e.value, null, _act == e.key, () => setState(() => _act = e.key)),
    ];
    final goal = [
      _label('Sasaran'),
      for (final e in _goals.entries)
        _option(
          e.value.$1,
          e.value.$2,
          _goal == e.key,
          () => setState(() => _goal = e.key),
        ),
    ];
    return SheetFrame(
      title: widget.goalFirst ? 'Ubah sasaran' : 'Perbarui data tubuh',
      footer: FilledButton(
        key: const Key('tubuh-simpan'),
        onPressed: _save,
        child: const Text('Simpan'),
      ),
      children: widget.goalFirst
          ? [...goal, const SizedBox(height: 14), ...body]
          : [...body, const SizedBox(height: 14), ...goal],
    );
  }

  Widget _label(String t) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Text(t, style: sv(13.5, w: FontWeight.w700, c: Star.mut)),
  );

  Widget _field(
    TextEditingController c,
    String label,
    String unit,
    String? err,
    String key,
  ) => TextField(
    key: Key(key),
    controller: c,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    style: sv(18, w: FontWeight.w800, tab: true),
    decoration: InputDecoration(
      labelText: label,
      suffixText: unit,
      errorText: err,
    ),
  );

  Widget _option(String title, String? sub, bool on, VoidCallback tap) =>
      InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          iosTapBuzz();
          tap();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
          child: Row(
            children: [
              Icon(
                on ? Icons.check_circle_rounded : Icons.circle_outlined,
                size: 22,
                color: on ? Star.star : Star.overlay,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: sv(15, w: on ? FontWeight.w800 : FontWeight.w600),
                ),
              ),
              if (sub != null) Text(sub, style: sv(12.5, c: Star.mut)),
            ],
          ),
        ),
      );
}
