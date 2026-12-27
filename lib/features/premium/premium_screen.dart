import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config/remote_config.dart';
import '../../core/theme/theme.dart';
import '../../data/providers.dart';
import '../../data/sync/sync_service.dart';
import 'activation_code.dart';

Future<void> openPremium(BuildContext context) => Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const PremiumScreen()),
    );

/// Use this wherever a feature should be for premium students only.
Future<bool> isPremium() async {
  final prefs = SharedPreferencesAsync();
  final revoked = await prefs.getBool('premium_revoked') ?? false;
  final id = await prefs.getString('device_id');
  final code = await prefs.getString('activation_code');
  final active = !revoked && id != null && code == activationCode(id);
  premiumNow.value = active; // updates the Home badge
  return active;
}

/// The result of the latest premium check.
final premiumNow = ValueNotifier(false);

class PremiumScreen extends StatefulWidget {
  const PremiumScreen({super.key});

  @override
  State<PremiumScreen> createState() => _PremiumState();
}

class _PremiumState extends State<PremiumScreen> {
  final _prefs = SharedPreferencesAsync();
  final _code = TextEditingController();
  String? _id;
  bool _active = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    var id = await _prefs.getString('device_id');
    if (id == null) {
      // No 0/O or 1/I, so it is easy to read out.
      const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
      final random = Random.secure();
      id = List.generate(8, (_) => chars[random.nextInt(chars.length)]).join();
      await _prefs.setString('device_id', id);
    }
    final active = await isPremium();
    if (mounted) {
      setState(() {
        _id = id;
        _active = active;
      });
    }
    // Fetch the latest price and bank details, then redraw.
    await syncConfig();
    await syncActivation();
    final latest = await isPremium();
    if (mounted) setState(() => _active = latest);
  }

  void _say(String text) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(text)));

  Future<void> _copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) _say('Copied');
  }

  Future<void> _sendReceipt() async {
    final text = 'I have paid for Easy Jamb premium. My phone ID is $_id. '
        'I will attach my receipt.';
    var opened = false;
    try {
      opened = await launchUrl(
          Uri.parse('https://wa.me/$whatsapp?text='
              '${Uri.encodeComponent(text)}'),
          mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!opened && mounted) _say('Could not open WhatsApp');
  }

  Future<void> _activate() async {
    final code = _code.text.replaceAll(RegExp(r'[\s-]'), '').toUpperCase();
    if (code != activationCode(_id!)) {
      _say('That code is not correct for this phone');
      return;
    }
    await _prefs.setString('activation_code', code);
    await syncActivation();
    final active = await isPremium();
    if (!mounted) return;
    // Download the premium years straight away.
    if (active) {
      syncQuestions(ProviderScope.containerOf(context).read(dbProvider));
    }
    setState(() => _active = active);
    if (!active) _say('Premium has been turned off for this phone');
  }

  Widget _copyRow(String label, String value) => ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(label, style: const TextStyle(fontSize: 13)),
        subtitle: Text(value,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        trailing: const Icon(Icons.copy),
        onTap: () => _copy(value),
      );

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final style = FilledButton.styleFrom(
        backgroundColor: red,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.all(16));

    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(backgroundColor: p.bg),
      body: _id == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(20), children: [
              Text('Activate premium', style: serif(28, p.ink)),
              if (_active)
                const Padding(
                  padding: EdgeInsets.only(top: 16),
                  child: Text('Premium is active on this phone.'),
                )
              else ...[
                const SizedBox(height: 16),
                Text('How to activate', style: serif(18, p.ink)),
                const SizedBox(height: 8),
                Text('1. Pay $price into the account below.\n'
                    '2. Tap "Send receipt on WhatsApp" and attach your receipt.\n'
                    '3. Wait for your activation code.\n'
                    '4. Enter the code here and tap Activate.'),
                const SizedBox(height: 16),
                _copyRow('Bank', bankName),
                _copyRow('Account name', accountName),
                _copyRow('Account number', accountNumber),
                _copyRow('Your phone ID', _id!),
                const SizedBox(height: 8),
                FilledButton(
                    style: style,
                    onPressed: _sendReceipt,
                    child: const Text('Send receipt on WhatsApp')),
                const SizedBox(height: 24),
                TextField(
                  controller: _code,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                      labelText: 'Activation code',
                      border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                FilledButton(
                    style: style,
                    onPressed: _activate,
                    child: const Text('Activate')),
              ],
            ]),
    );
  }
}
