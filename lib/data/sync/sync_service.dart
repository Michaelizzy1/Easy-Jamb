import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/access/access_service.dart';
import '../../core/config/env.dart';
import '../../core/config/remote_config.dart';
import '../database/app_database.dart';
import '../../features/premium/premium_screen.dart';

Future<String> _get(Uri uri, [Map<String, String>? headers]) async {
  final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 30));
  if (response.statusCode != 200) {
    throw Exception('$uri returned ${response.statusCode}');
  }
  return utf8.decode(response.bodyBytes);
}

Future<void> syncConfig() async {
  try {
    final raw = await _get(apiUri('config/'));
    applyConfig(jsonDecode(raw) as Map<String, dynamic>);
    await SharedPreferencesAsync().setString('remote_config', raw);
  } catch (e) {
    debugPrint('Config sync failed: $e');
  }
}

/// Asks whether premium was turned off. Offline, the last answer stays.
Future<void> syncActivation() async {
  try {
    final prefs = SharedPreferencesAsync();
    final id = await prefs.getString('device_id');
    if (id == null) return;
    final data = jsonDecode(await _get(apiUri('activation/', {'device_id': id})))
        as Map<String, dynamic>;
    await prefs.setBool('premium_revoked', data['revoked'] as bool);
    await isPremium(); // refresh the badge
  } catch (e) {
    debugPrint('Activation check failed: $e');
  }
}

/// Downloads new and changed questions since the last successful sync.
Future<void> syncQuestions(AppDatabase db) async {
  try {
    final prefs = SharedPreferencesAsync();
    // A new server address means starting again from the beginning.
    final sameServer = await prefs.getString('sync_server') == apiUrl;
    final id = await prefs.getString('device_id');
    final code = await prefs.getString('activation_code');
    final revoked = await prefs.getBool('premium_revoked') ?? false;
    // Activating or revoking changes what the server sends: start again.
    final access = '${code ?? ''}|$revoked';
    final sameAccess = await prefs.getString('sync_access') == access;
    final since =
        sameServer && sameAccess ? await prefs.getString('sync_since') : null;
    final data = jsonDecode(await _get(
        apiUri('questions/', since == null ? null : {'since': since}), {
      if (id != null && code != null) ...{
        'X-Device-Id': id,
        'X-Activation-Code': code,
      },
    })) as Map<String, dynamic>;

    final rows = [
      for (final q in (data['questions'] as List).cast<Map<String, dynamic>>())
        QuestionsCompanion.insert(
          id: q['id'] as String,
          subject: q['subject'] as String,
          topic: q['topic'] as String,
          year: Value(q['year'] as int?),
          passage: Value(q['passage'] as String?),
          prompt: q['question'] as String,
          options: (q['options'] as List)
              .whereType<String>()
              .where((o) => o.trim().isNotEmpty)
              .toList(),
          answerIndex: q['answerIndex'] as int,
          explanation: q['explanation'] as String,
          image: Value(q['image'] as String?),
        ),
    ];
    await db.batch(
        (batch) => batch.insertAllOnConflictUpdate(db.questions, rows));

    // Removed rows are hidden, not deleted: saved attempts still use them.
    final removed = {if (sameServer) ...removedIds}
      ..removeAll(rows.map((r) => r.id.value))
      ..addAll((data['removed'] as List).cast<String>());
    removedIds = removed;
    await prefs.setStringList('removed_ids', removed.toList());
    // Years the server has, including ones this phone may not download.
    if (data['years'] != null) {
      await prefs.setString('server_years', jsonEncode(data['years']));
    }
    await prefs.setString('sync_server', apiUrl);
    await prefs.setString('sync_access', access);
    await prefs.setString('sync_since', data['server_time'] as String);
  } catch (e) {
    debugPrint('Question sync failed: $e');
  }
}
