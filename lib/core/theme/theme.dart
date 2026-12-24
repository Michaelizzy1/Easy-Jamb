import 'package:flutter/material.dart';

const red = Color(0xFFB5121B);
const milk = Color(0xFFF7F1E4);
const black = Color(0xFF141010);

class Palette {
  const Palette(this.bg, this.card, this.ink, this.mute, this.line, this.tint, this.accent);
  final Color bg, card, ink, mute, line, tint, accent;

  static Palette of(BuildContext c) => Theme.of(c).brightness == Brightness.dark
      ? const Palette(Color(0xFF0D0B0B), Color(0xFF1A1616), milk, Color(0xFFABA29B),
          Color(0xFF312A29), Color(0xFF361C1D), Color(0xFFFF7A7F))
      : const Palette(milk, Colors.white, black, Color(0xFF6E6661),
          Color(0xFFE8DFCC), Color(0xFFF8E4E1), Color(0xFFA3151F));
}

TextStyle serif(double size, [Color? color]) =>
    TextStyle(
    fontFamily: 'Fraunces', fontSize: size, fontWeight: FontWeight.w600, color: color);

void soon(BuildContext context, String name) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text('$name: screen coming next')));
}

