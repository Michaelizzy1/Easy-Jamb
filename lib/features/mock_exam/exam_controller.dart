import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/database/app_database.dart';

class ExamController extends ChangeNotifier {
  ExamController({
    required this.questions,
    Duration? duration, // for a new timed session
    DateTime? endsAt, // for resuming a timed session
    this.instantFeedback = false, // true for practice
    Map<int, int> picks = const {},
    int startIndex = 0,
    DateTime Function()? now,
    this.onPick,
    this.onMove,
    this.onFinished,
  })  : assert(questions.isNotEmpty),
        _now = now ?? DateTime.now,
        _picks = Map.of(picks),
        _index = startIndex {
    this.endsAt =
        endsAt ?? (duration == null ? null : _now().add(duration));
  }

  final List<Question> questions;
  final bool instantFeedback;
  late final DateTime? endsAt;

  // Hooks for saving progress.
  final void Function(int position, int option)? onPick;
  final void Function(int position)? onMove;
  final VoidCallback? onFinished;

  final DateTime Function() _now;
  final Map<int, int> _picks;
  int _index;
  bool _finished = false;
  Timer? _timer;

  int get index => _index;
  Question get current => questions[_index];
  bool get isFinished => _finished;
  int? pickedAt(int position) => _picks[position];

  /// Whether to show the correct answer for a question.
  bool isRevealed(int position) =>
      _finished || (instantFeedback && _picks.containsKey(position));

  /// Time left, or null if untimed.
  Duration? get remaining {
    final end = endsAt;
    if (end == null) return null;
    final left = end.difference(_now());
    return left.isNegative ? Duration.zero : left;
  }

  /// Call once when the screen opens.
  void start() {
    if (endsAt == null || _finished) return;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => tick());
    tick();
  }

  void tick() {
    if (_finished) return;
    if (remaining == Duration.zero) {
      finish();
    } else {
      notifyListeners();
    }
  }

  void select(int option) {
    if (_finished) return;
    if (remaining == Duration.zero) {
      finish();
      return;
    }
    if (isRevealed(_index)) return;
    _picks[_index] = option;
    onPick?.call(_index, option);
    notifyListeners();
  }

  void goTo(int position) {
    if (position < 0 || position >= questions.length) return;
    _index = position;
    onMove?.call(position);
    notifyListeners();
  }

  void next() => goTo(_index + 1);
  void previous() => goTo(_index - 1);

  void finish() {
    if (_finished) return;
    _finished = true;
    _timer?.cancel();
    onFinished?.call();
    notifyListeners();
  }

  bool _isCorrect(int i) => _picks[i] == questions[i].answerIndex;

  int get correctCount =>
      List.generate(questions.length, _isCorrect).where((c) => c).length;
  int get skippedCount => questions.length - _picks.length;
  int get wrongCount => questions.length - correctCount - skippedCount;

  /// Each subject scaled to 100.
  Map<String, int> get subjectScores {
    final total = <String, int>{};
    final correct = <String, int>{};
    for (var i = 0; i < questions.length; i++) {
      final s = questions[i].subject;
      total[s] = (total[s] ?? 0) + 1;
      correct[s] = (correct[s] ?? 0) + (_isCorrect(i) ? 1 : 0);
    }
    return {
      for (final s in total.keys) s: (correct[s]! * 100 / total[s]!).round(),
    };
  }

  /// Out of 400 for a four-subject mock.
  int get mockScore => subjectScores.values.fold(0, (a, b) => a + b);

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
