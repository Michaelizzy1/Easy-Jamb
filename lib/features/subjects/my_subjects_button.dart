import 'package:flutter/material.dart';

import '../../core/theme/theme.dart';
import 'subject_selection_screen.dart';
import 'subject_store.dart';

/// The "My subjects" line on the home screen's red card.
class MySubjectsButton extends StatefulWidget {
  const MySubjectsButton({super.key});

  @override
  State<MySubjectsButton> createState() => _MySubjectsButtonState();
}

class _MySubjectsButtonState extends State<MySubjectsButton> {
  List<String> _subjects = [];

  @override
  void initState() {
    super.initState();
    SubjectStore.changes.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    SubjectStore.changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final saved = await SubjectStore.load();
    if (mounted) setState(() => _subjects = saved);
  }

  Future<void> _change() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SubjectSelectionScreen()),
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final names = ['English', for (final s in _subjects) subjectNames[s] ?? s];
    // A bordered box with a solid button, so it is clearly tappable.
    return Material(
      color: Colors.white12,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Colors.white54),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _change,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('My subjects',
                        style: TextStyle(color: Colors.white70, fontSize: 12)),
                    const SizedBox(height: 2),
                    Text(names.join(', '),
                        style: const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.w700)),
                  ]),
            ),
            const SizedBox(width: 12),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                  color: milk, borderRadius: BorderRadius.circular(20)),
              child: const Row(children: [
                Icon(Icons.edit, size: 16, color: black),
                SizedBox(width: 6),
                Text('Change',
                    style:
                        TextStyle(color: black, fontWeight: FontWeight.w700)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
