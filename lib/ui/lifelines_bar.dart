import 'package:material_ui/material_ui.dart';

import '../game/game_controller.dart';
import 'lozenge.dart';

class LifelinesBar extends StatelessWidget {
  const LifelinesBar({super.key, required this.game});

  final GameController game;

  @override
  Widget build(BuildContext context) {
    final live = game.canUseLifeline;
    final model = game.turnModel;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _Lifeline(
          tooltip: '50:50 — remove two wrong answers',
          used: game.fiftyUsed,
          enabled: live,
          onTap: game.useFiftyFifty,
          child: const Text(
            '50:50',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
        ),
        _Lifeline(
          tooltip: 'Ask the audience',
          used: game.audienceUsed,
          enabled: live,
          onTap: game.useAudience,
          child: const Icon(Icons.groups, color: Colors.white, size: 26),
        ),
        _Lifeline(
          tooltip: model == null
              ? 'Download the AI models from the main menu to get an AI friend'
              : 'Ask your AI friend: ${model.displayName}\n(a new friend every question)',
          used: model == null || game.advice != null,
          enabled: live && model != null,
          onTap: game.askAi,
          child: const Icon(
            Icons.smart_toy_outlined,
            color: Colors.white,
            size: 26,
          ),
        ),
      ],
    );
  }
}

class _Lifeline extends StatelessWidget {
  const _Lifeline({
    required this.tooltip,
    required this.used,
    required this.enabled,
    required this.onTap,
    required this.child,
  });

  final String tooltip;
  final bool used;
  final bool enabled;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final active = enabled && !used;
    return Tooltip(
      message: tooltip,
      child: MouseRegion(
        cursor: active ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: GestureDetector(
          onTap: active ? onTap : null,
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 300),
            opacity: used ? 0.35 : 1,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 68,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [StageColors.panelTop, StageColors.panelBottom],
                    ),
                    border: Border.all(color: StageColors.silver, width: 1.5),
                    boxShadow: [
                      if (active)
                        BoxShadow(
                          color: const Color(0xFF7C8CFF).withValues(alpha: 0.4),
                          blurRadius: 8,
                        ),
                    ],
                  ),
                  child: child,
                ),
                if (used)
                  Transform.rotate(
                    angle: -0.5,
                    child: Container(
                      width: 70,
                      height: 3,
                      color: StageColors.red,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
