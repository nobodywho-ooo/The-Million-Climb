import 'package:material_ui/material_ui.dart';

import '../game/question.dart';
import '../services/ai_helper.dart';
import 'lozenge.dart';

BoxDecoration _panelDecoration() => BoxDecoration(
  borderRadius: BorderRadius.circular(14),
  gradient: LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      StageColors.panelTop.withValues(alpha: 0.92),
      StageColors.panelBottom.withValues(alpha: 0.92),
    ],
  ),
  border: Border.all(color: StageColors.silver.withValues(alpha: 0.6)),
  boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 16)],
);

/// Shows what this turn's AI friend is saying.
class AiFriendPanel extends StatelessWidget {
  const AiFriendPanel({super.key, required this.advice});

  final AiAdvice advice;

  @override
  Widget build(BuildContext context) {
    final status = switch (advice.phase) {
      AiPhase.loading => 'Calling… (loading model)',
      AiPhase.thinking => 'Thinking…',
      AiPhase.deciding => 'Laya is weighing the options…',
      AiPhase.done =>
        advice.pick == null ? 'Not sure…' : 'Goes for ${letters[advice.pick!]}',
      AiPhase.error => 'The line dropped',
    };
    final busy = advice.phase != AiPhase.done && advice.phase != AiPhase.error;
    return Container(
      constraints: const BoxConstraints(maxWidth: 460),
      padding: const EdgeInsets.all(16),
      decoration: _panelDecoration(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.smart_toy_outlined, color: StageColors.gold),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  advice.model.displayName,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ),
              if (busy)
                const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: StageColors.gold,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            status,
            style: TextStyle(
              color: advice.phase == AiPhase.error
                  ? StageColors.red
                  : StageColors.orange,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (advice.text.isNotEmpty) ...[
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 120),
              child: SingleChildScrollView(
                reverse: true,
                child: Text(
                  '“${advice.text}”',
                  style: const TextStyle(
                    color: Colors.white,
                    fontStyle: FontStyle.italic,
                    height: 1.35,
                  ),
                ),
              ),
            ),
          ],
          if (advice.error != null) ...[
            const SizedBox(height: 6),
            Text(
              advice.error!,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ],
          if (advice.probabilities != null &&
              advice.probabilities!.isNotEmpty) ...[
            const SizedBox(height: 10),
            for (final e in advice.probabilities!.entries)
              _ProbRow(
                label: letters[e.key],
                value: e.value,
                highlight: e.key == advice.pick,
              ),
          ],
          if (advice.refereeUsed && advice.phase == AiPhase.done)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                'Pick scored by Laya',
                style: TextStyle(color: Colors.white54, fontSize: 11),
              ),
            ),
        ],
      ),
    );
  }
}

class _ProbRow extends StatelessWidget {
  const _ProbRow({
    required this.label,
    required this.value,
    required this.highlight,
  });

  final String label;
  final double value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(
            width: 20,
            child: Text(
              label,
              style: const TextStyle(
                color: StageColors.orange,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: value.clamp(0, 1),
                minHeight: 8,
                backgroundColor: Colors.white12,
                color: highlight ? StageColors.gold : StageColors.silver,
              ),
            ),
          ),
          SizedBox(
            width: 46,
            child: Text(
              '${(value * 100).round()}%',
              textAlign: TextAlign.right,
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

/// Bar chart of the audience vote.
class AudiencePanel extends StatelessWidget {
  const AudiencePanel({super.key, required this.poll});

  final Map<int, double> poll;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 260,
      height: 210,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: _panelDecoration(),
      child: Column(
        children: [
          const Text(
            'AUDIENCE',
            style: TextStyle(
              color: StageColors.gold,
              fontWeight: FontWeight.w800,
              letterSpacing: 3,
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < 4; i++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: poll[i] ?? 0),
                        duration: const Duration(milliseconds: 1200),
                        curve: Curves.easeOutCubic,
                        builder: (_, v, _) => Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text(
                              '${(v * 100).round()}%',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Flexible(
                              child: FractionallySizedBox(
                                widthFactor: 1,
                                heightFactor: v.clamp(0.01, 1),
                                child: Container(
                                  decoration: const BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.bottomCenter,
                                      end: Alignment.topCenter,
                                      colors: [
                                        Color(0xFF3B5BFF),
                                        Color(0xFF9FB4FF),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              letters[i],
                              style: const TextStyle(
                                color: StageColors.orange,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
