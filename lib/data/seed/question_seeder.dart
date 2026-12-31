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

  Future<dynamic> _read(String path) async =>
      jsonDecode(await bundle.loadString(path));

  /// Every question file in the folder, so none has to be listed by hand.
  Future<List<String>> _files() async {
    final manifest = await AssetManifest.loadFromAssetBundle(bundle);
    return [
      for (final path in manifest.listAssets())
        if (path.startsWith('$_folder/') &&
            path.endsWith('.json') &&
            !path.endsWith('/index.json'))
          path,
    ]..sort();
  }

  /// Loads the question files. In release builds this happens again when files
  /// are added or removed, or when "version" in index.json changes, so raise
  /// it whenever you edit questions inside a file.
  Future<void> seed() async {
    final index = await _read('$_folder/index.json') as Map<String, dynamic>;
    final version = index['version'] as int;
    final prefs = SharedPreferencesAsync();
    final files = await _files();
    final names = files.join(',');
    if (!kDebugMode &&
        await prefs.getInt(_versionKey) == version &&
        await prefs.getString('question_files') == names) {
      return;
    }

    final rows = <QuestionsCompanion>[];
    var skipped = false;
    for (final path in files) {
      // A file with a mistake is left out whole; the others still load.
      try {
        final found = <QuestionsCompanion>[];
        final file = await _read(path);
        // Anything without a subject heading, like a plain list, is skipped.
        if (file is! Map<String, dynamic> || file['subject'] is! String) continue;
        final passages = file['passages'] as Map<String, dynamic>? ?? {};

        for (final q in (file['questions'] as List).cast<Map<String, dynamic>>()) {
          final answer = q['answerIndex'] as int;
          final choices = (q['options'] as List)
              .where((o) => o is String && o.trim().isNotEmpty)
              .length;
          if (answer < 0 || answer >= choices) {
            throw FormatException('${q['id']}: answerIndex has no option');
          }
          final passageId = q['passage'] as String?;
          if (passageId != null && !passages.containsKey(passageId)) {
            throw FormatException('${q['id']}: unknown passage $passageId');
          }
          found.add(QuestionsCompanion.insert(
            id: q['id'] as String,
            // A file may be one year of a subject, e.g. english_2015.
            subject: file['subject'] as String,
            topic: q['topic'] as String,
            year: Value((q['year'] ?? file['year']) as int?),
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
        rows.addAll(found);
      } catch (error) {
        skipped = true;
        debugPrint('Skipped $path: $error');
      }
    }

    // Upsert by id. Replacing rows instead would clash with saved answers.
    await db.batch(
      (batch) => batch.insertAllOnConflictUpdate(db.questions, rows),
    );
    // Bundled files may be older than the server, so download everything again.
    await prefs.remove('sync_since');
    // Not marked as done while a file is skipped, so it is tried again.
    if (skipped) return;
    await prefs.setInt(_versionKey, version);
    await prefs.setString('question_files', names);
  }
}
