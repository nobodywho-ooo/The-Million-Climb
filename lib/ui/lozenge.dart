import 'package:material_ui/material_ui.dart';

/// Colours of the stage.
abstract final class StageColors {
  static const navy = Color(0xFF050B2E);
  static const panelTop = Color(0xFF1B2A7A);
  static const panelBottom = Color(0xFF070F45);
  static const silver = Color(0xFFB9C3E6);
  static const gold = Color(0xFFF2C14E);
  static const goldDeep = Color(0xFFC98A12);
  static const orange = Color(0xFFF59A23);
  static const green = Color(0xFF2FBF4A);
  static const red = Color(0xFFD63A3A);
  static const ladderText = Color(0xFFF2A93B);
}

enum LozengeStyle { normal, selected, correct, wrong, disabled }

/// A panel with pointed left/right ends and a thin "wire" running out to the
/// sides, as seen on quiz-show stages.
class Lozenge extends StatelessWidget {
  const Lozenge({
    super.key,
    required this.child,
    this.style = LozengeStyle.normal,
    this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 36, vertical: 14),
    this.minHeight = 52,
    this.showWires = true,
    this.leftWire = 4000,
    this.rightWire = 4000,
  });

  final Widget child;
  final LozengeStyle style;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final double minHeight;
  final bool showWires;

  /// Length of the wire drawn out of each pointed end. Keep it short when a
  /// sibling panel sits on that side, so the wire doesn't cross it.
  final double leftWire;
  final double rightWire;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: onTap != null
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: CustomPaint(
            key: ValueKey(style),
            painter: _LozengePainter(
              style: style,
              wires: showWires,
              leftWire: leftWire,
              rightWire: rightWire,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: minHeight),
              child: Padding(
                padding: padding,
                child: Align(
                  alignment: Alignment.centerLeft,
                  widthFactor: 1,
                  heightFactor: 1,
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LozengePainter extends CustomPainter {
  _LozengePainter({
    required this.style,
    required this.wires,
    required this.leftWire,
    required this.rightWire,
  });

  final LozengeStyle style;
  final bool wires;
  final double leftWire;
  final double rightWire;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    final tip = h * 0.42; // how far the pointy ends stick in
    final path = Path()
      ..moveTo(0, h / 2)
      ..lineTo(tip, 0)
      ..lineTo(size.width - tip, 0)
      ..lineTo(size.width, h / 2)
      ..lineTo(size.width - tip, h)
      ..lineTo(tip, h)
      ..close();

    final (top, bottom, border) = switch (style) {
      LozengeStyle.normal => (
        StageColors.panelTop,
        StageColors.panelBottom,
        StageColors.silver,
      ),
      LozengeStyle.selected => (
        const Color(0xFFFFB347),
        StageColors.goldDeep,
        const Color(0xFFFFE6A8),
      ),
      LozengeStyle.correct => (
        const Color(0xFF5BE07A),
        const Color(0xFF138A2C),
        const Color(0xFFD5FFDF),
      ),
      LozengeStyle.wrong => (
        const Color(0xFFF06A6A),
        const Color(0xFF8A1414),
        const Color(0xFFFFD5D5),
      ),
      LozengeStyle.disabled => (
        const Color(0xFF111A4D),
        const Color(0xFF060B30),
        const Color(0xFF3A4675),
      ),
    };

    if (wires) {
      final wire = Paint()
        ..color = StageColors.silver.withValues(alpha: 0.55)
        ..strokeWidth = 1.5;
      canvas.drawLine(Offset(-leftWire, h / 2), Offset(0, h / 2), wire);
      canvas.drawLine(
        Offset(size.width, h / 2),
        Offset(size.width + rightWire, h / 2),
        wire,
      );
    }

    // Outer glow.
    canvas.drawPath(
      path,
      Paint()
        ..color = border.withValues(alpha: 0.35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.outer, 6),
    );
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, bottom],
        ).createShader(Offset.zero & size),
    );
    // Gloss on the top half.
    canvas.save();
    canvas.clipPath(path);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, h * 0.45),
      Paint()..color = Colors.white.withValues(alpha: 0.06),
    );
    canvas.restore();
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..shader = LinearGradient(
          colors: [
            border.withValues(alpha: 0.7),
            border,
            border.withValues(alpha: 0.7),
          ],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(_LozengePainter old) =>
      old.style != style ||
      old.wires != wires ||
      old.leftWire != leftWire ||
      old.rightWire != rightWire;
}
