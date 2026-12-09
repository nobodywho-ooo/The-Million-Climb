import 'package:nobodywho/nobodywho.dart' as nw;

import '../game/question.dart';
import 'model_store.dart';

enum AiPhase { loading, thinking, deciding, done, error }

/// Immutable snapshot of what the AI friend is doing / has said.
class AiAdvice {
  const AiAdvice({
    required this.phase,
    required this.model,
    this.text = '',
    this.pick,
    this.probabilities,
    this.refereeUsed = false,
    this.error,
  });

  final AiPhase phase;
  final LocalModel model;

  /// What the chat model said (streamed).
  final String text;

  /// Index (0-3) of the answer the AI goes for, if any.
  final int? pick;

  /// Per-answer probabilities (index -> 0..1) when a Laya model scored it.
  final Map<int, double>? probabilities;

  /// True when a Laya model turned the chat reply into a final pick.
  final bool refereeUsed;
  final String? error;

  AiAdvice copyWith({
    AiPhase? phase,
    String? text,
    int? pick,
    Map<int, double>? probabilities,
    bool? refereeUsed,
    String? error,
  }) => AiAdvice(
    phase: phase ?? this.phase,
    model: model,
    text: text ?? this.text,
    pick: pick ?? this.pick,
    probabilities: probabilities ?? this.probabilities,
    refereeUsed: refereeUsed ?? this.refereeUsed,
    error: error ?? this.error,
  );
}

/// Runs the "AI friend" help using NobodyWho.
///
/// * A chat model reads the question and answers in natural language.
/// * If a Laya decision model is present in `models/`, it reads the chat
///   model's reply and maps it onto one of the options (robust answer
///   extraction, with probabilities). If Laya is the only model available,
///   it answers the question directly.
class AiHelper {
  AiHelper(this.store);

  final ModelStore store;

  String? _chatPath;
  Future<nw.Model>? _chatModel;
  Future<nw.Decision>? _laya;

  static const _systemPrompt =
      'You are a contestant\'s friend on a TV quiz show. You are smart, '
      'confident and brief. When given a multiple-choice question, you reply '
      'with the letter of the answer you believe is correct, a colon, and one '
      'short sentence explaining why.';

  /// Start loading [model] in the background so the help is quick.
  void preload(LocalModel model) {
    try {
      if (model.kind == ModelKind.laya) {
        _loadLaya();
      } else {
        _loadChat(model);
      }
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

  Future<nw.Decision>? _loadLaya() {
    final laya = store.layaModel;
    if (laya == null) return null;
    if (_laya != null) return _laya;
    final future = nw.Decision.fromPath(
      modelPath: store.pathOf(laya)!,
      nCtx: 2048,
    );
    _laya = future;
    future.then(
      (_) {},
      onError: (Object _) {
        if (_laya == future) _laya = null;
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
      if (model.kind == ModelKind.laya) {
        advice = advice.copyWith(phase: AiPhase.deciding);
        yield advice;
        final scored = await _decide(question, available, null);
        final pct = ((scored.probs[scored.pick] ?? 0) * 100).round();
        yield advice.copyWith(
          phase: AiPhase.done,
          pick: scored.pick,
          probabilities: scored.probs,
          refereeUsed: true,
          text:
              'I\'m $pct% sure it\'s ${letters[scored.pick]}: '
              '${question.answers[scored.pick]}.',
        );
        return;
      }

      final llm = await _loadChat(model);
      advice = advice.copyWith(phase: AiPhase.thinking);
      yield advice;

      final prompt = _prompt(question, available);
      final allowed = (available.toList()..sort())
          .map((i) => letters[i])
          .join();
      // Force "<letter>: <one sentence>" so the reply is always usable.
      final constrained = nw.SamplerPresets.constrainWithRegex(
        pattern: '[$allowed]: [^\\n]{8,220}',
      );
      final buf = StringBuffer();
      Stream<String> run(nw.SamplerConfig sampler) => nw.Chat(
        model: llm,
        systemPrompt: _systemPrompt,
        contextSize: 2048,
        allowThinking: false,
        sampler: sampler,
      ).ask(prompt);
      try {
        await for (final token in run(constrained)) {
          buf.write(token);
          advice = advice.copyWith(text: _clean(buf.toString()));
          yield advice;
        }
      } catch (_) {
        // Some models/templates reject grammars: retry unconstrained.
        buf.clear();
        await for (final token in run(
          nw.SamplerPresets.temperature(temperature: 0.3),
        )) {
          buf.write(token);
          advice = advice.copyWith(text: _clean(buf.toString()));
          yield advice;
          if (buf.length > 600) break; // keep it a "short call"
        }
      }
      final reply = _clean(buf.toString());

      int? pick = _parseLetter(reply, available);
      Map<int, double>? probs;
      var referee = false;
      if (store.layaModel != null && reply.isNotEmpty) {
        advice = advice.copyWith(phase: AiPhase.deciding, text: reply);
        yield advice;
        try {
          final scored = await _decide(question, available, reply);
          pick = scored.pick;
          probs = scored.probs;
          referee = true;
        } catch (_) {
          // Fall back to the parsed letter.
        }
      }

      yield advice.copyWith(
        phase: AiPhase.done,
        text: reply,
        pick: pick,
        probabilities: probs,
        refereeUsed: referee,
      );
    } catch (e) {
      yield advice.copyWith(phase: AiPhase.error, error: e.toString());
    }
  }

  String _prompt(Question q, Set<int> available) {
    final b = StringBuffer()
      ..writeln('Question: ${q.text}')
      ..writeln();
    for (final i in available.toList()..sort()) {
      b.writeln('${letters[i]}: ${q.answers[i]}');
    }
    b
      ..writeln()
      ..write('Which one is correct? Start your reply with the letter.');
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
            .firstMatch(reply)
            ?.group(1);
    if (letter == null) return null;
    final idx = letters.indexOf(letter);
    return available.contains(idx) ? idx : null;
  }

  Future<({int pick, Map<int, double> probs})> _decide(
    Question q,
    Set<int> available,
    String? friendReply,
  ) async {
    final laya = _loadLaya();
    if (laya == null) throw StateError('No Laya model available');
    final decision = await laya;
    final idx = available.toList()..sort();
    final criteria = {for (final i in idx) letters[i]: q.answers[i]};
    final state = <String, Object>{
      'question': q.text,
      'options': criteria,
      'friend_reply': ?friendReply,
    };
    final instructions = friendReply == null
        ? 'Which option is the correct answer to this general-knowledge '
              'quiz question?'
        : 'Which option does the friend\'s reply choose as the answer?';
    final result = await decision.decide(
      state: state,
      questions: {
        'answer': {
          'type': 'choice',
          'instructions': instructions,
          'criteria': criteria,
        },
      },
    );
    final answer = ((result as Map)['answers'] as Map)['answer'] as Map;
    final choice = answer['choice'].toString();
    final rawProbs = (answer['probabilities'] as Map?) ?? const {};
    final probs = <int, double>{
      for (final e in rawProbs.entries)
        if (letters.contains(e.key.toString()))
          letters.indexOf(e.key.toString()): (e.value as num).toDouble(),
    };
    final pick = letters.indexOf(choice);
    if (pick < 0) throw StateError('Laya returned unknown choice "$choice"');
    return (pick: pick, probs: probs);
  }
}
