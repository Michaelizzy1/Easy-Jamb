import 'package:flutter/material.dart';

import '../../core/theme/theme.dart';
import '../home/app_tabs.dart';
import '../home/home_screen.dart';
import '../subjects/subject_store.dart';
import 'practice_setup_screen.dart';

/// The Practice tab.
class PracticeScreen extends StatelessWidget {
  const PracticeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Scaffold(
      backgroundColor: p.bg,
      bottomNavigationBar: const AppTabs(1),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: ListView(padding: const EdgeInsets.all(20), children: [
              Text('Practice', style: serif(28, p.ink)),
              Text('Choose a subject', style: TextStyle(color: p.mute)),
              const SizedBox(height: 16),
              const ContinuePanel(),
              ValueListenableBuilder(
                valueListenable: SubjectStore.changes,
                builder: (context, _, _) => FutureBuilder(
                  future: SubjectStore.load(),
                  builder: (context, snapshot) => Column(children: [
                    for (final s in ['english', ...?snapshot.data])
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Panel(
                          name: subjectLabel(s),
                          onTap: () => openPractice(context, s),
                          child: Row(children: [
                            Expanded(
                              child: Text(subjectLabel(s),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold)),
                            ),
                            Icon(Icons.chevron_right, color: p.accent),
                          ]),
                        ),
                      ),
                  ]),
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(foregroundColor: p.accent),
                onPressed: () => pickSubject(context),
                child: const Text('See all subjects'),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
