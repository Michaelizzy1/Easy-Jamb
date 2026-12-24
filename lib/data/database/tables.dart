import 'dart:convert';

import 'package:drift/drift.dart';

/// Stores the four options as a JSON string in one column.
class OptionsConverter extends TypeConverter<List<String>, String> {
  const OptionsConverter();

  @override
  List<String> fromSql(String fromDb) =>
      (jsonDecode(fromDb) as List).cast<String>();

  @override
  String toSql(List<String> value) => jsonEncode(value);
}

class Questions extends Table {
  TextColumn get id => text()();
  TextColumn get subject => text()(); // e.g. 'english', 'mathematics'
  TextColumn get topic => text()();
  IntColumn get year => integer().nullable()();
  TextColumn get passage => text().nullable()();
  TextColumn get image => text().nullable()();
  TextColumn get prompt => text()(); // "question" in the JSON
  TextColumn get options => text().map(const OptionsConverter())();
  IntColumn get answerIndex => integer()();
  TextColumn get explanation => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// One mock exam or practice session.
class Attempts extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get mode => text()(); // 'mock' or 'practice'
  TextColumn get subject => text().nullable()(); // null for a mock exam
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get endsAt => dateTime().nullable()(); // null if untimed
  DateTimeColumn get finishedAt => dateTime().nullable()(); // null = unfinished
  IntColumn get currentIndex => integer().withDefault(const Constant(0))();
}

/// The questions in an attempt, in order, with what the student picked.
class AttemptAnswers extends Table {
  IntColumn get attemptId =>
      integer().references(Attempts, #id, onDelete: KeyAction.cascade)();
  IntColumn get position => integer()();
  TextColumn get questionId => text().references(Questions, #id)();
  IntColumn get pickedIndex => integer().nullable()(); // null = skipped

  @override
  Set<Column<Object>> get primaryKey => {attemptId, position};
}
