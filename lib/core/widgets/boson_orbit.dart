import 'dart:math' as math;

import 'package:boson/core/theme/boson_colors.dart';
import 'package:flutter/material.dart';

/// A thin ring, with a particle travelling around it while something loads.
///
/// Set a [period] only while work is under way: the particle then circles
/// without stopping. Without one there is just the ring.
class BosonOrbit extends StatefulWidget {
  /// Creates an orbit [size] logical pixels across.
  const BosonOrbit({
    required this.size,
    this.child,
    this.angle = -50,
    this.period,
    this.particleSize,
    this.ringColor = BosonColors.outline,
    this.particleColor = BosonColors.secondary,
    this.dashed = false,
    super.key,
  });

  /// Marks the particle, so a test can follow it.
  static const particleKey = ValueKey<String>('boson-orbit-particle');

  /// Outer diameter of the ring.
  final double size;

  /// Sits still in the middle of the ring.
  final Widget? child;

  /// Where the particle starts, in degrees clockwise from three o'clock.
  final double angle;

  /// Time for one full turn. Null leaves the particle out.
  final Duration? period;

  /// Particle diameter. Defaults to a tenth of [size], and at least 10.
  final double? particleSize;

  /// Ring color.
  final Color ringColor;

  /// Particle color.
  final Color particleColor;

  /// Draws a broken ring. Used when something failed.
  final bool dashed;

  @override
  State<BosonOrbit> createState() => _BosonOrbitState();
}

class _BosonOrbitState extends State<BosonOrbit>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  @override
  void initState() {
    super.initState();
    _syncController();
  }

  @override
  void didUpdateWidget(BosonOrbit oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.period != widget.period) {
      _syncController();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void _syncController() {
    final period = widget.period;
    if (period == null) {
      _controller?.dispose();
      _controller = null;
      return;
    }
    // Like a progress spinner, the turn says that work is under way, so it
    // is kept when the system asks for fewer animations.
    final controller = _controller ??= AnimationController(
      vsync: this,
      animationBehavior: AnimationBehavior.preserve,
    );
    controller
      ..duration = period
      ..repeat();
  }

  @override
  Widget build(BuildContext context) {
    final particle =
        widget.particleSize ?? math.max<double>(10, widget.size * 0.1);
    final rest = widget.angle / 360;
    final turns = _controller?.drive(Tween(begin: rest, end: rest + 1));
    return SizedBox.square(
      dimension: widget.size,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _RingPainter(
                color: widget.ringColor,
                dashed: widget.dashed,
              ),
            ),
          ),
          ?widget.child,
          if (turns != null)
            Positioned.fill(
              child: RotationTransition(
                turns: turns,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Transform.translate(
                    offset: Offset(particle / 2 - _ringWidth / 2, 0),
                    child: DecoratedBox(
                      key: BosonOrbit.particleKey,
                      decoration: BoxDecoration(
                        color: widget.particleColor,
                        shape: BoxShape.circle,
                      ),
                      child: SizedBox.square(dimension: particle),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

const _ringWidth = 1.5;

class _RingPainter extends CustomPainter {
  const _RingPainter({required this.color, required this.dashed});

  final Color color;
  final bool dashed;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _ringWidth
      ..color = color;
    final radius = (size.shortestSide - _ringWidth) / 2;
    final center = size.center(Offset.zero);
    if (!dashed) {
      canvas.drawCircle(center, radius, paint);
      return;
    }
    final bounds = Rect.fromCircle(center: center, radius: radius);
    final count = math.max(8, (2 * math.pi * radius / 9).round());
    final step = 2 * math.pi / count;
    for (var index = 0; index < count; index++) {
      canvas.drawArc(bounds, index * step, step * 0.55, false, paint);
    }
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.dashed != dashed;
  }
}
