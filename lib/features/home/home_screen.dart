import 'package:drift/drift.dart' show OrderingTerm;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/access/access_service.dart';
import '../../core/theme/theme.dart';
import '../../data/database/app_database.dart';
import '../../data/providers.dart';
import '../about/about_screen.dart';
import '../contact/contact_screen.dart';
import '../settings/settings_screen.dart';
import '../history/history_screen.dart';
import '../mock_exam/exam_screen.dart';
import '../premium/premium_screen.dart';
import '../practice/practice_setup_screen.dart';
import '../subjects/my_subjects_button.dart';
import '../tests/tests_screen.dart';
import 'app_tabs.dart';
import 'last_result_panel.dart';

class Panel extends StatelessWidget {
  const Panel({super.key, required this.name, required this.child, this.color, this.border, this.onTap});
  final VoidCallback? onTap;
  final String name;
  final Widget child;
  final Color? color, border;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Material(
      color: color ?? p.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: border ?? p.line),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap ?? () => soon(context, name),
        child: Padding(padding: const EdgeInsets.all(16), child: child),
      ),
    );
  }
}

/// Shown only while the newest attempt is unfinished.
class ContinuePanel extends ConsumerStatefulWidget {
  const ContinuePanel({super.key});

  @override
  ConsumerState<ContinuePanel> createState() => _ContinuePanelState();
}

class _ContinuePanelState extends ConsumerState<ContinuePanel> {
  late final Stream<Attempt?> _newest;

  @override
  void initState() {
    super.initState();
    final db = ref.read(dbProvider);
    _newest = (db.select(db.attempts)
          ..orderBy([(a) => OrderingTerm.desc(a.id)])
          ..limit(1))
        .watchSingleOrNull();
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: _newest,
        builder: (context, snapshot) {
          final a = snapshot.data;
          if (a == null || a.finishedAt != null) return const SizedBox.shrink();
          final over = a.endsAt?.isBefore(DateTime.now()) ?? false;
          return Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: Panel(
              name: 'Continue',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => ExamScreen(attemptId: a.id)),
              ),
              child: Row(children: [
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Continue where you stopped',
                            style: TextStyle(fontWeight: FontWeight.bold)),
                        Text(
                            over
                                ? 'Time is up. Tap to see your score'
                                : '${a.mode == 'mock' ? 'Mock exam' : 'Practice'}, '
                                    'question ${a.currentIndex + 1}',
                            style: TextStyle(
                                color: Palette.of(context).mute, fontSize: 13)),
                      ]),
                ),
                const Icon(Icons.chevron_right),
              ]),
            ),
          );
        },
      );
}

/// Tells free students about the year limit before a mock exam starts.
Future<void> startMock(BuildContext context) async {
  var choice = 'start';
  if (!await isPremium()) {
    if (!context.mounted) return;
    choice = await showDialog<String>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('Limited years'),
            content: Text('Free mock exams use questions from '
                '${freeYears.join(' and ')} only. '
                'Activate premium to practise all years.'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(c, 'premium'),
                  child: const Text('Activate premium')),
              FilledButton(
                  onPressed: () => Navigator.pop(c, 'start'),
                  child: const Text('Start mock')),
            ],
          ),
        ) ??
        'cancel';
  }
  if (!context.mounted) return;
  if (choice == 'premium') {
    await openPremium(context);
  } else if (choice == 'start') {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const ExamScreen()),
    );
  }
}

/// Gold label shown only to activated students.
class PremiumBadge extends StatefulWidget {
  const PremiumBadge({super.key});

  @override
  State<PremiumBadge> createState() => _PremiumBadgeState();
}

class _PremiumBadgeState extends State<PremiumBadge> {
  @override
  void initState() {
    super.initState();
    isPremium();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: premiumNow,
        builder: (context, premium, _) {
          if (!premium) return const SizedBox.shrink();
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xFFF2C14E),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.workspace_premium, size: 16, color: Color(0xFF3D2B00)),
              SizedBox(width: 4),
              Text('Premium',
                  style: TextStyle(
                      color: Color(0xFF3D2B00),
                      fontSize: 12,
                      fontWeight: FontWeight.bold)),
            ]),
          );
        },
      );
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  Widget heading(String text) => Padding(
        padding: const EdgeInsets.only(top: 28, bottom: 12),
        child: Text(text, style: serif(18)),
      );

  Widget stat(String value, String label) => Padding(
        padding: const EdgeInsets.only(right: 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value,
              style: const TextStyle(color: milk, fontSize: 20, fontWeight: FontWeight.bold)),
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
        ]),
      );

  Widget tile(BuildContext context, String name, String note, IconData icon) {
    final p = Palette.of(context);
    return Expanded(
      child: Panel(
        name: name,
        onTap: () => openPractice(context, name.toLowerCase()),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(color: p.tint, borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: p.accent),
          ),
          const SizedBox(height: 12),
          FittedBox(child: Text(name, style: const TextStyle(fontWeight: FontWeight.bold))),
          Text(note, style: TextStyle(color: p.mute, fontSize: 13)),
        ]),
      ),
    );
  }

  Widget menu(BuildContext context) {
    final p = Palette.of(context);
    return Drawer(
      width: 260,
      backgroundColor: p.card,
      child: SafeArea(
        child: ListView(padding: const EdgeInsets.all(20), children: [
          Text('Easy Jamb', style: serif(22, p.accent)),
          const SizedBox(height: 16),
          for (final item in [
            'Home',
            'Available tests',
            'Past results',
            'Activate premium',
            'Settings',
            'Contact developer',
            'About'
          ])
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(item),
              shape: Border(bottom: BorderSide(color: p.line)),
              onTap: () {
                Navigator.pop(context);
                if (item == 'Available tests') {
                  openTests(context);
                } else if (item == 'Past results') {
                  openHistory(context);
                } else if (item == 'Settings') {
                  openSettings(context);
                } else if (item == 'Contact developer') {
                  openContact(context);
                } else if (item == 'Activate premium') {
                  openPremium(context);
                } else if (item == 'About') {
                  openAbout(context);
                } else if (item != 'Home') {
                  soon(context, item);
                }
              },
            ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Scaffold(
      backgroundColor: p.bg,
      drawer: Builder(builder: menu),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: pageWidth),
            child: ListView(padding: const EdgeInsets.all(20), children: [
              Row(children: [
                Builder(
                  builder: (c) => IconButton(
                    tooltip: 'Open menu',
                    icon: const Icon(Icons.menu),
                    onPressed: () => Scaffold.of(c).openDrawer(),
                  ),
                ),
                Expanded(
                  child: Text('Easy Jamb · Works offline',
                      style: TextStyle(color: p.mute, fontSize: 13)),
                ),
                const PremiumBadge(),
              ]),
              const SizedBox(height: 12),
              Text('Ready to practise?', style: serif(28, p.ink)),
              const SizedBox(height: 20),
              const ContinuePanel(),
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(color: red, borderRadius: BorderRadius.circular(24)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Full mock exam', style: serif(24, Colors.white)),
                  const Text('Timed, just like UTME day',
                      style: TextStyle(color: Colors.white70)),
                  const Divider(color: Colors.white24, height: 40),
                  Row(children: [
                    stat('4', 'Subjects'),
                    stat('180', 'Questions'),
                    stat('2 hrs', 'Time'),
                  ]),
                  const SizedBox(height: 12),
                  const MySubjectsButton(),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: milk,
                        foregroundColor: black,
                        padding: const EdgeInsets.all(16),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () => startMock(context),
                      child: const Text('Start mock exam',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                ]),
              ),
              heading('Practise by subject'),
              Row(children: [
                tile(context, 'English', 'Compulsory', Icons.menu_book_outlined),
                const SizedBox(width: 12),
                tile(context, 'Mathematics', 'Topic or year', Icons.calculate_outlined),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                tile(context, 'Physics', 'Topic or year', Icons.bolt_outlined),
                const SizedBox(width: 12),
                tile(context, 'Chemistry', 'Topic or year', Icons.science_outlined),
              ]),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  style: TextButton.styleFrom(foregroundColor: p.accent),
                  onPressed: () => goToTab(context, 1),
                  child: const Text('See all subjects'),
                ),
              ),
              heading('Last result'),
              const LastResultPanel(),
            ]),
          ),
        ),
      ),
      bottomNavigationBar: const AppTabs(0),
    );
  }
}
