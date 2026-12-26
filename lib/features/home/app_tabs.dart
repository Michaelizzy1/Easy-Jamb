import 'package:flutter/material.dart';

import '../../core/theme/theme.dart';
import '../history/history_screen.dart';
import '../practice/mistakes_screen.dart';
import '../practice/practice_screen.dart';

/// Switches tab. Home stays underneath, so Back always returns to it.
void goToTab(BuildContext context, int tab) {
  if (tab == 0) {
    Navigator.popUntil(context, (route) => route.isFirst);
    return;
  }
  Navigator.pushAndRemoveUntil(
    context,
    PageRouteBuilder<void>(
      pageBuilder: (_, _, _) => switch (tab) {
        1 => const PracticeScreen(),
        2 => const MistakesScreen(),
        _ => const HistoryScreen(),
      },
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
    ),
    (route) => route.isFirst,
  );
}

class AppTabs extends StatelessWidget {
  const AppTabs(this.current, {super.key});
  final int current;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    Widget icon(int tab, IconData data) =>
        Icon(data, color: tab == current ? p.accent : null);
    return NavigationBar(
      backgroundColor: p.card,
      indicatorColor: Colors.transparent,
      selectedIndex: current,
      onDestinationSelected: (tab) {
        if (tab != current) goToTab(context, tab);
      },
      destinations: [
        NavigationDestination(
            icon: icon(0, Icons.home_outlined), label: 'Home'),
        NavigationDestination(
            icon: icon(1, Icons.edit_outlined), label: 'Practice'),
        NavigationDestination(
            icon: icon(2, Icons.replay), label: 'Mistakes'),
        NavigationDestination(icon: icon(3, Icons.history), label: 'History'),
      ],
    );
  }
}
