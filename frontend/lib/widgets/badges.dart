import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../utils/formatters.dart';

class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status, this.label, this.compact = false});

  final String status;
  final String? label;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final color = AppColors.statusColor(status);
    return _Pill(
      color: color,
      background: AppColors.statusSoft(status),
      icon: _iconFor(status),
      text: label ?? AppFormat.labelize(status),
      compact: compact,
    );
  }

  static IconData _iconFor(String status) {
    switch (status) {
      case 'approved':
        return Icons.verified_rounded;
      case 'rejected':
        return Icons.cancel_rounded;
      case 'under_review':
        return Icons.manage_search_rounded;
      case 'evidence_verification':
        return Icons.fact_check_rounded;
      case 'ai_assessment':
        return Icons.auto_awesome_rounded;
      case 'documents_verification':
        return Icons.document_scanner_rounded;
      case 'submitted':
        return Icons.upload_file_rounded;
      default:
        return Icons.circle;
    }
  }
}

class RiskChip extends StatelessWidget {
  const RiskChip({super.key, required this.level, this.score, this.compact = false});

  final String? level;
  final double? score;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final color = AppColors.riskColor(level);
    final text = level == null || level!.isEmpty
        ? 'No risk flag'
        : '${AppFormat.labelize(level)} risk${score != null ? ' · ${score!.toStringAsFixed(0)}' : ''}';
    return _Pill(
      color: color,
      icon: level == 'high'
          ? Icons.gpp_maybe_rounded
          : level == 'medium'
              ? Icons.shield_moon_rounded
              : Icons.verified_user_rounded,
      text: text,
      compact: compact,
    );
  }
}

class SeverityChip extends StatelessWidget {
  const SeverityChip({super.key, required this.severity, this.compact = false});

  final String severity;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final color = switch (severity) {
      'severe' => AppColors.danger,
      'moderate' => AppColors.warning,
      'minor' => AppColors.info,
      'none' => AppColors.success,
      _ => AppColors.textMuted,
    };
    return _Pill(
      color: color,
      icon: Icons.warning_amber_rounded,
      text: AppFormat.labelize(severity),
      compact: compact,
    );
  }
}

class DemoBadge extends StatelessWidget {
  const DemoBadge({super.key, this.label = 'DEMO MODE', this.color = AppColors.warning});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: color.withValues(alpha: 0.30)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.science_rounded, size: 13, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: Color.lerp(color, AppColors.textPrimary, 0.25),
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.7,
            ),
          ),
        ],
      ),
    );
  }
}

class CountBadge extends StatelessWidget {
  const CountBadge({super.key, required this.count, this.color = AppColors.danger});

  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return const SizedBox.shrink();
    return Container(
      constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
      padding: const EdgeInsets.symmetric(horizontal: 5),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white, width: 1.4),
      ),
      child: Center(
        child: Text(
          count > 99 ? '99+' : '$count',
          style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

class InfoPill extends StatelessWidget {
  const InfoPill({
    super.key,
    required this.text,
    this.icon,
    this.color = AppColors.primary,
    this.compact = false,
  });

  final String text;
  final IconData? icon;
  final Color color;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return _Pill(color: color, icon: icon, text: text, compact: compact);
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.color,
    required this.text,
    this.background,
    this.icon,
    this.compact = false,
  });

  final Color color;
  final Color? background;
  final String text;
  final IconData? icon;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final foreground = Color.lerp(color, AppColors.textPrimary, 0.28)!;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 11, vertical: compact ? 4 : 6),
      decoration: BoxDecoration(
        color: background ?? color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: color.withValues(alpha: 0.26)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: compact ? 12 : 14, color: foreground),
            const SizedBox(width: 5),
          ],
          Text(
            text,
            style: TextStyle(
              color: foreground,
              fontSize: compact ? 10.5 : 11.5,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.05,
            ),
          ),
        ],
      ),
    );
  }
}
