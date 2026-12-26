import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/theme.dart';

/// The calculator's memory, kept while the student moves between questions.
class CalculatorState {
  String display = '0';
  double? _first;
  bool _root = false; // √ was pressed before the number

  /// What the screen shows.
  String get shown =>
      !_root ? display : (_entered ? '√$display' : '√');
  String? _op;
  bool _replace = true; // the next digit starts a new number
  bool _entered = false; // a second number is ready to use

  void press(String key) {
    if (key == 'C' || display == 'Error') {
      display = '0';
      _first = null;
      _op = null;
      _replace = true;
      _entered = false;
      _root = false;
      if (key == 'C') return;
    }
    // Work out a waiting √ before any key other than typing.
    if (_root && !'0123456789.⌫'.contains(key)) {
      _root = false;
      if (_entered) {
        display = _format(math.sqrt(double.parse(display)));
        _replace = true;
        if (display == 'Error') return;
      }
      if (key == '√') return;
    }
    if ('0123456789.'.contains(key)) {
      if (_replace) display = '0';
      _replace = false;
      _entered = true;
      if (key == '.') {
        if (!display.contains('.')) display += '.';
      } else if (display.length < 12) {
        display = display == '0' ? key : display + key;
      }
    } else if (key == '⌫') {
      if (_replace) {
        _root = false;
        return;
      }
      display = display.substring(0, display.length - 1);
      if (display.isEmpty || display == '-') display = '0';
    } else if (key == '√') {
      // With no number yet, wait for one (√ 9). Otherwise root it (9 √).
      if (!_entered && (display == '0' || _op != null)) {
        _root = true;
        return;
      }
      display = _format(math.sqrt(double.parse(display)));
      _replace = true;
      _entered = true;
    } else if (key == '%') {
      final v = double.parse(display);
      // 200 + 10% adds 10 percent of 200.
      final ofFirst = _op == '+' || _op == '−';
      display = _format(ofFirst ? _first! * v / 100 : v / 100);
      _replace = true;
      _entered = true;
    } else if (key == '±') {
      if (display == '0' || (_op != null && !_entered)) return;
      display =
          display.startsWith('-') ? display.substring(1) : '-$display';
    } else {
      // + − × ÷ =
      if (_op != null && _entered) _solve();
      if (display == 'Error') return;
      _op = key == '=' ? null : key;
      _first = key == '=' ? null : double.parse(display);
      _replace = true;
      _entered = false;
    }
  }

  void _solve() {
    final a = _first!;
    final b = double.parse(display);
    display = _format(switch (_op) {
      '+' => a + b,
      '−' => a - b,
      '×' => a * b,
      _ => a / b,
    });
  }

  String _format(double v) {
    if (!v.isFinite) return 'Error';
    if (v == 0) return '0';
    if (v == v.roundToDouble() && v.abs() < 1e12) return v.toStringAsFixed(0);
    var text = v.toStringAsPrecision(10);
    if (text.contains('.') && !text.contains('e')) {
      text = text.replaceFirst(RegExp(r'\.?0+$'), '');
    }
    return text;
  }
}

class Calculator extends StatefulWidget {
  const Calculator({super.key, required this.state});
  final CalculatorState state;

  @override
  State<Calculator> createState() => _CalculatorWidgetState();
}

class _CalculatorWidgetState extends State<Calculator> {
  static const _rows = [
    ['C', '⌫', '%', '÷'],
    ['7', '8', '9', '×'],
    ['4', '5', '6', '−'],
    ['1', '2', '3', '+'],
    ['±', '0', '.', '√'],
    ['='],
  ];

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: p.card,
        border: Border.all(color: p.line),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(8),
          child: Text(widget.state.shown,
              textAlign: TextAlign.right, style: serif(28, p.ink)),
        ),
        for (final row in _rows)
          Row(children: [
            for (final key in row)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: OutlinedButton(
                    onPressed: () => setState(() => widget.state.press(key)),
                    child: Text(key, style: const TextStyle(fontSize: 18)),
                  ),
                ),
              ),
          ]),
      ]),
    );
  }
}
