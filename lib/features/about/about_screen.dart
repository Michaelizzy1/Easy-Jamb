import 'package:flutter/material.dart';

import '../../core/theme/theme.dart';
import '../contact/contact_screen.dart';

void openAbout(BuildContext context) => Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const AboutScreen()),
    );

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  Widget _heading(Palette p, String text) => Padding(
        padding: const EdgeInsets.only(top: 28, bottom: 12),
        child: Text(text, style: serif(18, p.ink)),
      );

  Widget _item(Palette p, String title, String body) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: p.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: p.line),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Text(body),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(backgroundColor: p.bg),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: pageWidth),
          child: ListView(padding: const EdgeInsets.all(20), children: [
            Text('About us', style: serif(28, p.ink)),
            Text('Version 1.0', style: TextStyle(color: p.mute, fontSize: 13)),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                  color: red, borderRadius: BorderRadius.circular(24)),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Practise for UTME, even offline',
                        style: serif(24, Colors.white)),
                    const SizedBox(height: 8),
                    const Text(
                        'Easy Jamb helps you prepare with timed mock exams '
                        'and practice by subject.',
                        style: TextStyle(color: Colors.white)),
                  ]),
            ),
            _heading(p, 'What you can do'),
            _item(p, 'Take a full mock exam',
                '4 subjects, 180 questions, 2 hours.'),
            _item(p, 'Practise one subject',
                'Choose how many questions, and see answers as you go.'),
            _item(p, 'Track your progress', 'Check your past scores in History.'),
            _heading(p, 'Your privacy'),
            _item(p, 'Stored on your phone',
                'Your scores, subjects and settings are saved on this device. '
                    'Messages you send us go through WhatsApp or email.'),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Contact developer'),
              subtitle: const Text('Questions, corrections and suggestions'),
              onTap: () => openContact(context),
            ),
            const SizedBox(height: 10),
            Text(
                'Easy Jamb is an independent study app. It is not affiliated '
                'with or endorsed by JAMB.',
                style: TextStyle(color: p.mute, fontSize: 13)),
          ]),
        ),
      ),
    );
  }
}
