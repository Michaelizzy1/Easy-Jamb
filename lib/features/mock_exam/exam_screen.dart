import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/access/access_service.dart';
import '../../core/theme/theme.dart';
import 'calculator.dart';
import 'question_image.dart';
import '../../data/database/app_database.dart';
import '../../data/providers.dart';
import '../../data/repositories/attempt_repository.dart';
import '../../data/repositories/question_repository.dart';
import '../premium/premium_screen.dart';
import '../subjects/subject_store.dart';
import '../tests/tests_screen.dart';
import 'exam_controller.dart';
import 'result_screen.dart';

typedef PracticeConfig = ({
  String subject,
  String? topic,
  int? year,
  int count,
  bool timed,
});

class ExamScreen extends ConsumerStatefulWidget {
  const ExamScreen(
      {super.key,
      this.attemptId,
      this.practice,
      this.mistakes,
      this.test,
      this.draft});

  /// Set to practise these question ids again.
  final List<String>? mistakes;

  /// Set to resume a saved attempt; null starts a new mock.
  final int? attemptId;

  /// Set to start a new practice session.
  final PracticeConfig? practice;

  /// Set both to run an uploaded test with the student's saved progress.
  final Json? test;
  final Json? draft;

  @override
  ConsumerState<ExamScreen> createState() => _ExamScreenState();
}

class _ExamScreenState extends ConsumerState<ExamScreen> {
  final _scroll = ScrollController();
  ExamController? _exam;
  String? _error;
  bool _practice = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (widget.test != null) {
      _loadTest();
      return;
    }
    try {
      final db = ref.read(dbProvider);
      final attempts = AttemptRepository(db);
      final questions = QuestionRepository(db);

      final int id;
      final List<Question> paper;
      final DateTime? endsAt;
      var picks = <int, int>{};
      var startIndex = 0;

      final resumeId = widget.attemptId;
      final setup = widget.practice;
      final premium = await isPremium();
      final mistakes = widget.mistakes;
      _practice = setup != null || mistakes != null;
      if (mistakes != null) {
        paper = await questions.byIds(mistakes);
        if (paper.isEmpty) {
          _fail('These questions are no longer available.');
          return;
        }
        if (!mounted) return;
        endsAt = null;
        id = await attempts.create(
            mode: 'mistakes', // corrections are not scored in History
            subject: paper.first.subject,
            questions: paper);
      } else if (setup != null) {
        paper = await questions.practice(
            subject: setup.subject,
            topic: setup.topic,
            year: setup.year,
            limit: premium || setup.count <= freePracticeLimit
                ? setup.count
                : freePracticeLimit,
            premium: premium);
        if (paper.isEmpty) {
          _fail('No questions match that topic and year.');
          return;
        }
        if (!mounted) return;
        endsAt = setup.timed
            ? DateTime.now().add(Duration(minutes: paper.length))
            : null;
        id = await attempts.create(
            mode: 'practice',
            subject: setup.subject,
            questions: paper,
            endsAt: endsAt);
      } else if (resumeId == null) {
        final subjects = await SubjectStore.load();
        paper = await questions.mockExam(subjects, premium: premium);

        final found = {for (final q in paper) q.subject};
        final missing = [
          for (final s in ['english', ...subjects])
            if (!found.contains(s)) subjectNames[s] ?? 'English'
        ];
        if (missing.isNotEmpty) {
          _fail('No questions yet for ${missing.join(', ')}. '
              'Change your subjects.');
          return;
        }

        if (!mounted) return;
        endsAt = DateTime.now().add(const Duration(hours: 2));
        id = await attempts.create(
            mode: 'mock', questions: paper, endsAt: endsAt);
      } else {
        final saved = await attempts.load(resumeId);
        paper = await questions.byIds(saved.questionIds);
        // Saved answers are matched by position, so all must still exist.
        if (paper.length != saved.questionIds.length) {
          _fail('Some questions in this exam were removed. Start a new one.');
          return;
        }
        id = resumeId;
        endsAt = saved.attempt.endsAt;
        _practice = saved.attempt.mode != 'mock';
        picks = saved.picks;
        startIndex = saved.attempt.currentIndex;
      }
      if (!mounted) return;

      final exam = ExamController(
        questions: paper,
        endsAt: endsAt,
        instantFeedback: _practice,
        picks: picks,
        startIndex: startIndex,
        onPick: (position, option) => attempts.savePick(id, position, option),
        onMove: (position) {
          attempts.saveIndex(id, position);
          if (_scroll.hasClients) _scroll.jumpTo(0);
        },
        onFinished: () async {
          await attempts.finish(id);
          _showResult();
        },
      );
      setState(() => _exam = exam);
      exam.start(); // submits at once if the time has already run out
    } catch (e) {
      _fail('Could not start: $e');
    }
  }

  void _loadTest() {
    final test = widget.test!;
    final draft = widget.draft!;
    final paper = testQuestions(test);
    final answers = draft['answers'] as Map<String, dynamic>;
    final exam = ExamController(
      questions: paper,
      endsAt: DateTime.parse(draft['endsAt'] as String),
      picks: {
        for (var i = 0; i < paper.length; i++)
          if (answers[paper[i].id] != null) i: answers[paper[i].id] as int,
      },
      startIndex: draft['index'] as int? ?? 0,
      onPick: (position, option) {
        answers[paper[position].id] = option;
        saveDraft(draft);
      },
      onMove: (position) {
        draft['index'] = position;
        saveDraft(draft);
        if (_scroll.hasClients) _scroll.jumpTo(0);
      },
      onFinished: () async {
        await submitTest(test, draft);
        if (!mounted) return;
        final route = ModalRoute.of(context)!;
        final navigator = Navigator.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Test submitted.')));
        navigator.popUntil((r) => r == route);
        navigator.pop();
      },
    );
    setState(() => _exam = exam);
    exam.start();
  }

  void _fail(String message) {
    if (mounted) setState(() => _error = message);
  }

  void _showResult() {
    if (!mounted) return;
    final exam = _exam!;
    final route = ModalRoute.of(context)!;
    final navigator = Navigator.of(context);
    navigator.popUntil((r) => r == route); // close an open Quit dialog
    navigator.pushReplacement(MaterialPageRoute<void>(
      builder: (_) => ResultScreen(
        practice: _practice,
        questions: exam.questions,
        picks: {
          for (var i = 0; i < exam.questions.length; i++)
            if (exam.pickedAt(i) != null) i: exam.pickedAt(i)!,
        },
        subjectScores: exam.subjectScores,
      ),
    ));
  }

  Future<void> _submit() async {
    final exam = _exam!;
    final total = exam.questions.length;
    final answered = [
      for (var n = 0; n < total; n++)
        if (exam.pickedAt(n) != null) n,
    ].length;
    final word = _practice ? 'Finish' : 'Submit';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('$word now?'),
        content: Text('You have answered $answered of $total questions.'
            '${answered < total ? '\n\n${total - answered} left unanswered.' : ''}'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Go back')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true), child: Text(word)),
        ],
      ),
    );
    if (ok == true && mounted) exam.finish();
  }

  Future<void> _quit() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Quit for now?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Stay')),
          TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Quit')),
        ],
      ),
    );
    if (leave == true && mounted) Navigator.pop(context);
  }

  @override
  void dispose() {
    _exam?.dispose();
    _scroll.dispose();
    super.dispose();
  }

  String _clock(Duration d) => [d.inHours, d.inMinutes % 60, d.inSeconds % 60]
      .map((n) => '$n'.padLeft(2, '0'))
      .join(':');

  final _calculator = CalculatorState();
  bool _showCalculator = false;

  /// One tab per subject; tapping it jumps to where the student left off.
  Widget _subjectTabs(Palette p, ExamController exam) {
    final positions = <String, List<int>>{};
    for (var n = 0; n < exam.questions.length; n++) {
      (positions[exam.questions[n].subject] ??= []).add(n);
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (final entry in positions.entries)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              selectedColor: p.tint,
              label: Text(
                  '${subjectNames[entry.key] ?? 'English'} '
                  '${entry.value.where((n) => exam.pickedAt(n) != null).length}'
                  '/${entry.value.length}'),
              selected: exam.current.subject == entry.key,
              onSelected: (_) {
                if (exam.current.subject == entry.key) return;
                // First unanswered question, or the first one if all done.
                exam.goTo(entry.value.firstWhere(
                    (n) => exam.pickedAt(n) == null,
                    orElse: () => entry.value.first));
              },
            ),
          ),
      ]),
    );
  }

  /// True once 70% of the allowed time has been used.
  bool _runningOut(ExamController exam) {
    final left = exam.remaining;
    if (left == null) return false;
    final minutes = widget.test != null
        ? widget.test!['minutes'] as int
        : _practice
            ? exam.questions.length
            : 120;
    return left.inSeconds <= minutes * 60 * 3 ~/ 10;
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final exam = _exam;
    if (exam == null) {
      return Scaffold(
        backgroundColor: p.bg,
        appBar: AppBar(backgroundColor: p.bg),
        body: Center(
          child: _error == null
              ? const CircularProgressIndicator()
              : Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(_error!, textAlign: TextAlign.center),
                ),
        ),
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _quit();
      },
      child: Scaffold(
        backgroundColor: p.bg,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: pageWidth),
              child: ListenableBuilder(
                listenable: exam,
                builder: (context, _) => _paper(p, exam),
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
              onPressed: _submit,
              child: Text(_practice ? 'Finish' : 'Submit'),
            ),
          ),
        ),
      ),
    );
  }

  Widget _paper(Palette p, ExamController exam) {
    final q = exam.current;
    final i = exam.index;
    // Never show answers in a test, even for the moment before it closes.
    final revealed = widget.test == null && exam.isRevealed(i);
    const bold = TextStyle(fontWeight: FontWeight.bold);
    return ListView(
      controller: _scroll,
      padding: const EdgeInsets.all(20),
      children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: p.ink),
            onPressed: _quit,
            child: const Text('✕ Quit', style: bold),
          ),
          Text(
              widget.test != null
                  ? 'Test'
                  : _practice
                      ? 'Practice'
                      : 'Mock exam',
              style: bold),
          Text(exam.remaining == null ? '' : _clock(exam.remaining!),
              style: TextStyle(
                  color: _runningOut(exam) ? Colors.red : p.accent,
                  fontWeight: FontWeight.bold)),
        ]),
        const SizedBox(height: 16),
        if (widget.test == null && !_practice) _subjectTabs(p, exam),
        Row(children: [
          Expanded(
            child: Text(
              '${widget.test?['title'] ?? subjectNames[q.subject] ?? 'Use of English'} · '
              'Question ${i + 1} of ${exam.questions.length}',
              style: TextStyle(color: p.mute, fontSize: 13),
            ),
          ),
          if (_showCalculator)
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: p.accent),
              icon: const Icon(Icons.calculate, size: 32),
              label: const Text('Hide calculator'),
              onPressed: () => setState(() => _showCalculator = false),
            )
          else
            IconButton(
              iconSize: 32,
              color: p.accent,
              tooltip: 'Calculator',
              icon: const Icon(Icons.calculate_outlined),
              onPressed: () => setState(() => _showCalculator = true),
            ),
        ]),
        if (_showCalculator)
          Align(
            alignment: Alignment.centerRight,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Calculator(state: _calculator),
            ),
          ),
        if (q.passage != null)
          Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(q.passage!,
                  style: const TextStyle(
                      fontFamily: 'Manrope', fontSize: 16, height: 1.55))),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(q.prompt,
              style: TextStyle(
                  fontFamily: 'Manrope',
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  height: 1.45,
                  color: p.ink)),
        ),
        if (q.image?.startsWith('data:') ?? false)
          QuestionImage(q.image!, key: ValueKey(q.id)),
        for (var o = 0; o < q.options.length; o++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              title: Text('${'ABCDE'[o]}.  ${q.options[o]}',
                  style: const TextStyle(
                      fontFamily: 'Manrope', fontSize: 16, height: 1.4, fontWeight: FontWeight.w700)),
              tileColor: revealed && o == q.answerIndex
                  ? Colors.green.withValues(alpha: 0.2)
                  : exam.pickedAt(i) == o
                      ? (revealed ? Colors.red.withValues(alpha: 0.15) : p.tint)
                      : p.card,
              trailing: !revealed
                  ? null
                  : o == q.answerIndex
                      ? const Icon(Icons.check, color: Colors.green)
                      : exam.pickedAt(i) == o
                          ? const Icon(Icons.close, color: Colors.red)
                          : null,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                    color: exam.pickedAt(i) != o
                        ? p.line
                        : revealed && o != q.answerIndex
                            ? Colors.red
                            : p.accent),
              ),
              onTap: () => exam.select(o),
            ),
          ),
        if (revealed)
          Text(q.explanation, style: TextStyle(color: p.mute)),
        const SizedBox(height: 8),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          OutlinedButton(
              onPressed: i == 0 ? null : exam.previous,
              child: const Text('Previous')),
          OutlinedButton(
              onPressed:
                  i == exam.questions.length - 1 ? null : exam.next,
              child: const Text('Next')),
        ]),
        const SizedBox(height: 20),
        SizedBox(
          height: 192,
          child: GridView.builder(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 48,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8),
            itemCount: exam.questions.length,
            itemBuilder: (_, n) {
              final done = exam.pickedAt(n) != null;
              return InkWell(
                onTap: () => exam.goTo(n),
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: done ? red : null,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                        color: n == i ? p.ink : p.line,
                        width: n == i ? 2 : 1),
                  ),
                  child: Text('${n + 1}',
                      style: TextStyle(color: done ? Colors.white : p.ink)),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
