import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// Premium ultra-light backdrop: a pastel gradient with slowly drifting
/// translucent light pools and an optional fine dot texture.
class AnimatedBackground extends StatefulWidget {
  const AnimatedBackground({
    super.key,
    required this.child,
    this.showGrid = true,
    this.animate = true,
  });

  final Widget child;
  final bool showGrid;
  final bool animate;

  @override
  State<AnimatedBackground> createState() => _AnimatedBackgroundState();
}

class _AnimatedBackgroundState extends State<AnimatedBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 26),
    );
    if (widget.animate) _controller.repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: AppColors.backgroundGradient),
      child: Stack(
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  return CustomPaint(
                    painter: _PastelPainter(t: _controller.value * 2 * math.pi),
                  );
                },
              ),
            ),
          ),
          if (widget.showGrid)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _DotPainter(
                    color: AppColors.primary.withValues(alpha: 0.045),
                  ),
                ),
              ),
            ),
          Positioned.fill(child: widget.child),
        ],
      ),
    );
  }
}

class _PastelPainter extends CustomPainter {
  _PastelPainter({required this.t});

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final blobs = <_Blob>[
      _Blob(
        color: AppColors.primary.withValues(alpha: 0.20),
        center: Offset(
          size.width * (0.08 + 0.05 * math.sin(t * 0.6)),
          size.height * (0.10 + 0.04 * math.cos(t * 0.5)),
        ),
        radius: size.width * 0.62,
      ),
      _Blob(
        color: AppColors.lavender.withValues(alpha: 0.28),
        center: Offset(
          size.width * (0.92 + 0.04 * math.cos(t * 0.45)),
          size.height * (0.22 + 0.05 * math.sin(t * 0.55)),
        ),
        radius: size.width * 0.58,
      ),
      _Blob(
        color: AppColors.cyan.withValues(alpha: 0.18),
        center: Offset(
          size.width * (0.72 + 0.06 * math.sin(t * 0.4 + 1.2)),
          size.height * (0.78 + 0.04 * math.cos(t * 0.6)),
        ),
        radius: size.width * 0.7,
      ),
      _Blob(
        color: AppColors.mint.withValues(alpha: 0.15),
        center: Offset(
          size.width * (0.18 + 0.05 * math.cos(t * 0.5 + 0.8)),
          size.height * (0.92 + 0.03 * math.sin(t * 0.4)),
        ),
        radius: size.width * 0.55,
      ),
      _Blob(
        color: AppColors.pink.withValues(alpha: 0.12),
        center: Offset(
          size.width * (0.45 + 0.08 * math.cos(t * 0.3 + 2.1)),
          size.height * (0.45 + 0.06 * math.sin(t * 0.35)),
        ),
        radius: size.width * 0.48,
      ),
    ];

    for (final blob in blobs) {
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [blob.color, blob.color.withValues(alpha: 0)],
          stops: const [0.0, 1.0],
        ).createShader(
          Rect.fromCircle(center: blob.center, radius: blob.radius),
        );
      canvas.drawCircle(blob.center, blob.radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _PastelPainter oldDelegate) => oldDelegate.t != t;
}

class _Blob {
  _Blob({required this.color, required this.center, required this.radius});

  final Color color;
  final Offset center;
  final double radius;
}

/// Very light dotted texture — replaces the old technical grid so the surface
/// still has depth without looking dark or busy.
class _DotPainter extends CustomPainter {
  _DotPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    const step = 34.0;
    for (double x = 12; x < size.width; x += step) {
      for (double y = 12; y < size.height; y += step) {
        canvas.drawCircle(Offset(x, y), 1.15, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DotPainter oldDelegate) => oldDelegate.color != color;
}
