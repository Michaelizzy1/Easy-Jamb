import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/theme.dart';
import '../../data/providers.dart';
import '../../data/repositories/attempt_repository.dart';
import '../history/history_screen.dart';
import 'home_screen.dart';

/// The newest finished attempt. Updates by itself after an exam.
class LastResultPanel extends ConsumerStatefulWidget {
  const LastResultPanel({super.key});

  @override
  ConsumerState<LastResultPanel> createState() => _LastResultPanelState();
}

class _LastResultPanelState extends ConsumerState<LastResultPanel> {
  late final Stream<List<AttemptSummary>> _latest;

  @override
  void initState() {
    super.initState();
    final db = ref.read(dbProvider);
    _latest = db
        .select(db.attempts)
        .watch()
        .asyncMap((_) => AttemptRepository(db).history(limit: 1));
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: _latest,
        builder: (context, snapshot) {
          final list = snapshot.data ?? const <AttemptSummary>[];
          final last = list.isEmpty ? null : list.first;
          final mock = last == null || last.attempt.mode == 'mock';
          final date = last?.attempt.finishedAt;

          return Panel(
            name: 'Results',
            onTap: () => openHistory(context),
            color: const Color(0xFF1B1415),
            border: const Color(0xFF3A2A2C),
            child: Row(children: [
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(mock ? 'Mock exam' : 'Practice',
                          style: const TextStyle(
                              color: milk, fontWeight: FontWeight.bold)),
                      Text(
                          date == null
                              ? 'No result yet'
                              : '${date.day}/${date.month}/${date.year}',
                          style: const TextStyle(
                              color: Color(0xFFC3B8B0), fontSize: 13)),
                    ]),
              ),
              if (last != null)
                Text(mock ? '${last.mockScore}/400' : '${last.percent}%',
                    style: serif(20, milk)),
            ]),
          );
        },
      );
}
