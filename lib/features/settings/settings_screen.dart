import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/theme.dart';
import '../../data/providers.dart';
import '../../data/repositories/attempt_repository.dart';
import '../contact/contact_screen.dart';
import '../subjects/subject_selection_screen.dart';

/// Read by the app, so a change applies at once.
final themeMode = ValueNotifier(ThemeMode.system);

Future<void> loadTheme() async {
  final saved = await SharedPreferencesAsync().getString('theme');
  themeMode.value = ThemeMode.values.asNameMap()[saved] ?? ThemeMode.system;
}

void openSettings(BuildContext context) => Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
    );

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsState();
}

class _SettingsState extends ConsumerState<SettingsScreen> {
  final _prefs = SharedPreferencesAsync();
  int _count = 20;
  bool _timed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final count = await _prefs.getInt('practice_count');
    final timed = await _prefs.getBool('practice_timer');
    if (mounted) {
      setState(() {
        _count = count ?? 20;
        _timed = timed ?? false;
      });
    }
  }

  Future<void> _clear() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Clear all history?'),
        content: const Text(
            'This deletes every result and any unfinished exam or practice.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    await AttemptRepository(ref.read(dbProvider)).clear();
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('History cleared')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    Widget heading(String text) => Padding(
          padding: const EdgeInsets.only(top: 24, bottom: 8),
          child: Text(text, style: serif(18, p.ink)),
        );

    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(backgroundColor: p.bg),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Text('Settings', style: serif(28, p.ink)),
        Text('Changes save automatically.', style: TextStyle(color: p.mute)),
        heading('Appearance'),
        ValueListenableBuilder(
          valueListenable: themeMode,
          builder: (context, mode, _) => Wrap(spacing: 8, children: [
            for (final (value, label) in const [
              (ThemeMode.system, 'Same as phone'),
              (ThemeMode.light, 'Light'),
              (ThemeMode.dark, 'Dark'),
            ])
              ChoiceChip(
                label: Text(label),
                selected: mode == value,
                onSelected: (_) {
                  themeMode.value = value;
                  _prefs.setString('theme', value.name);
                },
              ),
          ]),
        ),
        heading('Practice'),
        const Text('Questions per practice'),
        Wrap(spacing: 8, children: [
          for (final n in [10, 20, 40])
            ChoiceChip(
              label: Text('$n'),
              selected: _count == n,
              onSelected: (_) {
                setState(() => _count = n);
                _prefs.setInt('practice_count', n);
              },
            ),
        ]),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Use a timer'),
          value: _timed,
          onChanged: (v) {
            setState(() => _timed = v);
            _prefs.setBool('practice_timer', v);
          },
        ),
        heading('More'),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('My subjects'),
          subtitle: const Text('Choose your UTME subjects'),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
                builder: (_) => const SubjectSelectionScreen()),
          ),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Contact developer'),
          subtitle: const Text('Report a problem or suggest a feature'),
          onTap: () => openContact(context),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('Clear practice history',
              style: TextStyle(color: p.accent, fontWeight: FontWeight.bold)),
          onTap: _clear,
        ),
      ]),
    );
  }
}
