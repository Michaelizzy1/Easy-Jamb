import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/access/access_service.dart';
import '../../core/theme/theme.dart';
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
  const ExamScreen({super.key, this.attemptId, this.practice, this.test, this.draft});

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
  bool _armed = false; // Submit needs a second tap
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
      _practice = setup != null;
      if (setup != null) {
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
        _practice = saved.attempt.mode == 'practice';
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
              constraints: const BoxConstraints(maxWidth: 420),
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
              onPressed: () =>
                  _armed ? exam.finish() : setState(() => _armed = true),
              child: Text(_armed
                  ? 'Tap again to submit'
                  : _practice
                      ? 'Finish'
                      : 'Submit'),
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
              style: TextStyle(color: p.accent, fontWeight: FontWeight.bold)),
        ]),
        const SizedBox(height: 16),
        Text(
          '${widget.test?['title'] ?? subjectNames[q.subject] ?? 'Use of English'} · '
          'Question ${i + 1} of ${exam.questions.length}',
          style: TextStyle(color: p.mute, fontSize: 13),
        ),
        if (q.passage != null)
          Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(q.passage!)),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(q.prompt, style: serif(18, p.ink)),
        ),
        for (var o = 0; o < q.options.length; o++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              title: Text('${'ABCD'[o]}.  ${q.options[o]}',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              tileColor: revealed && o == q.answerIndex
                  ? Colors.green.withValues(alpha: 0.2)
                  : exam.pickedAt(i) == o
                      ? p.tint
                      : p.card,
              trailing: !revealed
                  ? null
                  : o == q.answerIndex
                      ? const Icon(Icons.check, color: Colors.green)
                      : exam.pickedAt(i) == o
                          ? Icon(Icons.close, color: p.accent)
                          : null,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                    color: exam.pickedAt(i) == o ? p.accent : p.line),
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
