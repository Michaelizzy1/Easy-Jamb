import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: [Questions, Attempts, AttemptAnswers])
class AppDatabase extends _$AppDatabase {
  /// Tests can pass an in-memory database instead.
  AppDatabase([QueryExecutor? executor])
      : super(executor ?? driftDatabase(name: 'easy_jamb'));

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        beforeOpen: (details) async {
          // SQLite ignores foreign keys unless this is on.
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );
}
