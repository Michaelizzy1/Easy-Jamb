import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/config/env.dart';
import '../../core/theme/theme.dart';
import '../../data/database/app_database.dart';
import '../mock_exam/exam_screen.dart';

typedef Json = Map<String, dynamic>;

final _prefs = SharedPreferencesAsync();

/// Sends every unsent result. Failures are retried next time.
Future<void> sendResults() async {
  for (final key in await _prefs.getKeys()) {
    if (!key.startsWith('test_result_')) continue;
    final result = await _get(key);
    if (result == null || result['sent'] == true) continue;
    try {
      final response = await http
          .post(apiUri('results/'),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode(result))
          .timeout(const Duration(seconds: 15));
      if (response.statusCode == 200 || response.statusCode == 201) {
        await _prefs.setString(key, jsonEncode({...result, 'sent': true}));
      }
    } catch (_) {
      // No network. Keep the result for later.
    }
  }
}

/// Tests from the server. The last download is used when offline.
Future<List<Json>> loadTests() async {
  try {
    final response = await http
        .get(apiUri('tests/'))
        .timeout(const Duration(seconds: 15));
    if (response.statusCode == 200) {
      final raw = utf8.decode(response.bodyBytes);
      final tests = (jsonDecode(raw) as List).cast<Json>();
      await _prefs.setString('tests_cache', raw);
      return tests;
    }
  } catch (_) {
    // No network. Use the saved copy.
  }
  final saved = await _prefs.getString('tests_cache');
  return saved == null ? [] : (jsonDecode(saved) as List).cast<Json>();
}

Future<Json?> _get(String key) async {
  final raw = await _prefs.getString(key);
  return raw == null ? null : jsonDecode(raw) as Json;
}

void openTests(BuildContext context) => Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const TestsScreen()),
    );

class TestsScreen extends StatefulWidget {
  const TestsScreen({super.key});

  @override
  State<TestsScreen> createState() => _TestsState();
}

class _TestsState extends State<TestsScreen> {
  List<Json>? _tests;
  final _done = <String>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    unawaited(sendResults());
    final tests = await loadTests();
    _done.clear();
    for (final t in tests) {
      if (await _get('test_result_${t['id']}') != null) {
        _done.add(t['id'] as String);
      }
    }
    if (mounted) setState(() => _tests = tests);
  }

  Future<void> _open(Json test) async {
    // An unfinished test goes straight back to the exam screen.
    var draft = await _get('test_draft_${test['id']}');
    if (!mounted) return;
    draft ??= await Navigator.push<Json>(context,
        MaterialPageRoute<Json>(builder: (_) => TakeTestScreen(test: test)));
    if (draft == null || !mounted) return;
    final saved = draft;
    await Navigator.push(
        context,
        MaterialPageRoute<void>(
            builder: (_) => ExamScreen(test: test, draft: saved)));
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final tests = _tests;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(backgroundColor: p.bg),
      body: tests == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(20), children: [
              Text('Available tests', style: serif(28, p.ink)),
              const SizedBox(height: 16),
              if (tests.isEmpty)
                const Text('No tests yet. Connect to the internet and '
                    'open this page again.'),
              for (final t in tests)
                Card(
                  color: p.card,
                  child: ListTile(
                    title: Text(t['title'] as String),
                    subtitle: Text(_done.contains(t['id'])
                        ? 'Completed'
                        : '${(t['questions'] as List).length} questions, '
                            '${t['minutes']} minutes'),
                    trailing: Icon(_done.contains(t['id'])
                        ? Icons.check
                        : Icons.chevron_right),
                    onTap:
                        _done.contains(t['id']) ? null : () => _open(t),
                  ),
                ),
            ]),
    );
  }
}

/// The questions in the shape the mock exam screen uses.
List<Question> testQuestions(Json test) => [
      for (final q in (test['questions'] as List).cast<Json>())
        Question(
          id: q['id'] as String,
          subject: '',
          topic: '',
          prompt: q['question'] as String,
          options: (q['options'] as List)
              .whereType<String>()
              .where((o) => o.trim().isNotEmpty)
              .toList(),
          answerIndex: -1, // only the server knows the answer
          explanation: '',
        ),
    ];

/// Saved after every answer, so closing the app does not restart the clock.
Future<void> saveDraft(Json draft) => _prefs.setString(
    'test_draft_${draft['testId']}', jsonEncode(draft));

/// Queues the answers for sending. The server marks them.
Future<void> submitTest(Json test, Json draft) async {
  final result = {...draft}
    ..remove('endsAt')
    ..remove('index');
  await _prefs.setString(
      'test_result_${test['id']}',
      jsonEncode({
        ...result,
        'submittedAt': DateTime.now().toUtc().toIso8601String(),
        'sent': false,
      }));
  await _prefs.remove('test_draft_${test['id']}');
  unawaited(sendResults());
}

/// Collects the student's details before the test starts.
class TakeTestScreen extends StatefulWidget {
  const TakeTestScreen({super.key, required this.test});

  final Json test;

  @override
  State<TakeTestScreen> createState() => _TakeState();
}

class _TakeState extends State<TakeTestScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _school = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _school.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (!_form.currentState!.validate()) return;
    final minutes = widget.test['minutes'] as int;
    final draft = <String, dynamic>{
      'testId': widget.test['id'],
      'name': _name.text.trim(),
      'phone': _phone.text.trim(),
      'school': _school.text.trim(),
      'endsAt':
          DateTime.now().add(Duration(minutes: minutes)).toIso8601String(),
      'answers': <String, dynamic>{},
    };
    await saveDraft(draft);
    if (mounted) Navigator.pop(context, draft);
  }

  Widget _field(TextEditingController c, String label,
          [TextInputType? type]) =>
      TextFormField(
        controller: c,
        keyboardType: type,
        decoration: InputDecoration(labelText: label),
        validator: (v) =>
            (v ?? '').trim().isEmpty ? 'Enter your ${label.toLowerCase()}' : null,
      );

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(backgroundColor: p.bg),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Text(widget.test['title'] as String, style: serif(24, p.ink)),
        const SizedBox(height: 12),
        const Text('Your details will be submitted with your answers. '
            'The timer starts when you tap Start test.'),
        Form(
          key: _form,
          child: Column(children: [
            _field(_name, 'Full name'),
            _field(_phone, 'Phone number', TextInputType.phone),
            _field(_school, 'School'),
          ]),
        ),
        const SizedBox(height: 16),
        FilledButton(onPressed: _start, child: const Text('Start test')),
      ]),
    );
  }
}
