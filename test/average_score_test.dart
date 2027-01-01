import 'package:easy_jamb/data/database/app_database.dart';
import 'package:easy_jamb/data/repositories/attempt_repository.dart';
import 'package:easy_jamb/features/history/progress_panel.dart';
import 'package:flutter_test/flutter_test.dart';

AttemptSummary summary(String mode,
        {int correct = 0, int total = 0, int mockScore = 0}) =>
    AttemptSummary(
        Attempt(id: 1, mode: mode, startedAt: DateTime(2026), currentIndex: 0),
        correct,
        total,
        mockScore);

void main() {
  test('practice adds its own marks to the average', () {
    final mock = summary('mock', mockScore: 200);
    final practice = summary('practice', correct: 15, total: 20);
    expect(averageScore([]), isNull);
    expect(averageScore([mock]), (score: 200, outOf: 400));
    // No mock yet: 20 questions are out of 50, 40 are out of 100.
    expect(averageScore([practice]), (score: 38, outOf: 50));
    expect(averageScore([summary('practice', correct: 30, total: 40)]),
        (score: 75, outOf: 100));
    // (200 + 37.5) out of (400 + 50), shown out of 400.
    expect(averageScore([mock, practice]), (score: 211, outOf: 400));
    // Over 400 marks of practice is brought back to 400.
    expect(averageScore([summary('practice', correct: 100, total: 200)]),
        (score: 200, outOf: 400));
  });
}
