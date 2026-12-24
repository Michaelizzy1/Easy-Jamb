import 'package:flutter/material.dart';

import '../../core/theme/theme.dart';
import 'subject_store.dart';

class SubjectSelectionScreen extends StatefulWidget {
  const SubjectSelectionScreen({super.key});

  @override
  State<SubjectSelectionScreen> createState() => _SubjectSelectionScreenState();
}

class _SubjectSelectionScreenState extends State<SubjectSelectionScreen> {
  Set<String>? _chosen;

  @override
  void initState() {
    super.initState();
    SubjectStore.load().then((saved) {
      if (mounted) setState(() => _chosen = saved.toSet());
    });
  }

  Future<void> _save() async {
    await SubjectStore.save(_chosen!.toList());
    if (mounted) Navigator.pop(context);
  }

  Widget _row(Palette p, String name, bool checked, ValueChanged<bool?>? onChanged) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: CheckboxListTile(
          title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
          value: checked,
          onChanged: onChanged,
          activeColor: red,
          tileColor: checked ? p.tint : p.card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: checked ? p.accent : p.line),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final chosen = _chosen;

    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(backgroundColor: p.bg),
      body: chosen == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              children: [
                Text('Choose your subjects', style: serif(28, p.ink)),
                Text('English is compulsory. Pick three more.',
                    style: TextStyle(color: p.mute)),
                const SizedBox(height: 20),
                Text('${chosen.length} of 3 selected', style: serif(18)),
                const SizedBox(height: 12),
                _row(p, 'Use of English', true, null),
                for (final s in subjectNames.entries)
                  _row(
                    p,
                    s.value,
                    chosen.contains(s.key),
                    // Lock unchecked rows once three are picked
                    !chosen.contains(s.key) && chosen.length >= 3
                        ? null
                        : (on) => setState(
                            () => on! ? chosen.add(s.key) : chosen.remove(s.key)),
                  ),
              ],
            ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: red,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.all(16),
            ),
            onPressed: chosen?.length == 3 ? _save : null,
            child: const Text('Save subjects'),
          ),
        ),
      ),
    );
  }
}
