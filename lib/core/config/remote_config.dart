import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../access/access_service.dart';

/// Payment and contact details from Django admin, kept for offline use.
Map<String, dynamic> _config = {};

String _text(String key, String fallback) {
  final value = _config[key];
  return value is String && value.isNotEmpty ? value : fallback;
}

String get price => _config['price'] is int ? '₦${_config['price']}' : '₦0,000';
String get bankName => _text('bankName', 'Your bank');
String get accountName => _text('accountName', 'Israel Eneche Michael');
String get accountNumber => _text('accountNumber', '8080858399');
String get whatsapp => _text('whatsapp', '2348080858399');
String get supportPhone => _text('phone', '+2348080858399');
String get supportEmail => _text('email', 'michaelizzy2@gmail.com');

void applyConfig(Map<String, dynamic> config) {
  _config = config;
  final years = (config['freeYears'] as List?)?.cast<int>();
  if (years != null) freeYears = years;
}

/// Call before the app starts.
Future<void> loadSaved() async {
  final prefs = SharedPreferencesAsync();
  final raw = await prefs.getString('remote_config');
  if (raw != null) applyConfig(jsonDecode(raw) as Map<String, dynamic>);
  removedIds = {...?await prefs.getStringList('removed_ids')};
}
