// Kalkulator belanja. Hasilnya bisa langsung dicatat sebagai pengeluaran.

import 'package:flutter/material.dart';

import '../theme.dart';
import '../ui_kit.dart';
import '../widgets.dart';
import 'money_sheets.dart';

/// Hitung ekspresi kalkulator (+ - × ÷ dan kurung). Null bila tidak sah.
double? evalMoney(String e) {
  try {
    final s = e
        .replaceAll('×', '*')
        .replaceAll('x', '*')
        .replaceAll('X', '*')
        .replaceAll('÷', '/')
        .replaceAll(':', '/')
        .replaceAll(',', '.')
        .trim();
    if (s.isEmpty) return null;

    final tokens = <String>[];
    var i = 0;
    while (i < s.length) {
      final ch = s[i];
      if (ch == ' ') {
        i++;
        continue;
      }
      if ('+-*/()'.contains(ch)) {
        tokens.add(ch);
        i++;
      } else if (RegExp(r'[0-9.]').hasMatch(ch)) {
        final start = i;
        while (i < s.length && RegExp(r'[0-9.]').hasMatch(s[i])) {
          i++;
        }
        tokens.add(s.substring(start, i));
      } else {
        return null;
      }
    }

    if (tokens.isEmpty) return null;

    int pos = 0;
    late double Function() parseExpression;
    late double Function() parseTerm;
    late double Function() parseFactor;

    parseFactor = () {
      if (pos >= tokens.length) throw Exception('End');
      final t = tokens[pos];
      if (t == '+') {
        pos++;
        return parseFactor();
      }
      if (t == '-') {
        pos++;
        return -parseFactor();
      }
      if (t == '(') {
        pos++;
        final val = parseExpression();
        if (pos < tokens.length && tokens[pos] == ')') {
          pos++;
        }
        return val;
      }
      final num = double.tryParse(t);
      if (num == null) throw Exception('NaN');
      pos++;
      return num;
    };

    parseTerm = () {
      var left = parseFactor();
      while (pos < tokens.length &&
          (tokens[pos] == '*' || tokens[pos] == '/')) {
        final op = tokens[pos];
        pos++;
        final right = parseFactor();
        if (op == '*') {
          left *= right;
        } else {
          if (right == 0 || right.abs() < 1e-12) {
            throw Exception('Div0');
          }
          left /= right;
        }
      }
      return left;
    };

    parseExpression = () {
      var left = parseTerm();
      while (pos < tokens.length &&
          (tokens[pos] == '+' || tokens[pos] == '-')) {
        final op = tokens[pos];
        pos++;
        final right = parseTerm();
        if (op == '+') {
          left += right;
        } else {
          left -= right;
        }
      }
      return left;
    };

    final result = parseExpression();
    if (result.isNaN || result.isInfinite) return null;
    return result;
  } catch (_) {
    return null;
  }
}

Future<void> showMoneyCalc(BuildContext context) {
  iosTapBuzz();
  return showSvSheet<void>(context, (_) => _CalcSheet(host: context));
}

class _CalcSheet extends StatefulWidget {
  final BuildContext host;
  const _CalcSheet({required this.host});

  @override
  State<_CalcSheet> createState() => _CalcSheetState();
}

class _CalcSheetState extends State<_CalcSheet> {
  String _expr = '';

  double? get _result => evalMoney(_expr);

  static String _num(double v) {
    final whole = v.truncateToDouble() == v;
    final neg = v < 0 ? '−' : '';
    final a = v.abs();
    final head = rp(a.truncate()).replaceFirst('Rp', '');
    if (whole) return '$neg$head';
    final frac = ((a - a.truncate()) * 100).round().toString().padLeft(2, '0');
    return '$neg$head,$frac';
  }

  void _press(String k) {
    iosTapBuzz();
    setState(() {
      switch (k) {
        case 'C':
          _expr = '';
        case '⌫':
          if (_expr.isNotEmpty) {
            _expr = _expr.substring(0, _expr.length - 1);
          }
        case '=':
          final r = _result;
          if (r != null) {
            _expr = r == r.roundToDouble()
                ? r.toStringAsFixed(0)
                : r.toStringAsFixed(2);
          }
        case '000':
          if (_expr.isNotEmpty && RegExp(r'[0-9]$').hasMatch(_expr)) {
            _expr += k;
          }
        default:
          if (_expr.length < 60) _expr += k;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final r = _result;
    final usable = r != null && r >= 1 && r <= 1000000000;
    return SheetFrame(
      title: 'Kalkulator',
      footer: FilledButton(
        onPressed: usable
            ? () {
                Navigator.pop(context);
                showMoneyEntry(widget.host, amount: r.round());
              }
            : null,
        child: FittedBox(
          child: Text(
            usable ? 'Catat ${rp(r.round())} sebagai keluar' : 'Catat hasilnya',
          ),
        ),
      ),
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: BoxDecoration(
            color: Star.fill,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                reverse: true,
                child: Text(
                  _expr.isEmpty ? ' ' : _expr,
                  style: sv(16, c: Star.mut, tab: true),
                ),
              ),
              FittedBox(
                child: Text(
                  _expr.isEmpty
                      ? '0'
                      : r == null
                      ? '…'
                      : _num(r),
                  key: const Key('kalkulator-hasil'),
                  style: sv(36, w: FontWeight.w800, ls: -1.2, tab: true),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        for (final row in const [
          ['C', '(', ')', '⌫'],
          ['7', '8', '9', '÷'],
          ['4', '5', '6', '×'],
          ['1', '2', '3', '-'],
          ['000', '0', '=', '+'],
        ])
          Row(
            children: [
              for (final k in row)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(3),
                    child: SizedBox(
                      height: 52,
                      child: Material(
                        color: k == '='
                            ? Star.ink
                            : '0123456789000'.contains(k)
                            ? Star.fill
                            : Star.sunken,
                        borderRadius: BorderRadius.circular(16),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => _press(k),
                          child: Center(
                            child: k == '⌫'
                                ? const Icon(
                                    Icons.backspace_outlined,
                                    size: 20,
                                    semanticLabel: 'Hapus satu angka',
                                  )
                                : Text(
                              k == '-' ? '−' : k,
                              textScaler: TextScaler.noScaling,
                              style: sv(
                                19,
                                w: FontWeight.w700,
                                c: k == '=' ? Colors.white : Star.ink,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
