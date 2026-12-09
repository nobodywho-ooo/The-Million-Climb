import 'package:material_ui/material_ui.dart';

import '../game/game_controller.dart';
import '../game/prize_ladder.dart';
import 'help_panels.dart';
import 'lifelines_bar.dart';
import 'lozenge.dart';

/// Right-hand sidebar: lifelines on top, the AI friend's answer, then the
/// money ladder (scrollable) below.
class LadderPanel extends StatelessWidget {
  const LadderPanel({super.key, required this.game});

  final GameController game;

  @override
  Widget build(BuildContext context) {
    final current = game.phase == GamePhase.over ? -1 : game.level;
    final cleared = game.levelsCleared;
    final advice = game.advice;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF3C2A7E), Color(0xFF2A1F66), Color(0xFF1A1450)],
        ),
        border: Border(
          left: BorderSide(color: StageColors.silver.withValues(alpha: 0.25)),
        ),
      ),
      child: SafeArea(
        left: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
          child: LayoutBuilder(
            builder: (context, box) => Column(
              children: [
                LifelinesBar(game: game),
                if (advice != null) ...[
                  const SizedBox(height: 16),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: box.maxHeight * 0.45,
                    ),
                    child: SingleChildScrollView(
                      child: AiFriendPanel(advice: advice),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Expanded(
                  child: _LadderList(current: current, cleared: cleared),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The prize levels, top prize first, scrolling to keep the current one in
/// view.
class _LadderList extends StatefulWidget {
  const _LadderList({required this.current, required this.cleared});

  final int current;
  final int cleared;

  @override
  State<_LadderList> createState() => _LadderListState();
}

class _LadderListState extends State<_LadderList> {
  static const _rowH = 34.0;
  final _controller = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollToCurrent(animate: false);
  }

  @override
  void didUpdateWidget(_LadderList old) {
    super.didUpdateWidget(old);
    if (old.current != widget.current) _scrollToCurrent(animate: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _scrollToCurrent({required bool animate}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controller.hasClients || widget.current < 1) return;
      final pos = _controller.position;
      // Row offset from the top (levels are listed top prize first), centred.
      final rowTop = (prizes.length - widget.current) * _rowH;
      final target = (rowTop - (pos.viewportDimension - _rowH) / 2).clamp(
        0.0,
        pos.maxScrollExtent,
      );
      if (animate) {
        _controller.animateTo(
          target,
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeOut,
        );
      } else {
        _controller.jumpTo(target);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        // Keep the ladder pinned to the bottom when it fits entirely.
        final fits = box.maxHeight >= prizes.length * _rowH;
        return ListView(
          controller: _controller,
          padding: EdgeInsets.only(
            top: fits ? box.maxHeight - prizes.length * _rowH : 0,
          ),
          children: [
            for (var level = prizes.length; level >= 1; level--)
              SizedBox(
                height: _rowH,
                child: _LadderRow(
                  level: level,
                  isCurrent: level == widget.current,
                  isCleared: level <= widget.cleared,
                  fontSize: 16,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _LadderRow extends StatelessWidget {
  const _LadderRow({
    required this.level,
    required this.isCurrent,
    required this.isCleared,
    required this.fontSize,
  });

  final int level;
  final bool isCurrent;
  final bool isCleared;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final safe = safeLevels.contains(level);
    final color = isCurrent
        ? Colors.black
        : safe
        ? Colors.white
        : StageColors.ladderText;
    final style = TextStyle(
      color: color,
      fontSize: fontSize,
      fontWeight: safe || isCurrent ? FontWeight.w700 : FontWeight.w500,
      letterSpacing: 0.5,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          SizedBox(width: 30, child: Text('$level', style: style)),
          SizedBox(
            width: 16,
            child: isCleared && !isCurrent
                ? Icon(
                    Icons.diamond,
                    size: fontSize * 0.7,
                    color: StageColors.gold,
                  )
                : null,
          ),
          const Spacer(),
          Text(formatPrize(prizes[level - 1]), style: style),
        ],
      ),
    );
    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOut,
      decoration: isCurrent
          ? ShapeDecoration(
              shape: const _ArrowBarBorder(),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFFFD77A), StageColors.orange],
              ),
              shadows: [
                BoxShadow(
                  color: StageColors.gold.withValues(alpha: 0.5),
                  blurRadius: 10,
                ),
              ],
            )
          : null,
      child: row,
    );
  }
}

/// Bar with pointed ends, used to highlight the current ladder level.
class _ArrowBarBorder extends ShapeBorder {
  const _ArrowBarBorder();

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      getOuterPath(rect);

  @override
  Path getOuterPath(Rect r, {TextDirection? textDirection}) {
    final tip = r.height * 0.45;
    return Path()
      ..moveTo(r.left, r.center.dy)
      ..lineTo(r.left + tip, r.top)
      ..lineTo(r.right - tip, r.top)
      ..lineTo(r.right, r.center.dy)
      ..lineTo(r.right - tip, r.bottom)
      ..lineTo(r.left + tip, r.bottom)
      ..close();
  }

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    canvas.drawPath(
      getOuterPath(rect),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = const Color(0xFFFFF3CF),
    );
  }

  @override
  ShapeBorder scale(double t) => this;
}
