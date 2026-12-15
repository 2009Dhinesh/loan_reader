import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import 'badges.dart';

/// Renders an AI result mode banner with a transparent limitation note.
class AiModeNote extends StatelessWidget {
  const AiModeNote({
    super.key,
    required this.mode,
    required this.text,
    this.isDemo,
  });

  final String mode;
  final String text;
  final bool? isDemo;

  @override
  Widget build(BuildContext context) {
    final demo = isDemo ?? (mode.contains('demo') || mode.contains('heuristic'));
    final color = demo ? AppColors.warning : AppColors.info;
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(demo ? Icons.science_rounded : Icons.info_outline_rounded, size: 16, color: color),
              const SizedBox(width: 7),
              Text(
                demo ? 'DEMO / HEURISTIC MODE' : 'AI DECISION SUPPORT',
                style: TextStyle(
                  color: color,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.7,
                ),
              ),
              const Spacer(),
              DemoBadge(
                label: demo ? 'DEMO' : 'SUPPORT',
                color: color,
              ),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            text,
            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.45),
          ),
        ],
      ),
    );
  }
}

/// Compact inline disclaimer used on results that are advisory only.
class AdvisoryText extends StatelessWidget {
  const AdvisoryText({super.key, required this.text, this.color = AppColors.textMuted});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.gavel_rounded, size: 13, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: TextStyle(fontSize: 11, color: color, height: 1.45, fontStyle: FontStyle.italic),
          ),
        ),
      ],
    );
  }
}
