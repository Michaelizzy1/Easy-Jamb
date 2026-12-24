import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/access/access_service.dart';
import '../../core/theme/theme.dart';
import '../../data/providers.dart';
import '../../data/repositories/question_repository.dart';
import '../mock_exam/exam_screen.dart';
import '../premium/premium_screen.dart';
import '../subjects/subject_store.dart';

String subjectLabel(String subject) => subjectNames[subject] ?? 'English';

/// Lets the student choose any subject, then opens its setup screen.
Future<void> pickSubject(BuildContext context) async {
  final subject = await showModalBottomSheet<String>(
    context: context,
    builder: (c) => SafeArea(
      child: ListView(shrinkWrap: true, children: [
        for (final s in ['english', ...subjectNames.keys])
          ListTile(
              title: Text(subjectLabel(s)), onTap: () => Navigator.pop(c, s)),
      ]),
    ),
  );
  if (subject != null && context.mounted) openPractice(context, subject);
}

void openPractice(BuildContext context, String subject) => Navigator.push(
      context,
      MaterialPageRoute<void>(
          builder: (_) => PracticeSetupScreen(subject: subject)),
    );

class PracticeSetupScreen extends ConsumerStatefulWidget {
  const PracticeSetupScreen({super.key, required this.subject});

  final String subject;

  @override
  ConsumerState<PracticeSetupScreen> createState() => _SetupState();
}

class _SetupState extends ConsumerState<PracticeSetupScreen> {
  List<String>? _topics;
  List<int> _years = [];
  String? _topic;
  int? _year;
  int _count = 20;
  bool _timed = false;
  bool _premium = false;
  int _yearReset = 0; // Redraws the Year box after a locked pick

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = QuestionRepository(ref.read(dbProvider));
    final topics = await repo.topics(widget.subject);
    final years = await repo.years(widget.subject);
    final prefs = SharedPreferencesAsync();
    final count = await prefs.getInt('practice_count');
    final timed = await prefs.getBool('practice_timer');
    final premium = await isPremium();
    if (mounted) {
      setState(() {
        _topics = topics;
        _years = years;
        _premium = premium;
        _count = count ?? 20;
        if (!premium && _count > freePracticeLimit) _count = freePracticeLimit;
        _timed = timed ?? false;
      });
    }
  }

  bool _locked(int? year) =>
      !_premium && year != null && !freeYears.contains(year);

  Future<void> _upgrade() async {
    await openPremium(context);
    final premium = await isPremium();
    if (mounted) setState(() => _premium = premium);
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final topics = _topics;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(backgroundColor: p.bg),
      body: topics == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(20), children: [
              Text(subjectLabel(widget.subject), style: serif(28, p.ink)),
              if (topics.isEmpty)
                const Text('No questions for this subject yet.')
              else ...[
                Text('Answers show as you go.',
                    style: TextStyle(color: p.mute)),
                const SizedBox(height: 20),
                DropdownButtonFormField<String?>(
                  decoration: const InputDecoration(labelText: 'Topic'),
                  isExpanded: true,
                  items: [
                    const DropdownMenuItem(
                        value: null, child: Text('All topics')),
                    for (final t in topics)
                      DropdownMenuItem(value: t, child: Text(t)),
                  ],
                  onChanged: (v) => _topic = v,
                ),
                DropdownButtonFormField<int?>(
                  key: ValueKey(_yearReset),
                  decoration: InputDecoration(
                    labelText: 'Year',
                    helperText:
                        _years.isEmpty ? 'No years added yet' : null,
                  ),
                  isExpanded: true,
                  disabledHint: const Text('All years'),
                  items: [
                    DropdownMenuItem(
                        value: null,
                        child: Text(
                            _premium ? 'All years' : 'All free years')),
                    for (final y in _years)
                      DropdownMenuItem(
                        value: y,
                        child: Text(_locked(y) ? '$y 🔒 Premium' : '$y'),
                      ),
                  ],
                  onChanged: _years.isEmpty
                      ? null
                      : (v) {
                          if (_locked(v)) {
                            _year = null;
                            setState(() => _yearReset++);
                            _upgrade();
                          } else {
                            _year = v;
                          }
                        },
                ),
                const SizedBox(height: 16),
                Wrap(spacing: 8, children: [
                  for (final n in [10, 20, 40])
                    ChoiceChip(
                      label: Text(!_premium && n > freePracticeLimit
                          ? '$n questions 🔒'
                          : '$n questions'),
                      selected: _count == n,
                      onSelected: (_) {
                        if (!_premium && n > freePracticeLimit) {
                          _upgrade();
                        } else {
                          setState(() => _count = n);
                        }
                      },
                    ),
                ]),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Use a timer'),
                  subtitle: const Text('1 minute per question'),
                  value: _timed,
                  onChanged: (v) => setState(() => _timed = v),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  style: FilledButton.styleFrom(
                      backgroundColor: red,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.all(16)),
                  onPressed: () => Navigator.pushReplacement(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => ExamScreen(
                        practice: (
                          subject: widget.subject,
                          topic: _topic,
                          year: _year,
                          count: _count,
                          timed: _timed,
                        ),
                      ),
                    ),
                  ),
                  child: const Text('Start practice'),
                ),
              ],
            ]),
    );
  }
}
