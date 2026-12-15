import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../utils/formatters.dart';

/// Horizontal labelled confidence bar.
class ConfidenceBar extends StatelessWidget {
  const ConfidenceBar({
    super.key,
    required this.value,
    this.label = 'Confidence',
    this.showPercent = true,
    this.height = 8,
  });

  final double value;
  final String label;
  final bool showPercent;
  final double height;

  @override
  Widget build(BuildContext context) {
    final color = AppColors.confidenceColor(value);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.w600),
            ),
            if (showPercent)
              Text(
                AppFormat.confidence(value),
                style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w800),
              ),
          ],
        ),
        const SizedBox(height: 7),
        ClipRRect(
          borderRadius: BorderRadius.circular(height),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: value.clamp(0, 1)),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutCubic,
            builder: (context, animated, _) => LinearProgressIndicator(
              value: animated,
              minHeight: height,
              backgroundColor: AppColors.outlineSoft,
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
        ),
      ],
    );
  }
}

/// Renders class score probabilities as bars.
class ScoreBars extends StatelessWidget {
  const ScoreBars({super.key, required this.entries, this.maxItems = 5});

  final List<MapEntry<String, double>> entries;
  final int maxItems;

  @override
  Widget build(BuildContext context) {
    final items = entries.take(maxItems).toList();
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(
      children: [
        for (final entry in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                SizedBox(
                  width: 108,
                  child: Text(
                    AppFormat.labelize(entry.key),
                    style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Expanded(child: ConfidenceBar(value: entry.value, label: '', height: 6, showPercent: false)),
                const SizedBox(width: 10),
                SizedBox(
                  width: 40,
                  child: Text(
                    AppFormat.confidence(entry.value),
                    textAlign: TextAlign.right,
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Horizontal risk gauge with a coloured marker.
class RiskMeter extends StatelessWidget {
  const RiskMeter({super.key, required this.score, required this.level});

  final double score;
  final String level;

  @override
  Widget build(BuildContext context) {
    final color = AppColors.riskColor(level);
    final position = (score.clamp(0, 100)) / 100;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Human-review risk score', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            Text(
              '${score.toStringAsFixed(0)}/100 · ${AppFormat.labelize(level)}',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: color),
            ),
          ],
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            return SizedBox(
              height: 18,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Align(
                    alignment: Alignment.center,
                    child: Container(
                      height: 9,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        gradient: const LinearGradient(
                          colors: [AppColors.success, AppColors.warning, AppColors.danger],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: (width - 16) * position,
                    top: 0,
                    child: Container(
                      width: 16,
                      height: 18,
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(color: Colors.white, width: 2),
                        boxShadow: [BoxShadow(color: color.withValues(alpha: 0.6), blurRadius: 8)],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: const [
            Text('Low', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
            Text('Medium', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
            Text('High', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
          ],
        ),
      ],
    );
  }
}

/// Animated circular progress indicator with gradient stroke.
class ProgressRing extends StatelessWidget {
  const ProgressRing({
    super.key,
    required this.value,
    this.size = 84,
    this.strokeWidth = 9,
    this.label,
    this.sublabel,
    this.color = AppColors.primary,
  });

  final double value; // 0..1
  final double size;
  final double strokeWidth;
  final String? label;
  final String? sublabel;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.clamp(0, 1)),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (context, animated, _) {
          return CustomPaint(
            painter: _RingPainter(progress: animated, color: color, strokeWidth: strokeWidth),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label ?? '${(animated * 100).toStringAsFixed(0)}%',
                    style: TextStyle(
                      fontSize: size * 0.24,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  if (sublabel != null)
                    Text(
                      sublabel!,
                      style: const TextStyle(fontSize: 9, color: AppColors.textMuted, letterSpacing: 0.5),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.progress, required this.color, required this.strokeWidth});

  final double progress;
  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..color = AppColors.outlineSoft;
    canvas.drawCircle(center, radius, track);

    final rect = Rect.fromCircle(center: center, radius: radius);
    final gradient = SweepGradient(
      startAngle: -math.pi / 2,
      endAngle: 3 * math.pi / 2,
      colors: [color.withValues(alpha: 0.4), color, AppColors.purple],
    ).createShader(rect);

    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..shader = gradient;
    canvas.drawArc(rect, -math.pi / 2, 2 * math.pi * progress, false, arc);
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}
