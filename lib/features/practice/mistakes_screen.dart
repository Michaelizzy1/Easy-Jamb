import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/access/access_service.dart';
import '../../core/theme/theme.dart';
import '../../data/database/app_database.dart';
import '../../data/providers.dart';
import '../../data/repositories/question_repository.dart';
import '../home/app_tabs.dart';
import '../home/home_screen.dart';
import '../mock_exam/exam_screen.dart';
import '../premium/premium_screen.dart';
import 'practice_setup_screen.dart';

/// The Mistakes tab: questions whose latest answer was wrong.
class MistakesScreen extends ConsumerStatefulWidget {
  const MistakesScreen({super.key});

  @override
  ConsumerState<MistakesScreen> createState() => _MistakesState();
}

class _MistakesState extends ConsumerState<MistakesScreen> {
  late final Stream<List<Question>> _mistakes = _watch();

  // Updates by itself after each finished exam.
  Stream<List<Question>> _watch() async* {
    final repository = QuestionRepository(ref.read(dbProvider));
    yield* repository.mistakes(premium: await isPremium());
  }

  void _practise(String subject, List<Question> questions) {
    final ids = [for (final q in questions) q.id]..shuffle();
    Navigator.push(
      context,
      MaterialPageRoute<void>(
          builder: (_) =>
              ExamScreen(mistakes: ids.take(freePracticeLimit).toList())),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Scaffold(
      backgroundColor: p.bg,
      bottomNavigationBar: const AppTabs(2),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: pageWidth),
            child: ListView(padding: const EdgeInsets.all(20), children: [
              Text('Practise your mistakes', style: serif(28, p.ink)),
              Text('Get a question right and it leaves this list.',
                  style: TextStyle(color: p.mute)),
              const SizedBox(height: 16),
              StreamBuilder(
                stream: _mistakes,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return const Text('Could not load your mistakes.');
                  }
                  final list = snapshot.data;
                  if (list == null) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (list.isEmpty) {
                    return const Text('No mistakes to practise yet. Finish a '
                        'practice or mock exam and they will appear here.');
                  }
                  final bySubject = <String, List<Question>>{};
                  for (final q in list) {
                    (bySubject[q.subject] ??= []).add(q);
                  }
                  return Column(children: [
                    for (final e in bySubject.entries)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Panel(
                          name: subjectLabel(e.key),
                          onTap: () => _practise(e.key, e.value),
                          child: Row(children: [
                            Expanded(
                              child: Text(subjectLabel(e.key),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold)),
                            ),
                            Text(
                                '${e.value.length} '
                                '${e.value.length == 1 ? 'question' : 'questions'}',
                                style: TextStyle(color: p.mute)),
                            Icon(Icons.chevron_right, color: p.accent),
                          ]),
                        ),
                      ),
                  ]);
                },
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
