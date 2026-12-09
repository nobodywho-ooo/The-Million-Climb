import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';

const letters = ['A', 'B', 'C', 'D'];

class Question {
  const Question({
    required this.text,
    required this.answers,
    required this.correctIndex,
    required this.difficulty,
  });

  final String text;
  final List<String> answers;
  final int correctIndex;

  /// 1 = easy (levels 1-5), 2 = medium (6-10), 3 = hard (11-15).
  final int difficulty;

  factory Question.fromJson(Map<String, dynamic> json) => Question(
    text: json['q'] as String,
    answers: (json['a'] as List).cast<String>(),
    correctIndex: json['c'] as int,
    difficulty: json['d'] as int,
  );

  /// Returns a copy with the answers shuffled, so repeated plays differ.
  Question shuffled(Random rng) {
    final order = [0, 1, 2, 3]..shuffle(rng);
    return Question(
      text: text,
      answers: [for (final i in order) answers[i]],
      correctIndex: order.indexOf(correctIndex),
      difficulty: difficulty,
    );
  }
}

class QuestionBank {
  QuestionBank(this._all);

  final List<Question> _all;

  static Future<QuestionBank> load() async {
    final raw = await rootBundle.loadString('assets/questions.json');
    final list = (jsonDecode(raw) as List)
        .map((e) => Question.fromJson(e as Map<String, dynamic>))
        .toList();
    return QuestionBank(list);
  }

  /// Picks 15 distinct questions: 5 easy, 5 medium, 5 hard.
  List<Question> drawGame(Random rng) {
    final game = <Question>[];
    for (final d in [1, 2, 3]) {
      final pool = _all.where((q) => q.difficulty == d).toList()..shuffle(rng);
      game.addAll(pool.take(5).map((q) => q.shuffled(rng)));
    }
    return game;
  }
}
