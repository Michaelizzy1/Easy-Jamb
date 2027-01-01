import 'package:flutter/material.dart';

import '../../core/theme/theme.dart';
import '../../data/repositories/attempt_repository.dart';
import '../premium/premium_screen.dart';

/// A mock is scored out of 400, practice as a percentage.
double _percent(AttemptSummary a) =>
    a.attempt.mode == 'mock' ? a.mockScore / 4 : a.percent.toDouble();

/// Average of the last five mocks, with newer ones counting more.
/// [list] is newest first. Null if there is no mock yet.
int? readiness(List<AttemptSummary> list) {
  final mocks = list.where((a) => a.attempt.mode == 'mock').take(5).toList();
  if (mocks.isEmpty) return null;
  var sum = 0.0, weights = 0;
  for (var i = 0; i < mocks.length; i++) {
    final weight = mocks.length - i;
    sum += _percent(mocks[i]) * weight;
    weights += weight;
  }
  return (sum / weights).round();
}

/// A practice question is worth 2.5 marks, so 40 questions are out of 100.
const marksPerQuestion = 2.5;

/// All marks won over all marks possible, shown out of 400. A mock is out of
/// 400. With no mock and under 400 marks of practice, the real marks are shown.
/// Null if there is nothing to average.
({int score, int outOf})? averageScore(List<AttemptSummary> list) {
  var won = 0.0, possible = 0.0;
  var hasMock = false;
  for (final a in list) {
    if (a.attempt.mode == 'mock') {
      hasMock = true;
      won += a.mockScore;
      possible += 400;
    } else if (a.attempt.mode == 'practice') {
      won += a.correct * marksPerQuestion;
      possible += a.total * marksPerQuestion;
    }
  }
  if (possible == 0) return null;
  if (!hasMock && possible < 400) {
    return (score: won.round(), outOf: possible.round());
  }
  return (score: (won * 400 / possible).round(), outOf: 400);
}

class ProgressPanel extends StatelessWidget {
  const ProgressPanel(this.list, {super.key});

  /// Finished attempts, newest first. Must not be empty.
  final List<AttemptSummary> list;

  Widget _box(Palette p, List<Widget> children) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: p.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: p.line),
        ),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children),
      );

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final ready = readiness(list);
    final mocks = list.where((a) => a.attempt.mode == 'mock').length;
    final practised = list
        .where((a) => a.attempt.mode == 'practice')
        .fold(0, (n, a) => n + a.total);
    final average = averageScore(list);
    // Oldest on the left.
    final points = list.take(15).map(_percent).toList().reversed.toList();
    final note = TextStyle(color: p.mute, fontSize: 13);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      FutureBuilder<bool>(
        future: isPremium(),
        builder: (context, snapshot) {
          if (snapshot.data != false) return const SizedBox.shrink();
          return _box(p, const [
            Text('Free version: limited score',
                style: TextStyle(
                    color: Colors.red, fontWeight: FontWeight.bold)),
            Text(
                'Your mocks use only free questions, not all the years, so '
                'these scores are not a fair measure of your readiness. '
                'Activate premium to practise with all available years.'),
          ]);
        },
      ),
      _box(p, [
        const Text('Average score',
            style: TextStyle(fontWeight: FontWeight.bold)),
        if (average == null)
          Text('Finish a mock exam or practice to see your average.',
              style: note)
        else ...[
          Text('${average.score}/${average.outOf}', style: serif(40, p.accent)),
          Text(
              'From $mocks mock ${mocks == 1 ? 'exam' : 'exams'} and '
              '$practised practice ${practised == 1 ? 'question' : 'questions'}.',
              style: note),
        ],
      ]),
      _box(p, [
        const Text('JAMB readiness',
            style: TextStyle(fontWeight: FontWeight.bold)),
        if (ready == null)
          Text('Finish a mock exam to see how ready you are.', style: note)
        else ...[
          Text('$ready%', style: serif(40, p.accent)),
          LinearProgressIndicator(
              value: ready / 100, color: red, backgroundColor: p.tint),
          const SizedBox(height: 8),
          Text(
              '${mocks < 3 ? 'Early estimate: take at least 3 mocks. ' : ''}'
              'Based on your recent mocks in this app. '
              'It does not predict your real JAMB score.',
              style: note),
        ],
      ]),
      _box(p, [
        const Text('Your progress',
            style: TextStyle(fontWeight: FontWeight.bold)),
        Text('Last ${points.length} sessions, mocks and practice', style: note),
        const SizedBox(height: 12),
        SizedBox(height: 140, child: CustomPaint(painter: _Graph(points, p))),
      ]),
    ]);
  }
}

class _Graph extends CustomPainter {
  _Graph(this.points, this.p);

  final List<double> points; // 0 to 100
  final Palette p;

  @override
  void paint(Canvas canvas, Size size) {
    const left = 36.0, pad = 8.0;
    double y(double value) =>
        pad + (size.height - 2 * pad) * (1 - value / 100);

    for (final mark in [0, 50, 100]) {
      final at = y(mark.toDouble());
      canvas.drawLine(
          Offset(left, at), Offset(size.width, at), Paint()..color = p.line);
      final label = TextPainter(
        text: TextSpan(
            text: '$mark%', style: TextStyle(color: p.mute, fontSize: 11)),
        textDirection: TextDirection.ltr,
      )..layout();
      label.paint(canvas, Offset(0, at - label.height / 2));
    }

    final width = size.width - left - 2 * pad;
    final dots = [
      for (var i = 0; i < points.length; i++)
        Offset(
            left +
                pad +
                (points.length == 1
                    ? width / 2
                    : width * i / (points.length - 1)),
            y(points[i])),
    ];
    final line = Paint()
      ..color = p.accent
      ..strokeWidth = 2.5;
    for (var i = 1; i < dots.length; i++) {
      canvas.drawLine(dots[i - 1], dots[i], line);
    }
    for (final dot in dots) {
      canvas.drawCircle(dot, 4, line);
    }
  }

  @override
  bool shouldRepaint(_Graph old) => true;
}
