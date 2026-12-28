import 'package:flutter/material.dart';

import '../../core/theme/theme.dart';
import '../../data/database/app_database.dart';
import '../subjects/subject_store.dart';
import 'question_image.dart';

class ResultScreen extends StatefulWidget {
  const ResultScreen({
    super.key,
    required this.questions,
    required this.picks,
    required this.subjectScores,
    this.practice = false,
  });

  final bool practice;

  final List<Question> questions;
  final Map<int, int> picks; // position -> chosen option
  final Map<String, int> subjectScores; // each out of 100

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  bool _missedOnly = false;

  String _name(String subject) => subjectNames[subject] ?? 'Use of English';

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final questions = widget.questions;
    final picks = widget.picks;

    var correct = 0;
    final missed = <int>[];
    for (var i = 0; i < questions.length; i++) {
      if (picks[i] == questions[i].answerIndex) {
        correct++;
      } else {
        missed.add(i);
      }
    }
    final skipped = questions.length - picks.length;
    final wrong = questions.length - correct - skipped;
    final total = widget.subjectScores.values.fold(0, (a, b) => a + b);
    final shown = _missedOnly ? missed : List.generate(questions.length, (i) => i);

    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: pageWidth),
            child: ListView.builder(
              padding: const EdgeInsets.all(20),
              itemCount: shown.length + 1,
              itemBuilder: (context, n) => n == 0
                  ? _summary(p, total, correct, wrong, skipped)
                  : _correction(p, shown[n - 1]),
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: red,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.all(16),
            ),
            onPressed: () => Navigator.pop(context),
            child: const Text('Back to home'),
          ),
        ),
      ),
    );
  }

  Widget _summary(Palette p, int total, int correct, int wrong, int skipped) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Your result', style: serif(28, p.ink)),
        Container(
          margin: const EdgeInsets.symmetric(vertical: 16),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
              color: red, borderRadius: BorderRadius.circular(24)),
          child: Column(children: [
            Text(
                widget.practice
                    ? '${(correct * 100 / widget.questions.length).round()}%'
                    : '$total/400',
                style: serif(48, Colors.white)),
            Text('$correct of ${widget.questions.length} correct',
                style: const TextStyle(color: Colors.white)),
          ]),
        ),
        Text('Correct: $correct · Wrong: $wrong · Skipped: $skipped'),
        const SizedBox(height: 12),
        for (final s in widget.subjectScores.entries)
          if (!widget.practice)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [Text(_name(s.key)), Text('${s.value}/100')]),
          ),
        const SizedBox(height: 24),
        Text('Corrections', style: serif(18, p.ink)),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          activeColor: red,
          title: const Text('Show only missed questions'),
          value: _missedOnly,
          onChanged: (on) => setState(() => _missedOnly = on!),
        ),
      ]);

  Widget _correction(Palette p, int i) {
    final q = widget.questions[i];
    final pick = widget.picks[i];
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(_name(q.subject), style: TextStyle(color: p.mute, fontSize: 13)),
        if (q.passage != null)
          Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(q.passage!)),
        const SizedBox(height: 6),
        Text('${i + 1}. ${q.prompt}',
            style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        if (q.image?.startsWith('data:') ?? false)
          QuestionImage(q.image!, key: ValueKey(q.id)),
        Text('Your answer: ${pick == null ? 'Skipped' : q.options[pick]}'),
        Text('Correct answer: ${q.options[q.answerIndex]}'),
        const SizedBox(height: 6),
        Text(q.explanation, style: TextStyle(color: p.mute)),
      ]),
    );
  }
}
