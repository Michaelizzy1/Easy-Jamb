import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../database/app_database.dart';

class QuestionSeeder {
  QuestionSeeder(this.db, {AssetBundle? bundle}) : bundle = bundle ?? rootBundle;

  final AppDatabase db;
  final AssetBundle bundle;

  static const _folder = 'assets/data/questions';
  static const _versionKey = 'questions_version';

  Future<Map<String, dynamic>> _read(String name) async =>
      jsonDecode(await bundle.loadString('$_folder/$name.json'))
          as Map<String, dynamic>;

  /// Loads the question files. In release builds this only happens when
  /// "version" in index.json changes, so raise it whenever you edit questions.
  Future<void> seed() async {
    final index = await _read('index');
    final version = index['version'] as int;
    final prefs = SharedPreferencesAsync();
    if (!kDebugMode && await prefs.getInt(_versionKey) == version) return;

    final rows = <QuestionsCompanion>[];
    for (final subject in (index['subjects'] as List).cast<String>()) {
      final file = await _read(subject);
      final passages = file['passages'] as Map<String, dynamic>? ?? {};

      for (final q in (file['questions'] as List).cast<Map<String, dynamic>>()) {
        final passageId = q['passage'] as String?;
        if (passageId != null && !passages.containsKey(passageId)) {
          throw FormatException('${q['id']}: unknown passage $passageId');
        }
        rows.add(QuestionsCompanion.insert(
          id: q['id'] as String,
          subject: subject,
          topic: q['topic'] as String,
          year: Value(q['year'] as int?),
          passage: Value(passages[passageId] as String?),
          image: Value(q['image'] as String?),
          prompt: q['question'] as String,
          options: (q['options'] as List)
              .whereType<String>()
              .where((o) => o.trim().isNotEmpty)
              .toList(),
          answerIndex: q['answerIndex'] as int,
          explanation: q['explanation'] as String,
        ));
      }
    }

    // Upsert by id. Replacing rows instead would clash with saved answers.
    await db.batch(
      (batch) => batch.insertAllOnConflictUpdate(db.questions, rows),
    );
    // Bundled files may be older than the server, so download everything again.
    await prefs.remove('sync_since');
    await prefs.setInt(_versionKey, version);
  }
}
