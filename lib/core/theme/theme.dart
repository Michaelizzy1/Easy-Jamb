import 'package:flutter/material.dart';

// The names are kept so other files need no change: red is now the brand
// green. milk is the original cream.
const red = Color(0xFF006633);
const milk = Color(0xFFF7F1E4);
const black = Color(0xFF101411);

/// Widest a page grows: fills phones and upright tablets.
const pageWidth = 900.0;

class Palette {
  const Palette(this.bg, this.card, this.ink, this.mute, this.line, this.tint, this.accent);
  final Color bg, card, ink, mute, line, tint, accent;

  static Palette of(BuildContext c) => Theme.of(c).brightness == Brightness.dark
      ? const Palette(Color(0xFF0B0D0C), Color(0xFF161A17), milk, Color(0xFF9BABA1),
          Color(0xFF29312C), Color(0xFF1C3625), Color(0xFF6FD99A))
      : const Palette(milk, Colors.white, black, Color(0xFF616E66),
          Color(0xFFE8DFCC), Color(0xFFE1F3E8), Color(0xFF006633));
}

TextStyle serif(double size, [Color? color]) =>
    TextStyle(
    fontFamily: 'Fraunces', fontSize: size, fontWeight: FontWeight.w600, color: color);

void soon(BuildContext context, String name) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text('$name: screen coming next')));
}

