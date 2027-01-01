import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Keys match the "subject" field in questions.json.
const subjectNames = <String, String>{
  'mathematics': 'Mathematics',
  'physics': 'Physics',
  'chemistry': 'Chemistry',
  'biology': 'Biology',
  'economics': 'Economics',
  'government': 'Government',
  'literature': 'Literature in English',
  'commerce': 'Commerce',
  'accounting': 'Accounting',
  'geography': 'Geography',
  'crs': 'CRS',
  'irs': 'IRS',
  'computer': 'Computer Studies',
  'history': 'history',
};

/// The three subjects taken alongside English.
class SubjectStore {
  static const _key = 'my_subjects';

  /// Goes up after each save, so screens can reload.
  static final changes = ValueNotifier(0);

  static Future<List<String>> load() async {
    final saved = await SharedPreferencesAsync().getStringList(_key);
    return saved ?? ['mathematics', 'physics', 'chemistry'];
  }

  static Future<void> save(List<String> subjects) async {
    await SharedPreferencesAsync().setStringList(_key, subjects);
    changes.value++;
  }
}
