import 'package:flutter_test/flutter_test.dart';
import 'package:easy_jamb/data/database/app_database.dart';
import 'package:easy_jamb/features/mock_exam/exam_controller.dart';

Question question(String id, String subject) => Question(
      id: id,
      subject: subject,
      topic: 'test',
      prompt: 'Question $id',
      options: const ['A', 'B', 'C', 'D'],
      answerIndex: 1,
      explanation: 'Because B.',
    );

void main() {
  final questions = [
    question('e1', 'english'),
    question('e2', 'english'),
    question('m1', 'mathematics'),
    question('m2', 'mathematics'),
  ];

  test('counts correct, wrong and skipped, and scales subjects', () {
    final exam = ExamController(questions: questions);
    exam.select(1); // right
    exam.next();
    exam.select(1); // right
    exam.next();
    exam.select(1); // right
    exam.next(); // last one skipped

    expect(exam.correctCount, 3);
    expect(exam.wrongCount, 0);
    expect(exam.skippedCount, 1);
    expect(exam.subjectScores, {'english': 100, 'mathematics': 50});
    expect(exam.mockScore, 150);
  });

  test('mock answers can change, practice answers lock', () {
    final mock = ExamController(questions: questions);
    mock.select(0);
    mock.select(1);
    expect(mock.pickedAt(0), 1);

    final practice =
        ExamController(questions: questions, instantFeedback: true);
    practice.select(0);
    practice.select(1);
    expect(practice.pickedAt(0), 0);
    expect(practice.isRevealed(0), isTrue);
  });

  test('navigation stays within the paper', () {
    final exam = ExamController(questions: questions);
    exam.previous();
    expect(exam.index, 0);
    exam.goTo(99);
    expect(exam.index, 0);
  });

  test('submits once when time runs out and rejects late answers', () {
    var time = DateTime(2027, 1, 1, 9);
    var finishes = 0;
    final exam = ExamController(
      questions: questions,
      duration: const Duration(hours: 2),
      now: () => time,
      onFinished: () => finishes++,
    );

    time = time.add(const Duration(hours: 1));
    exam.tick();
    expect(exam.remaining, const Duration(hours: 1));
    expect(exam.isFinished, isFalse);

    time = time.add(const Duration(hours: 2));
    exam.select(1); // too late, and before any tick
    exam.tick();

    expect(exam.isFinished, isTrue);
    expect(exam.remaining, Duration.zero);
    expect(exam.pickedAt(0), isNull);
    expect(finishes, 1);
  });
}
