import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

/// A question's picture, stored as a data URI. Tap it to zoom.
class QuestionImage extends StatefulWidget {
  const QuestionImage(this.data, {super.key});
  final String data;

  @override
  State<QuestionImage> createState() => _QuestionImageState();
}

class _QuestionImageState extends State<QuestionImage> {
  Uint8List? _bytes;

  // Decoded once, not on every tick of the exam timer.
  void _decode() {
    try {
      _bytes = base64Decode(
          widget.data.substring(widget.data.indexOf(',') + 1));
    } on FormatException {
      _bytes = null;
    }
  }

  @override
  void initState() {
    super.initState();
    _decode();
  }

  @override
  void didUpdateWidget(QuestionImage old) {
    super.didUpdateWidget(old);
    if (old.data != widget.data) _decode();
  }

  void _zoom() {
    showDialog<void>(
      context: context,
      builder: (c) => Dialog(
        backgroundColor: Colors.white,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Flexible(
              child: InteractiveViewer(
                  maxScale: 5, child: Image.memory(_bytes!))),
          TextButton(
              onPressed: () => Navigator.pop(c), child: const Text('Close')),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bytes = _bytes;
    if (bytes == null) return const Text('Image could not be shown.');
    return GestureDetector(
      onTap: _zoom,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        color: Colors.white, // diagrams stay readable in dark mode
        constraints: const BoxConstraints(maxHeight: 240),
        child: Image.memory(bytes,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) =>
                const Text('Image could not be shown.')),
      ),
    );
  }
}
