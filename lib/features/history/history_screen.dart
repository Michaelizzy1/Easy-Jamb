import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/theme.dart';
import '../../data/providers.dart';
import '../../data/repositories/attempt_repository.dart';
import '../home/app_tabs.dart';
import '../subjects/subject_store.dart';
import 'progress_panel.dart';

void openHistory(BuildContext context) => goToTab(context, 3);

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryState();
}

class _HistoryState extends ConsumerState<HistoryScreen> {
  late final Future<List<AttemptSummary>> _past =
      AttemptRepository(ref.read(dbProvider)).history(limit: 100);

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(backgroundColor: p.bg, automaticallyImplyLeading: false),
      bottomNavigationBar: const AppTabs(3),
      body: FutureBuilder(
        future: _past,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Could not load your history.'));
          }
          final list = snapshot.data;
          if (list == null) {
            return const Center(child: CircularProgressIndicator());
          }
          return ListView(padding: const EdgeInsets.all(20), children: [
            Text('History', style: serif(28, p.ink)),
            Text(
                list.isEmpty
                    ? 'Your attempts will appear here.'
                    : '${list.length} ${list.length == 1 ? 'attempt' : 'attempts'}'
                        ' · Best ${list.map((a) => a.percent).reduce(max)}%',
                style: TextStyle(color: p.mute)),
            const SizedBox(height: 16),
            if (list.isNotEmpty) ...[
              FilledButton.icon(
                icon: const Icon(Icons.replay),
                label: const Text('Practise your mistakes'),
                onPressed: () => goToTab(context, 2),
              ),
              const SizedBox(height: 16),
            ],
            if (list.isNotEmpty) ProgressPanel(list),
            for (final a in list) _card(p, a),
          ]);
        },
      ),
    );
  }

  Widget _card(Palette p, AttemptSummary a) {
    final mock = a.attempt.mode == 'mock';
    final date = a.attempt.finishedAt!;
    final subject = subjectNames[a.attempt.subject] ?? 'English';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(mock ? 'Mock exam' : '$subject practice',
            style: const TextStyle(fontWeight: FontWeight.bold)),
        Text(
            '${date.day}/${date.month}/${date.year} · '
            '${mock ? '${a.mockScore}/400' : '${a.percent}%'}',
            style: TextStyle(color: p.mute, fontSize: 13)),
        const SizedBox(height: 8),
        LinearProgressIndicator(
            value: a.percent / 100, color: red, backgroundColor: p.tint),
      ]),
    );
  }
}
