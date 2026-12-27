// Time Picker presisi 1-menit SELF VOLTA.
//
// Mengatasi batas dial Material bawaan yang sering memaksa pilihan menit
// ke kelipatan 5 saat diketuk/digeser. Di sini jarum menit bergerak mulus
// pada 60 titik penuh (00..59), baik saat digeser maupun diketuk, lengkap
// dengan tombol +/- 1 menit dan mode roda angka cepat.

import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';
import '../widgets.dart';

Future<TimeOfDay?> showSvTimePicker({
  required BuildContext context,
  required TimeOfDay initialTime,
  String title = 'Pilih jam',
}) {
  return showDialog<TimeOfDay>(
    context: context,
    builder: (_) => _SvTimePickerDialog(initialTime: initialTime, title: title),
  );
}

class _SvTimePickerDialog extends StatefulWidget {
  final TimeOfDay initialTime;
  final String title;

  const _SvTimePickerDialog({required this.initialTime, required this.title});

  @override
  State<_SvTimePickerDialog> createState() => _SvTimePickerDialogState();
}

class _SvTimePickerDialogState extends State<_SvTimePickerDialog> {
  late int _hour = widget.initialTime.hour;
  late int _minute = widget.initialTime.minute;
  bool _pickingHour = true;
  bool _wheelMode = false;
  bool _dialDragging = false;

  void _setHour(int h) {
    final nh = h % 24;
    if (nh != _hour) {
      HapticFeedback.selectionClick();
      setState(() => _hour = nh);
    }
  }

  void _setMinute(int m) {
    final nm = ((m % 60) + 60) % 60;
    if (nm != _minute) {
      HapticFeedback.selectionClick();
      setState(() => _minute = nm);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hh = _hour.toString().padLeft(2, '0');
    final mm = _minute.toString().padLeft(2, '0');
    return Dialog(
      backgroundColor: Star.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: SingleChildScrollView(
          physics: _dialDragging
              ? const NeverScrollableScrollPhysics()
              : const ClampingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Top bar judul + toggle mode Dial <-> Roda angka
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.title,
                      style: const TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Star.mut,
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: () {
                      iosTapBuzz();
                      setState(() => _wheelMode = !_wheelMode);
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Star.sunken,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Star.line),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _wheelMode
                                ? Icons.access_time_rounded
                                : Icons.tune_rounded,
                            size: 14,
                            color: Star.star,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            _wheelMode ? 'Jarum jam' : 'Roda angka',
                            style: const TextStyle(
                              fontFamily: 'Manrope',
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Star.star,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Readout digital HH : MM
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _DigitBox(
                    value: hh,
                    active: !_wheelMode && _pickingHour,
                    label: 'Jam',
                    onTap: () => setState(() {
                      _wheelMode = false;
                      _pickingHour = true;
                    }),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      ':',
                      style: TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 36,
                        fontWeight: FontWeight.w700,
                        color: Star.ink,
                      ),
                    ),
                  ),
                  _DigitBox(
                    value: mm,
                    active: !_wheelMode && !_pickingHour,
                    label: 'Menit (1-mnt)',
                    onTap: () => setState(() {
                      _wheelMode = false;
                      _pickingHour = false;
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              if (_wheelMode)
                SizedBox(
                  height: 210,
                  child: CupertinoTheme(
                    data: const CupertinoThemeData(
                      textTheme: CupertinoTextThemeData(
                        dateTimePickerTextStyle: TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: Star.ink,
                        ),
                      ),
                    ),
                    child: CupertinoDatePicker(
                      mode: CupertinoDatePickerMode.time,
                      use24hFormat: true,
                      minuteInterval: 1,
                      initialDateTime: DateTime(2026, 1, 1, _hour, _minute),
                      onDateTimeChanged: (dt) {
                        setState(() {
                          _hour = dt.hour;
                          _minute = dt.minute;
                        });
                      },
                    ),
                  ),
                )
              else ...[
                // Dial analog presisi 1 menit
                _ClockDial(
                  hour: _hour,
                  minute: _minute,
                  pickingHour: _pickingHour,
                  onDragStateChanged: (v) {
                    if (_dialDragging != v) setState(() => _dialDragging = v);
                  },
                  onHourChanged: _setHour,
                  onHourSelected: () => setState(() => _pickingHour = false),
                  onMinuteChanged: _setMinute,
                ),
                const SizedBox(height: 12),

                // Fine-tune -1 / +1 menit agar mudah koreksi presisi
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _StepChip(
                      icon: Icons.remove_rounded,
                      label: '1 mnt',
                      onTap: () {
                        setState(() => _pickingHour = false);
                        _setMinute(_minute - 1);
                      },
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Star.sunken,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _pickingHour ? 'Jam 00–23' : 'Menit 00–59',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontFamily: 'Manrope',
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: Star.mut,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _StepChip(
                      icon: Icons.add_rounded,
                      label: '1 mnt',
                      onTap: () {
                        setState(() => _pickingHour = false);
                        _setMinute(_minute + 1);
                      },
                    ),
                  ],
                ),
              ],

              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Star.mut,
                        side: const BorderSide(color: Star.line),
                        minimumSize: const Size(0, 44),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        textStyle: const TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      child: const Text('Batal'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.pop(
                        context,
                        TimeOfDay(hour: _hour, minute: _minute),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: Star.star,
                        foregroundColor: Star.onAccent,
                        minimumSize: const Size(0, 44),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        textStyle: const TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      child: const Text('Pakai Jam'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DigitBox extends StatelessWidget {
  final String value;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _DigitBox({
    required this.value,
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Column(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            width: 82,
            height: 62,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: active ? Star.star.withValues(alpha: 0.12) : Star.sunken,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: active ? Star.star : Star.line,
                width: active ? 1.8 : 1.0,
              ),
            ),
            child: Text(
              value,
              style: TextStyle(
                fontFamily: 'Manrope',
                fontSize: 34,
                fontWeight: FontWeight.w800,
                color: active ? Star.star : Star.ink,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontFamily: 'Manrope',
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: active ? Star.star : Star.faint,
            ),
          ),
        ],
      ),
    );
  }
}

class _StepChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _StepChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: Star.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Star.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: Star.star),
            const SizedBox(width: 2),
            Text(
              label,
              style: const TextStyle(
                fontFamily: 'Manrope',
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: Star.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ClockDial extends StatelessWidget {
  final int hour;
  final int minute;
  final bool pickingHour;
  final ValueChanged<bool> onDragStateChanged;
  final ValueChanged<int> onHourChanged;
  final VoidCallback onHourSelected;
  final ValueChanged<int> onMinuteChanged;

  const _ClockDial({
    required this.hour,
    required this.minute,
    required this.pickingHour,
    required this.onDragStateChanged,
    required this.onHourChanged,
    required this.onHourSelected,
    required this.onMinuteChanged,
  });

  static const double _size = 244;

  void _handlePoint(Offset local, {required bool isEnd}) {
    final center = const Offset(_size / 2, _size / 2);
    final dx = local.dx - center.dx;
    final dy = local.dy - center.dy;
    final dist = math.sqrt(dx * dx + dy * dy);
    var angle = math.atan2(dy, dx) + math.pi / 2;
    if (angle < 0) angle += 2 * math.pi;

    if (pickingHour) {
      final step12 = ((angle / (2 * math.pi)) * 12).round() % 12;
      final inner = dist < (_size * 0.30);
      int h;
      if (inner) {
        // Cincin dalam: 12, 1..11
        h = step12 == 0 ? 12 : step12;
      } else {
        // Cincin luar: 00, 13..23
        h = step12 == 0 ? 0 : step12 + 12;
      }
      onHourChanged(h);
      if (isEnd) onHourSelected();
    } else {
      // Menit presisi 1 menit (0..59), TIDAK PERNAH snap ke kelipatan 5!
      final m = ((angle / (2 * math.pi)) * 60).round() % 60;
      onMinuteChanged(m);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) {
        onDragStateChanged(true);
        _handlePoint(e.localPosition, isEnd: false);
      },
      onPointerMove: (e) => _handlePoint(e.localPosition, isEnd: false),
      onPointerUp: (e) {
        _handlePoint(e.localPosition, isEnd: true);
        onDragStateChanged(false);
      },
      onPointerCancel: (_) => onDragStateChanged(false),
      child: SizedBox(
        width: _size,
        height: _size,
        child: CustomPaint(
          painter: _ClockDialPainter(
            hour: hour,
            minute: minute,
            pickingHour: pickingHour,
          ),
        ),
      ),
    );
  }
}

class _ClockDialPainter extends CustomPainter {
  final int hour;
  final int minute;
  final bool pickingHour;

  const _ClockDialPainter({
    required this.hour,
    required this.minute,
    required this.pickingHour,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    // Latar dial lembut
    canvas.drawCircle(center, radius, Paint()..color = Star.sunken);
    canvas.drawCircle(
      center,
      radius - 0.5,
      Paint()
        ..color = Star.line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );

    if (pickingHour) {
      final isInner = hour >= 1 && hour <= 12;
      final idx12 = hour % 12;
      final theta = (idx12 / 12) * 2 * math.pi - math.pi / 2;
      final handR = isInner ? radius * 0.53 : radius * 0.80;
      final tip = Offset(
        center.dx + handR * math.cos(theta),
        center.dy + handR * math.sin(theta),
      );
      _drawHand(canvas, center, tip, thumbRadius: 17);

      // Angka jam luar (00, 13..23)
      for (var i = 0; i < 12; i++) {
        final hVal = i == 0 ? 0 : i + 12;
        final a = (i / 12) * 2 * math.pi - math.pi / 2;
        final p = Offset(
          center.dx + (radius * 0.80) * math.cos(a),
          center.dy + (radius * 0.80) * math.sin(a),
        );
        _drawLabel(
          canvas,
          p,
          hVal.toString().padLeft(2, '0'),
          selected: hour == hVal,
          fontSize: 13,
        );
      }

      // Angka jam dalam (12, 1..11)
      for (var i = 0; i < 12; i++) {
        final hVal = i == 0 ? 12 : i;
        final a = (i / 12) * 2 * math.pi - math.pi / 2;
        final p = Offset(
          center.dx + (radius * 0.53) * math.cos(a),
          center.dy + (radius * 0.53) * math.sin(a),
        );
        _drawLabel(
          canvas,
          p,
          '$hVal',
          selected: hour == hVal,
          fontSize: 11.5,
          muted: true,
        );
      }
    } else {
      // Mode Menit: 60 titik penuh agar user tahu semua 1..59 bisa dipilih
      final tickOuter = radius - 6;
      for (var m = 0; m < 60; m++) {
        final a = (m / 60) * 2 * math.pi - math.pi / 2;
        final isFive = m % 5 == 0;
        final tickInner = isFive ? tickOuter - 7 : tickOuter - 3.5;
        final p1 = Offset(
          center.dx + tickInner * math.cos(a),
          center.dy + tickInner * math.sin(a),
        );
        final p2 = Offset(
          center.dx + tickOuter * math.cos(a),
          center.dy + tickOuter * math.sin(a),
        );
        canvas.drawLine(
          p1,
          p2,
          Paint()
            ..color = m == minute
                ? Star.star
                : (isFive ? Star.mut.withValues(alpha: 0.65) : Star.line)
            ..strokeWidth = isFive ? 1.8 : 1.1
            ..strokeCap = StrokeCap.round,
        );
      }

      final theta = (minute / 60) * 2 * math.pi - math.pi / 2;
      final handR = radius * 0.74;
      final tip = Offset(
        center.dx + handR * math.cos(theta),
        center.dy + handR * math.sin(theta),
      );
      _drawHand(canvas, center, tip, thumbRadius: 17);

      // Label kelipatan 5 di lingkaran angka
      for (var i = 0; i < 12; i++) {
        final mVal = i * 5;
        final a = (mVal / 60) * 2 * math.pi - math.pi / 2;
        final p = Offset(
          center.dx + handR * math.cos(a),
          center.dy + handR * math.sin(a),
        );
        _drawLabel(
          canvas,
          p,
          mVal.toString().padLeft(2, '0'),
          selected: minute == mVal,
          fontSize: 13,
        );
      }

      // Jika menit bukan kelipatan 5, gambar angka menit tepat di ujung jarum!
      if (minute % 5 != 0) {
        _drawLabel(
          canvas,
          tip,
          minute.toString().padLeft(2, '0'),
          selected: true,
          fontSize: 12,
        );
      }
    }
  }

  void _drawHand(
    Canvas canvas,
    Offset center,
    Offset tip, {
    required double thumbRadius,
  }) {
    final paint = Paint()
      ..color = Star.star
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(center, tip, paint);
    canvas.drawCircle(center, 4, Paint()..color = Star.star);
    canvas.drawCircle(tip, thumbRadius, Paint()..color = Star.star);
  }

  void _drawLabel(
    Canvas canvas,
    Offset center,
    String text, {
    required bool selected,
    required double fontSize,
    bool muted = false,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'Manrope',
          fontSize: fontSize,
          fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
          color: selected ? Star.onAccent : (muted ? Star.mut : Star.ink),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(
      canvas,
      Offset(center.dx - tp.width / 2, center.dy - tp.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant _ClockDialPainter old) =>
      old.hour != hour ||
      old.minute != minute ||
      old.pickingHour != pickingHour;
}
