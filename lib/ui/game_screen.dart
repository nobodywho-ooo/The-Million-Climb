import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../game/game_controller.dart';
import '../game/prize_ladder.dart';
import '../game/question.dart';
import '../services/ai_helper.dart';
import '../services/model_store.dart';
import 'download_card.dart';
import 'help_panels.dart';
import 'ladder_panel.dart';
import 'lifelines_bar.dart';
import 'lozenge.dart';
import 'stage.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.game});

  final GameController game;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  final _focus = FocusNode();

  GameController get game => widget.game;

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    final idx = {
      LogicalKeyboardKey.keyA: 0,
      LogicalKeyboardKey.keyB: 1,
      LogicalKeyboardKey.keyC: 2,
      LogicalKeyboardKey.keyD: 3,
    }[k];
    if (idx != null) {
      game.select(idx);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.numpadEnter) {
      if (game.phase == GamePhase.intro || game.phase == GamePhase.over) {
        game.startGame();
      } else {
        game.finalAnswer();
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: ListenableBuilder(
        listenable: game,
        builder: (context, _) {
          return LayoutBuilder(
            builder: (context, box) {
              final wide = box.maxWidth >= 900;
              final playing =
                  game.phase != GamePhase.intro && game.phase != GamePhase.over;
              return Scaffold(
                backgroundColor: StageColors.navy,
                endDrawer: !wide && playing
                    ? Drawer(width: 300, child: LadderPanel(game: game))
                    : null,
                body: StageBackground(
                  child: switch (game.phase) {
                    GamePhase.intro => _IntroView(game: game),
                    GamePhase.over => _GameOverView(game: game),
                    _ => Row(
                      children: [
                        Expanded(
                          child: _PlayView(game: game, wide: wide),
                        ),
                        if (wide)
                          SizedBox(
                            width: (box.maxWidth * 0.26).clamp(280, 360),
                            child: LadderPanel(game: game),
                          ),
                      ],
                    ),
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _PlayView extends StatelessWidget {
  const _PlayView({required this.game, required this.wide});

  final GameController game;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final q = game.question;
    return SafeArea(
      right: false,
      child: Column(
        children: [
          _TopBar(game: game, wide: wide),
          Expanded(child: _HelpArea(game: game)),
          _Controls(game: game),
          const SizedBox(height: 14),
          _QuestionBox(text: q.text, level: game.level),
          const SizedBox(height: 18),
          _AnswerRow(game: game, first: 0),
          const SizedBox(height: 12),
          _AnswerRow(game: game, first: 2),
          const SizedBox(height: 28),
        ],
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.game, required this.wide});

  final GameController game;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 12, 0),
      child: Row(
        children: [
          Text(
            'QUESTION ${game.level}',
            style: const TextStyle(
              color: StageColors.silver,
              fontWeight: FontWeight.w700,
              letterSpacing: 2,
            ),
          ),
          const SizedBox(width: 12),
          Text(
            'for ${formatPrize(prizes[game.index])}',
            style: const TextStyle(
              color: StageColors.gold,
              fontWeight: FontWeight.w700,
            ),
          ),
          const Spacer(),
          if (!wide) ...[
            SizedBox(width: 240, child: LifelinesBar(game: game)),
            Builder(
              builder: (context) => IconButton(
                tooltip: 'Money ladder',
                color: StageColors.gold,
                icon: const Icon(Icons.format_list_numbered),
                onPressed: () => Scaffold.of(context).openEndDrawer(),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _HelpArea extends StatelessWidget {
  const _HelpArea({required this.game});

  final GameController game;

  @override
  Widget build(BuildContext context) {
    final panels = <Widget>[
      if (game.advice != null) AiFriendPanel(advice: game.advice!),
      if (game.audiencePoll != null) AudiencePanel(poll: game.audiencePoll!),
    ];
    if (panels.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Opacity(opacity: 0.9, child: GameEmblem(size: 150)),
            if (game.turnModel != null) ...[
              const SizedBox(height: 14),
              Text(
                'Your AI friend this question: ${game.turnModel!.displayName}',
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
            ],
          ],
        ),
      );
    }
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Wrap(
          spacing: 20,
          runSpacing: 16,
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: panels,
        ),
      ),
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({required this.game});

  final GameController game;

  @override
  Widget build(BuildContext context) {
    final canWalk =
        game.phase == GamePhase.question || game.phase == GamePhase.selected;
    return SizedBox(
      height: 48,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (canWalk)
            TextButton.icon(
              onPressed: () => _confirmWalk(context),
              icon: const Icon(
                Icons.directions_walk,
                color: StageColors.silver,
              ),
              label: Text(
                'Walk away with ${formatPrize(bankedPrize(game.index))}',
                style: const TextStyle(color: StageColors.silver),
              ),
            ),
          if (game.phase == GamePhase.selected) ...[
            const SizedBox(width: 20),
            Lozenge(
              style: LozengeStyle.selected,
              showWires: false,
              minHeight: 40,
              padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 8),
              onTap: game.finalAnswer,
              child: const Text(
                'FINAL ANSWER',
                style: TextStyle(
                  color: Colors.black,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _confirmWalk(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: StageColors.panelBottom,
        title: const Text('Walk away?', style: TextStyle(color: Colors.white)),
        content: Text(
          'You will leave with ${formatPrize(bankedPrize(game.index))}.',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep playing'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Take the money'),
          ),
        ],
      ),
    );
    if (ok == true) game.walkAway();
  }
}

class _QuestionBox extends StatelessWidget {
  const _QuestionBox({required this.text, required this.level});

  final String text;
  final int level;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 48),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 450),
        transitionBuilder: (child, a) => FadeTransition(
          opacity: a,
          child: ScaleTransition(
            scale: Tween(begin: 0.96, end: 1.0).animate(a),
            child: child,
          ),
        ),
        child: Lozenge(
          key: ValueKey(level),
          minHeight: 96,
          padding: const EdgeInsets.symmetric(horizontal: 64, vertical: 20),
          child: SizedBox(
            width: double.infinity,
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w500,
                height: 1.3,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AnswerRow extends StatelessWidget {
  const _AnswerRow({required this.game, required this.first});

  final GameController game;
  final int first;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _AnswerTile(game: game, i: first),
            ),
            const SizedBox(width: _answerGap),
            Expanded(
              child: _AnswerTile(game: game, i: first + 1),
            ),
          ],
        ),
      ),
    );
  }
}

const double _answerGap = 14;

class _AnswerTile extends StatelessWidget {
  const _AnswerTile({required this.game, required this.i});

  final GameController game;
  final int i;

  @override
  Widget build(BuildContext context) {
    final q = game.question;
    final removed = game.removed.contains(i);
    final isSel = game.selected == i;
    final style = switch (game.phase) {
      _ when removed => LozengeStyle.disabled,
      GamePhase.revealed when i == q.correctIndex => LozengeStyle.correct,
      GamePhase.revealed when isSel => LozengeStyle.wrong,
      GamePhase.selected ||
      GamePhase.locked ||
      GamePhase.revealed when isSel => LozengeStyle.selected,
      _ => LozengeStyle.normal,
    };
    final highlighted =
        style == LozengeStyle.selected ||
        style == LozengeStyle.correct ||
        style == LozengeStyle.wrong;
    final advice = game.advice;
    final aiPick =
        advice != null &&
        advice.phase == AiPhase.done &&
        advice.pick == i &&
        !removed;
    // Left column (A/C) wires go out left and across the gap only; right
    // column (B/D) wires go out right only, so no wire crosses a panel.
    final leftColumn = i.isEven;
    return Lozenge(
      style: style,
      leftWire: leftColumn ? 4000 : 0,
      rightWire: leftColumn ? _answerGap : 4000,
      onTap: removed ? null : () => game.select(i),
      child: Row(
        children: [
          Text(
            '${letters[i]}:',
            style: TextStyle(
              color: highlighted ? Colors.white : StageColors.orange,
              fontWeight: FontWeight.w700,
              fontSize: 17,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              removed ? '' : q.answers[i],
              style: TextStyle(
                color: style == LozengeStyle.selected
                    ? Colors.black
                    : Colors.white,
                fontSize: 17,
              ),
            ),
          ),
          if (aiPick)
            const Tooltip(
              message: 'Your AI friend picked this',
              child: Icon(Icons.smart_toy, size: 18, color: StageColors.gold),
            ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ intro/over

class _IntroView extends StatefulWidget {
  const _IntroView({required this.game});

  final GameController game;

  @override
  State<_IntroView> createState() => _IntroViewState();
}

class _IntroViewState extends State<_IntroView> {
  bool _skipped = false;

  GameController get game => widget.game;

  Future<void> _confirmDelete(BuildContext context) async {
    final store = game.store;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: StageColors.panelBottom,
        title: const Text(
          'Remove AI models?',
          style: TextStyle(color: Colors.white),
        ),
        content: Text(
          'This frees ${formatBytes(store.totalBytes - store.missingBytes)}. '
          'You can download them again later.',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await store.deleteAll();
      setState(() => _skipped = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = game.store;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final needsDownload = !store.allDownloaded && !_skipped;
        final names = store.downloaded.map((m) => m.displayName).join(', ');
        return Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                GameEmblem(size: needsDownload ? 140 : 200),
                const SizedBox(height: 20),
                const Text(
                  'THE MILLION CLIMB',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: StageColors.gold,
                    fontSize: 40,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 6,
                    shadows: [Shadow(color: Colors.black, blurRadius: 12)],
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  '15 questions • 3 safe havens • one million',
                  style: TextStyle(color: StageColors.silver, letterSpacing: 1),
                ),
                const SizedBox(height: 28),
                if (needsDownload)
                  ModelDownloadCard(
                    store: store,
                    onSkip: () => setState(() => _skipped = true),
                  )
                else ...[
                  SizedBox(
                    width: 280,
                    child: Lozenge(
                      onTap: game.startGame,
                      showWires: false,
                      child: const Center(
                        child: Text(
                          'PLAY',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 4,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),
                  Icon(
                    Icons.smart_toy_outlined,
                    color: names.isEmpty ? Colors.white38 : StageColors.gold,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    names.isEmpty
                        ? 'Playing without AI friends'
                        : 'AI friends ready: $names',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                  if (names.isNotEmpty)
                    TextButton(
                      onPressed: () => _confirmDelete(context),
                      child: Text(
                        'Remove models '
                        '(${formatBytes(store.totalBytes - store.missingBytes)})',
                        style: const TextStyle(
                          color: Colors.white38,
                          fontSize: 12,
                        ),
                      ),
                    )
                  else
                    TextButton(
                      onPressed: () => setState(() => _skipped = false),
                      child: const Text('Download AI friends'),
                    ),
                ],
                if (kDebugMode) ...[
                  const SizedBox(height: 28),
                  _DebugLevelPicker(
                    onPick: (level) => game.startGame(startLevel: level),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Debug builds only: start the game directly at any question.
class _DebugLevelPicker extends StatelessWidget {
  const _DebugLevelPicker({required this.onPick});

  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 520,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: StageColors.orange.withValues(alpha: 0.7),
          style: BorderStyle.solid,
        ),
        color: Colors.black.withValues(alpha: 0.25),
      ),
      child: Column(
        children: [
          const Text(
            'DEBUG · START AT QUESTION',
            style: TextStyle(
              color: StageColors.orange,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              for (var level = 1; level <= prizes.length; level++)
                Tooltip(
                  message: formatPrize(prizes[level - 1]),
                  child: SizedBox(
                    width: 40,
                    height: 32,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        padding: EdgeInsets.zero,
                        foregroundColor: safeLevels.contains(level)
                            ? Colors.white
                            : StageColors.ladderText,
                        side: BorderSide(
                          color: StageColors.silver.withValues(alpha: 0.5),
                        ),
                      ),
                      onPressed: () => onPick(level),
                      child: Text('$level'),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GameOverView extends StatelessWidget {
  const _GameOverView({required this.game});

  final GameController game;

  @override
  Widget build(BuildContext context) {
    final (title, subtitle) = switch (game.outcome) {
      GameOutcome.won => ('MILLIONAIRE!', 'You answered all 15 questions.'),
      GameOutcome.walkedAway => ('YOU WALKED AWAY', 'A wise decision.'),
      _ => ('GAME OVER', 'That was not the right answer.'),
    };
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const GameEmblem(size: 140),
          const SizedBox(height: 24),
          Text(
            title,
            style: const TextStyle(
              color: StageColors.gold,
              fontSize: 36,
              fontWeight: FontWeight.w900,
              letterSpacing: 4,
            ),
          ),
          const SizedBox(height: 8),
          Text(subtitle, style: const TextStyle(color: StageColors.silver)),
          const SizedBox(height: 28),
          SizedBox(
            width: 360,
            child: Lozenge(
              style: LozengeStyle.selected,
              showWires: false,
              minHeight: 70,
              child: Center(
                child: Text(
                  formatPrize(game.winnings),
                  style: const TextStyle(
                    color: Colors.black,
                    fontSize: 30,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 32),
          SizedBox(
            width: 260,
            child: Lozenge(
              onTap: game.startGame,
              showWires: false,
              child: const Center(
                child: Text(
                  'PLAY AGAIN',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 3,
                  ),
                ),
              ),
            ),
          ),
          TextButton(
            onPressed: game.backToIntro,
            child: const Text(
              'Main menu',
              style: TextStyle(color: StageColors.silver),
            ),
          ),
        ],
      ),
    );
  }
}
