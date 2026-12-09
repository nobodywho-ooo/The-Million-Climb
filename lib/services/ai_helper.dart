import 'package:nobodywho/nobodywho.dart' as nw;

import '../game/question.dart';
import 'model_store.dart';

enum AiPhase { loading, thinking, done, error }

/// Immutable snapshot of what the AI friend is doing / has said.
class AiAdvice {
  const AiAdvice({
    required this.phase,
    required this.model,
    this.text = '',
    this.pick,
    this.error,
  });

  final AiPhase phase;
  final LocalModel model;

  /// What the chat model said (streamed).
  final String text;

  /// Index (0-3) of the answer the AI goes for, if any.
  final int? pick;

  final String? error;

  AiAdvice copyWith({AiPhase? phase, String? text, int? pick, String? error}) =>
      AiAdvice(
        phase: phase ?? this.phase,
        model: model,
        text: text ?? this.text,
        pick: pick ?? this.pick,
        error: error ?? this.error,
      );
}

/// Runs the "AI friend" help using NobodyWho.
///
/// The chat model is constrained to output exactly one letter among the
/// options still on the board, sampled greedily: the pick is the model's
/// most likely letter, so it always commits to an answer.
class AiHelper {
  AiHelper(this.store);

  final ModelStore store;

  String? _chatPath;
  Future<nw.Model>? _chatModel;

  static const _systemPrompt =
      'You are an expert at general-knowledge quiz questions. You are given a '
      'multiple-choice question. Reply with only the letter of the correct '
      'answer, and nothing else.';

  /// Start loading [model] in the background so the help is quick.
  void preload(LocalModel model) {
    try {
      _loadChat(model);
    } catch (_) {
      // Preloading is best effort; ask() reports real errors.
    }
  }

  Future<nw.Model> _loadChat(LocalModel model) {
    final path = store.pathOf(model)!;
    if (_chatPath == path && _chatModel != null) return _chatModel!;
    // Keep a single chat model in memory at a time.
    final previous = _chatModel;
    previous?.then((m) => m.dispose()).ignore();
    _chatPath = path;
    final future = nw.Model.load(modelPath: path);
    _chatModel = future;
    // Forget a failed load so the next turn can retry.
    future.then(
      (_) {},
      onError: (Object _) {
        if (_chatModel == future) {
          _chatModel = null;
          _chatPath = null;
        }
      },
    );
    return future;
  }

  Stream<AiAdvice> ask({
    required Question question,
    required Set<int> available,
    required LocalModel model,
  }) async* {
    var advice = AiAdvice(phase: AiPhase.loading, model: model);
    yield advice;
    try {
      final llm = await _loadChat(model);
      advice = advice.copyWith(phase: AiPhase.thinking);
      yield advice;

      final options = available.toList()..sort();
      final allowed = options.map((i) => letters[i]).join();
      final prompt = _prompt(question, options);
      Stream<String> run(nw.SamplerConfig sampler) => nw.Chat(
        model: llm,
        systemPrompt: _systemPrompt,
        contextSize: 1024,
        allowThinking: false,
        sampler: sampler,
      ).ask(prompt);

      int? pick;
      try {
        // Exactly one allowed letter, most likely one first.
        final oneLetter = nw.SamplerBuilder()
            .constrainWithRegex(pattern: '[$allowed]')
            .greedy();
        final buf = StringBuffer();
        await for (final token in run(oneLetter)) {
          buf.write(token);
        }
        pick = _parseLetter(_clean(buf.toString()), available);
      } catch (_) {
        // Some models/templates reject grammars: fall through.
      }
      if (pick == null) {
        // Some models (e.g. LFM3) sometimes end the constrained turn before
        // emitting the letter. Retry unconstrained and read the letter.
        final buf = StringBuffer();
        await for (final token in run(nw.SamplerPresets.greedy())) {
          buf.write(token);
          if (buf.length > 1500) break;
        }
        pick = _parseLetter(_clean(buf.toString()), available);
      }

      yield advice.copyWith(
        phase: AiPhase.done,
        pick: pick,
        text: pick == null
            ? 'Sorry, I really don\'t know this one.'
            : 'I\'d go for ${letters[pick]}: ${question.answers[pick]}.',
      );
    } catch (e) {
      yield advice.copyWith(phase: AiPhase.error, error: e.toString());
    }
  }

  String _prompt(Question q, List<int> options) {
    final b = StringBuffer()
      ..writeln('Question: ${q.text}')
      ..writeln();
    for (final i in options) {
      b.writeln('${letters[i]}: ${q.answers[i]}');
    }
    b
      ..writeln()
      ..write(
        'Answer with one letter only: '
        '${options.map((i) => letters[i]).join(', ')}.',
      );
    return b.toString();
  }

  static String _clean(String s) => s
      .replaceAll(RegExp(r'<think>[\s\S]*?</think>'), '')
      .replaceAll(RegExp(r'</?think>'), '')
      .trim();

  static int? _parseLetter(String reply, Set<int> available) {
    final m = RegExp(
      r'^[\s*"(\[]*(?:answer\s*(?:is)?\s*:?\s*)?([ABCD])\b',
      caseSensitive: false,
    ).firstMatch(reply);
    final letter =
        m?.group(1)?.toUpperCase() ??
        RegExp(r'\b(?:answer|option)\s*(?:is\s*)?:?\s*\(?([ABCD])\b')
            .allMatches(reply)
            .lastOrNull
            ?.group(1) ??
        RegExp(r'\b([ABCD])\W*$').firstMatch(reply)?.group(1);
    if (letter == null) return null;
    final idx = letters.indexOf(letter);
    return available.contains(idx) ? idx : null;
  }
}
