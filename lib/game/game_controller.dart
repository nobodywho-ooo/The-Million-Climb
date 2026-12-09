import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../services/ai_helper.dart';
import '../services/model_store.dart';
import 'prize_ladder.dart';
import 'question.dart';

enum GamePhase { intro, question, selected, locked, revealed, over }

enum GameOutcome { won, lost, walkedAway }

class GameController extends ChangeNotifier {
  GameController({required this.bank, required this.store})
    : ai = AiHelper(store);

  final QuestionBank bank;
  final ModelStore store;
  final AiHelper ai;
  final _rng = Random();

  GamePhase phase = GamePhase.intro;
  List<Question> _questions = const [];

  /// 0-based index of the current question (level = index + 1).
  int index = 0;
  int? selected;

  /// Answers hidden by 50:50.
  final Set<int> removed = {};
  bool fiftyUsed = false;
  bool audienceUsed = false;
  Map<int, double>? audiencePoll;

  /// The AI friend assigned to this turn (random model from `models/`).
  LocalModel? turnModel;
  AiAdvice? advice;
  StreamSubscription<AiAdvice>? _adviceSub;

  GameOutcome? outcome;
  int winnings = 0;

  int _token = 0; // invalidates pending timers when a new game starts

  Question get question => _questions[index];
  int get level => index + 1;
  int get levelsCleared =>
      phase == GamePhase.revealed && selected == question.correctIndex
      ? level
      : index;
  bool get hasAi => store.chatModels.isNotEmpty;
  Set<int> get available => {
    for (var i = 0; i < 4; i++)
      if (!removed.contains(i)) i,
  };

  /// Starts a new game. [startLevel] (1-15) skips ahead; it is only offered
  /// in debug builds, to test the later questions quickly.
  void startGame({int startLevel = 1}) {
    _token++;
    _questions = bank.drawGame(_rng);
    index = (startLevel - 1).clamp(0, prizes.length - 1);
    fiftyUsed = false;
    audienceUsed = false;
    outcome = null;
    winnings = 0;
    _startTurn();
  }

  void _startTurn() {
    selected = null;
    removed.clear();
    audiencePoll = null;
    _adviceSub?.cancel();
    advice = null;
    phase = GamePhase.question;
    final pool = store.chatModels.isNotEmpty
        ? store.chatModels
        : store.downloaded;
    turnModel = pool.isEmpty ? null : pool[_rng.nextInt(pool.length)];
    notifyListeners();
    _askAi();
  }

  void select(int i) {
    if (phase != GamePhase.question && phase != GamePhase.selected) return;
    if (removed.contains(i)) return;
    selected = i;
    phase = GamePhase.selected;
    notifyListeners();
  }

  Future<void> finalAnswer() async {
    if (phase != GamePhase.selected) return;
    final token = _token;
    phase = GamePhase.locked;
    notifyListeners();
    // Suspense grows with the stakes.
    await Future<void>.delayed(
      Duration(milliseconds: 900 + 120 * index.clamp(0, 10)),
    );
    if (token != _token) return;
    phase = GamePhase.revealed;
    notifyListeners();

    final correct = selected == question.correctIndex;
    await Future<void>.delayed(const Duration(milliseconds: 2200));
    if (token != _token) return;
    if (!correct) {
      _end(GameOutcome.lost, guaranteedPrize(index));
    } else if (level == prizes.length) {
      _end(GameOutcome.won, prizes.last);
    } else {
      index++;
      _startTurn();
    }
  }

  void walkAway() {
    if (phase != GamePhase.question && phase != GamePhase.selected) return;
    _end(GameOutcome.walkedAway, bankedPrize(index));
  }

  void _end(GameOutcome o, int amount) {
    _token++;
    _adviceSub?.cancel();
    outcome = o;
    winnings = amount;
    phase = GamePhase.over;
    notifyListeners();
  }

  void backToIntro() {
    _token++;
    _adviceSub?.cancel();
    phase = GamePhase.intro;
    notifyListeners();
  }

  // ---------------------------------------------------------------- lifelines

  bool get canUseLifeline =>
      phase == GamePhase.question || phase == GamePhase.selected;

  void useFiftyFifty() {
    if (fiftyUsed || !canUseLifeline) return;
    fiftyUsed = true;
    final wrong = [0, 1, 2, 3].where((i) => i != question.correctIndex).toList()
      ..shuffle(_rng);
    removed.addAll(wrong.take(2));
    if (selected != null && removed.contains(selected)) {
      selected = null;
      phase = GamePhase.question;
    }
    notifyListeners();
  }

  void useAudience() {
    if (audienceUsed || !canUseLifeline) return;
    audienceUsed = true;
    // The audience gets less reliable as questions get harder.
    final reliability = (0.75 - index * 0.035).clamp(0.25, 0.75);
    final opts = available.toList();
    final weights = <int, double>{};
    for (final i in opts) {
      weights[i] = _rng.nextDouble() * (1 - reliability);
    }
    // Usually the crowd leans right; sometimes it is fooled on hard ones.
    final fooled = _rng.nextDouble() > reliability + 0.2;
    final favourite = fooled
        ? (opts.where((i) => i != question.correctIndex).toList()
                ..shuffle(_rng))
              .firstOrNull
        : question.correctIndex;
    weights[favourite ?? question.correctIndex] =
        weights[favourite ?? question.correctIndex]! + reliability;
    final total = weights.values.fold(0.0, (a, b) => a + b);
    audiencePoll = {for (final e in weights.entries) e.key: e.value / total};
    notifyListeners();
  }

  bool get aiBusy =>
      advice != null &&
      advice!.phase != AiPhase.done &&
      advice!.phase != AiPhase.error;

  /// Ask this turn's AI friend. Runs automatically at the start of each turn.
  void _askAi() {
    final model = turnModel;
    if (model == null || advice != null || !canUseLifeline) return;
    final token = _token;
    final turn = index;
    _adviceSub = ai
        .ask(question: question, available: available, model: model)
        .listen((a) {
          if (token != _token || turn != index) return;
          advice = a;
          notifyListeners();
        });
  }

  @override
  void dispose() {
    _adviceSub?.cancel();
    super.dispose();
  }
}
