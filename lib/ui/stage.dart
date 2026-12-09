import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'lozenge.dart';

/// Dark studio background with a central glow and light beams.
///
/// The beams rotate around the centre of [focusKey]'s widget (the game logo).
/// While it is hidden they stay where it was last seen, or near the top
/// centre if it has not been shown yet.
///
/// When [animate] is false the beams freeze where they are.
class StageBackground extends StatefulWidget {
  const StageBackground({
    super.key,
    required this.child,
    this.focusKey,
    this.animate = true,
  });

  final Widget child;
  final GlobalKey? focusKey;
  final bool animate;

  @override
  State<StageBackground> createState() => _StageBackgroundState();
}

class _StageBackgroundState extends State<StageBackground>
    with SingleTickerProviderStateMixin {
  late final _anim = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 24),
  );

  @override
  void initState() {
    super.initState();
    if (widget.animate) _anim.repeat();
  }

  @override
  void didUpdateWidget(StageBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animate == oldWidget.animate) return;
    if (widget.animate) {
      _anim.repeat();
    } else {
      _anim.stop();
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  Offset? _lastOrigin;

  /// Centre of the focus widget in this background's coordinates.
  Offset? _origin() {
    final self = context.findRenderObject();
    final target = widget.focusKey?.currentContext?.findRenderObject();
    if (self is RenderBox &&
        target is RenderBox &&
        self.hasSize &&
        target.hasSize &&
        target.attached) {
      _lastOrigin = target.localToGlobal(
        target.size.center(Offset.zero),
        ancestor: self,
      );
    }
    return _lastOrigin;
  }

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0, -0.35),
          radius: 1.2,
          colors: [Color(0xFF2B2F8F), Color(0xFF0E1250), StageColors.navy],
          stops: [0, 0.45, 1],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: AnimatedBuilder(
              animation: _anim,
              builder: (context, _) =>
                  CustomPaint(painter: _BeamsPainter(_anim.value, _origin())),
            ),
          ),
          widget.child,
        ],
      ),
    );
  }
}

class _BeamsPainter extends CustomPainter {
  _BeamsPainter(this.t, this.focus);

  final double t;
  final Offset? focus;

  @override
  void paint(Canvas canvas, Size size) {
    final origin = focus ?? Offset(size.width * 0.5, size.height * 0.32);
    final r = size.longestSide * 1.2;
    const beams = 14;
    for (var i = 0; i < beams; i++) {
      final a = (i / beams) * 2 * pi + t * 2 * pi;
      final spread = 0.06;
      final path = Path()
        ..moveTo(origin.dx, origin.dy)
        ..lineTo(
          origin.dx + cos(a - spread) * r,
          origin.dy + sin(a - spread) * r,
        )
        ..lineTo(
          origin.dx + cos(a + spread) * r,
          origin.dy + sin(a + spread) * r,
        )
        ..close();
      canvas.drawPath(
        path,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFF8FA4FF).withValues(alpha: 0.10),
              Colors.transparent,
            ],
          ).createShader(Rect.fromCircle(center: origin, radius: r * 0.6)),
      );
    }
    // Floor glow.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.width / 2, size.height * 1.05),
        width: size.width * 1.2,
        height: size.height * 0.5,
      ),
      Paint()
        ..color = const Color(0xFF3A49C9).withValues(alpha: 0.25)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 60),
    );
  }

  @override
  bool shouldRepaint(_BeamsPainter old) => old.t != t || old.focus != focus;
}

/// Original game emblem: a gold ring with a stylised climbing staircase.
class GameEmblem extends StatelessWidget {
  const GameEmblem({super.key, this.size = 160});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _EmblemPainter()),
    );
  }
}

class _EmblemPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final bounds = Offset.zero & size;
    // 5px on screen, thicker when drawn large (e.g. the app icon).
    final ringWidth = max(5.0, r * 0.035);
    // Draw through an offscreen layer so edges are anti-aliased the same way
    // on every screen (the in-game emblem already got one from its Opacity).
    canvas.saveLayer(bounds.inflate(2), Paint());
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..isAntiAlias = true
        ..shader = const RadialGradient(
          colors: [Color(0xFF2E3BB0), Color(0xFF0A0F4A)],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    // Gold ring as a filled annulus (crisper than a thick stroke).
    final ring = Path()
      ..fillType = PathFillType.evenOdd
      ..addOval(Rect.fromCircle(center: c, radius: r - 0.5))
      ..addOval(Rect.fromCircle(center: c, radius: r - 0.5 - ringWidth));
    canvas.drawPath(
      ring,
      Paint()
        ..isAntiAlias = true
        ..shader = const SweepGradient(
          colors: [
            StageColors.gold,
            StageColors.goldDeep,
            Color(0xFFFFF1C1),
            StageColors.goldDeep,
            StageColors.gold,
          ],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    // Staircase of 5 steps climbing to a star.
    final step = r * 0.22;
    final base = Offset(c.dx - step * 2.5, c.dy + step * 1.6);
    final stairs = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.bottomLeft,
        end: Alignment.topRight,
        colors: [StageColors.goldDeep, StageColors.gold],
      ).createShader(Rect.fromCircle(center: c, radius: r));
    for (var i = 0; i < 5; i++) {
      canvas.drawRect(
        Rect.fromLTWH(
          base.dx + i * step,
          base.dy - (i + 1) * step * 0.62,
          step * 0.86,
          (i + 1) * step * 0.62,
        ),
        stairs,
      );
    }
    final star = _star(
      Offset(base.dx + 4.6 * step, base.dy - 5 * step * 0.62 - step * 0.9),
      step * 0.55,
    );
    canvas.drawPath(star, Paint()..color = const Color(0xFFFFF4CF));
    canvas.restore();
  }

  Path _star(Offset c, double r) {
    final p = Path();
    for (var i = 0; i < 10; i++) {
      final rad = i.isEven ? r : r * 0.45;
      final a = -pi / 2 + i * pi / 5;
      final pt = Offset(c.dx + cos(a) * rad, c.dy + sin(a) * rad);
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    return p..close();
  }

  @override
  bool shouldRepaint(_) => false;
}
