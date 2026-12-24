import 'dart:convert';

import 'package:crypto/crypto.dart';

// Set in config/*.json. Must match ACTIVATION_SECRET in the backend .env.
const _secret = String.fromEnvironment('ACTIVATION_SECRET',
    defaultValue: 'change-me-to-a-long-random-phrase');

/// The code that unlocks one phone.
String activationCode(String deviceId) =>
    Hmac(sha256, utf8.encode(_secret))
        .convert(utf8.encode(deviceId.trim().toUpperCase()))
        .toString()
        .substring(0, 10)
        .toUpperCase();
