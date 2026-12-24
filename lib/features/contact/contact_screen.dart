import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config/remote_config.dart';
import '../../core/theme/theme.dart';

void openContact(BuildContext context) => Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const ContactScreen()),
    );

class ContactScreen extends StatefulWidget {
  const ContactScreen({super.key});

  @override
  State<ContactScreen> createState() => _ContactState();
}

class _ContactState extends State<ContactScreen> {
  static const _topics = [
    'Wrong question or answer',
    'Premium activation',
    'App problem',
    'Suggestion',
    'Something else',
  ];

  final _message = TextEditingController();
  String _topic = _topics.first;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  void _say(String text) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(text)));

  Future<void> _open(String link) async {
    var opened = false;
    try {
      opened = await launchUrl(Uri.parse(link),
          mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!opened && mounted) _say('No app on this phone can open that');
  }

  void _send() {
    final message = _message.text.trim();
    if (message.isEmpty) {
      _say('Write your message first');
      return;
    }
    _open('https://wa.me/$whatsapp?text='
        '${Uri.encodeComponent('$_topic: $message')}');
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(backgroundColor: p.bg),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Text('Contact developer', style: serif(28, p.ink)),
        Text('Report a wrong answer, ask about premium or suggest a feature.',
            style: TextStyle(color: p.mute)),
        const SizedBox(height: 20),
        DropdownButtonFormField<String>(
          decoration: const InputDecoration(labelText: 'What is it about?'),
          isExpanded: true,
          items: [
            for (final t in _topics)
              DropdownMenuItem(value: t, child: Text(t)),
          ],
          onChanged: (v) => _topic = v!,
          hint: Text(_topics.first),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _message,
          minLines: 4,
          maxLines: 8,
          decoration: const InputDecoration(
            labelText: 'Your message',
            hintText: 'Include the subject and question if reporting one',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 16),
        FilledButton(
          style: FilledButton.styleFrom(
              backgroundColor: red,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.all(16)),
          onPressed: _send,
          child: const Text('Send on WhatsApp'),
        ),
        const SizedBox(height: 24),
        ListTile(
          leading: Icon(Icons.mail_outline, color: p.accent),
          title: const Text('Email'),
          subtitle: Text(supportEmail),
          onTap: () => _open('mailto:$supportEmail?subject='
              '${Uri.encodeComponent('Easy Jamb: $_topic')}&body='
              '${Uri.encodeComponent(_message.text.trim())}'),
        ),
        ListTile(
          leading: Icon(Icons.call_outlined, color: p.accent),
          title: const Text('Phone call'),
          subtitle: Text(supportPhone),
          onTap: () => _open('tel:$supportPhone'),
        ),
      ]),
    );
  }
}
