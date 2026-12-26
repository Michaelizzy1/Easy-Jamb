import 'package:drift/drift.dart';

import '../database/app_database.dart';

/// An unfinished or finished session, ready to reload.
class SavedAttempt {
  SavedAttempt(this.attempt, this.questionIds, this.picks);

  final Attempt attempt;
  final List<String> questionIds;
  final Map<int, int> picks;
}

/// One line on the history screen.
class AttemptSummary {
  AttemptSummary(this.attempt, this.correct, this.total, this.mockScore);

  final Attempt attempt;
  final int correct;
  final int total;
  final int mockScore; // sum of subjects, each out of 100

  int get percent => total == 0 ? 0 : (correct * 100 / total).round();
}

class AttemptRepository {
  AttemptRepository(this.db);

  final AppDatabase db;

  Future<int> create({
    required String mode, // 'mock', 'practice' or 'mistakes'
    String? subject,
    required List<Question> questions,
    DateTime? endsAt,
  }) {
    return db.transaction(() async {
      final id = await db.into(db.attempts).insert(
            AttemptsCompanion.insert(
              mode: mode,
              subject: Value(subject),
              startedAt: DateTime.now(),
              endsAt: Value(endsAt),
            ),
          );
      await db.batch((batch) {
        batch.insertAll(db.attemptAnswers, [
          for (var i = 0; i < questions.length; i++)
            AttemptAnswersCompanion.insert(
              attemptId: id,
              position: i,
              questionId: questions[i].id,
            ),
        ]);
      });
      return id;
    });
  }

  Future<void> savePick(int id, int position, int option) async {
    await (db.update(db.attemptAnswers)
          ..where(
            (a) => a.attemptId.equals(id) & a.position.equals(position),
          ))
        .write(AttemptAnswersCompanion(pickedIndex: Value(option)));
  }

  Future<void> saveIndex(int id, int position) =>
      _update(id, AttemptsCompanion(currentIndex: Value(position)));

  Future<void> finish(int id) =>
      _update(id, AttemptsCompanion(finishedAt: Value(DateTime.now())));

  Future<void> _update(int id, AttemptsCompanion changes) async {
    await (db.update(db.attempts)..where((a) => a.id.equals(id)))
        .write(changes);
  }

  Future<SavedAttempt> load(int id) async {
    final attempt = await (db.select(db.attempts)
          ..where((a) => a.id.equals(id)))
        .getSingle();
    final answers = await (db.select(db.attemptAnswers)
          ..where((a) => a.attemptId.equals(id))
          ..orderBy([(a) => OrderingTerm.asc(a.position)]))
        .get();
    return SavedAttempt(
      attempt,
      [for (final a in answers) a.questionId],
      {
        for (final a in answers)
          if (a.pickedIndex != null) a.position: a.pickedIndex!,
      },
    );
  }

  /// For "Continue where you stopped".
  Future<Attempt?> latestUnfinished() {
    return (db.select(db.attempts)
          ..where((a) => a.finishedAt.isNull())
          ..orderBy([(a) => OrderingTerm.desc(a.id)])
          ..limit(1))
        .getSingleOrNull();
  }

  Future<List<AttemptSummary>> history({int limit = 20}) async {
    final attempts = await (db.select(db.attempts)
          ..where((a) =>
              a.finishedAt.isNotNull() & a.mode.equals('mistakes').not())
          ..orderBy([(a) => OrderingTerm.desc(a.id)])
          ..limit(limit))
        .get();

    final result = <AttemptSummary>[];
    for (final attempt in attempts) {
      final rows = await (db.select(db.attemptAnswers).join([
        innerJoin(
          db.questions,
          db.questions.id.equalsExp(db.attemptAnswers.questionId),
        ),
      ])
            ..where(db.attemptAnswers.attemptId.equals(attempt.id)))
          .get();

      final totals = <String, int>{};
      final rights = <String, int>{};
      for (final row in rows) {
        final q = row.readTable(db.questions);
        final a = row.readTable(db.attemptAnswers);
        totals[q.subject] = (totals[q.subject] ?? 0) + 1;
        rights[q.subject] = (rights[q.subject] ?? 0) +
            (a.pickedIndex == q.answerIndex ? 1 : 0);
      }

      var correct = 0, score = 0;
      for (final s in totals.keys) {
        correct += rights[s]!;
        score += (rights[s]! * 100 / totals[s]!).round();
      }
      result.add(AttemptSummary(attempt, correct, rows.length, score));
    }
    return result;
  }

  /// Answers are deleted too, through the cascade.
  Future<void> clear() async {
    await db.delete(db.attempts).go();
  }
}
