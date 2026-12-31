import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/access/access_service.dart';
import '../database/app_database.dart';

class QuestionRepository {
  QuestionRepository(this.db);

  final AppDatabase db;

  /// Random questions for practice. A null topic or year means "all".
  Future<List<Question>> practice({
    required String subject,
    String? topic,
    int? year,
    int limit = 20,
    bool premium = false,
    bool undated = false, // questions with no year: premium mocks only
  }) {
    final query = db.select(db.questions)
      ..where((q) => q.subject.equals(subject) & q.id.isNotIn(removedIds));
    if (!undated) query.where((q) => q.year.isNotNull());
    if (!premium) query.where((q) => q.year.isIn(freeYears));
    if (topic != null) query.where((q) => q.topic.equals(topic));
    if (year != null) query.where((q) => q.year.equals(year));
    query
      ..orderBy([(q) => OrderingTerm.random()])
      ..limit(limit);
    return query.get();
  }

  /// English plus the chosen subjects, grouped by subject.
  Future<List<Question>> mockExam(
    List<String> others, {
    int englishCount = 60,
    int otherCount = 40,
    bool premium = false,
  }) async {
    final paper = await practice(
        subject: 'english',
        limit: englishCount,
        premium: premium,
        undated: premium);
    for (final subject in others) {
      paper.addAll(await practice(
          subject: subject,
          limit: otherCount,
          premium: premium,
          undated: premium));
    }
    return paper;
  }

  /// Questions whose latest answer, in a finished attempt, was wrong.
  Stream<List<Question>> mistakes({bool premium = false}) {
    final query = db.select(db.attemptAnswers).join([
      innerJoin(db.attempts,
          db.attempts.id.equalsExp(db.attemptAnswers.attemptId)),
      innerJoin(db.questions,
          db.questions.id.equalsExp(db.attemptAnswers.questionId)),
    ])
      ..where(db.attempts.finishedAt.isNotNull() &
          db.attemptAnswers.pickedIndex.isNotNull())
      ..orderBy([OrderingTerm.asc(db.attempts.id)]);
    return query.watch().map((rows) {
      final wrong = <String, Question>{};
      for (final row in rows) {
        final q = row.readTable(db.questions);
        // A later right answer takes the question off the list.
        if (row.readTable(db.attemptAnswers).pickedIndex == q.answerIndex) {
          wrong.remove(q.id);
        } else {
          wrong[q.id] = q;
        }
      }
      return [
        for (final q in wrong.values)
          if (!removedIds.contains(q.id) &&
              (premium || freeYears.contains(q.year)))
            q,
      ];
    });
  }

  /// Fetches questions in the order given, e.g. to resume an attempt.
  Future<List<Question>> byIds(List<String> ids) async {
    final found =
        await (db.select(db.questions)..where((q) => q.id.isIn(ids))).get();
    final byId = {for (final q in found) q.id: q};
    return [
      for (final id in ids)
        if (byId[id] != null) byId[id]!,
    ];
  }

  Future<List<String>> topics(String subject) async {
    final column = db.questions.topic;
    final query = db.selectOnly(db.questions, distinct: true)
      ..addColumns([column])
      ..where(db.questions.subject.equals(subject) &
          db.questions.year.isNotNull() &
          db.questions.id.isNotIn(removedIds))
      ..orderBy([OrderingTerm.asc(column)]);
    final rows = await query.get();
    return rows.map((row) => row.read(column)!).toList();
  }

  /// Newest first, including years the server has that are not on the phone.
  Future<List<int>> years(String subject) async {
    final column = db.questions.year;
    final query = db.selectOnly(db.questions, distinct: true)
      ..addColumns([column])
      ..where(db.questions.subject.equals(subject) &
          column.isNotNull() &
          db.questions.id.isNotIn(removedIds))
      ..orderBy([OrderingTerm.desc(column)]);
    final rows = await query.get();
    final saved =
        await SharedPreferencesAsync().getString('server_years');
    final online = saved == null
        ? null
        : (jsonDecode(saved) as Map<String, dynamic>)[subject] as List?;
    final years = <int>{
      for (final row in rows) row.read(column)!,
      ...?online?.cast<int>(),
    }.toList();
    return years..sort((a, b) => b.compareTo(a));
  }
}
