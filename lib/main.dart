import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/config/remote_config.dart';
import 'data/database/app_database.dart';
import 'data/providers.dart';
import 'data/seed/question_seeder.dart';
import 'data/sync/sync_service.dart';
import 'features/tests/tests_screen.dart';
import 'features/settings/settings_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load the bundled questions into the local database.
  final db = AppDatabase();
  await QuestionSeeder(db).seed();

  await loadTheme();
  await loadSaved();

  runApp(ProviderScope(
    overrides: [dbProvider.overrideWithValue(db)],
    child: const EasyJambApp(),
  ));

  // In the background, so the app still opens at once without internet.
  unawaited(syncActivation());
  unawaited(syncConfig());
  unawaited(syncQuestions(db));
  unawaited(sendResults());

  // Check again when the student comes back to an app left open.
  AppLifecycleListener(onResume: () {
    unawaited(syncConfig());
    unawaited(syncQuestions(db));
  });
}
