import 'package:material_ui/material_ui.dart';

import '../models/claim.dart';
import '../theme/app_colors.dart';
import '../utils/formatters.dart';
import 'badges.dart';
import 'glass_card.dart';

class ClaimCard extends StatelessWidget {
  const ClaimCard({super.key, required this.claim, this.onTap, this.compact = false});

  final Claim claim;
  final VoidCallback? onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final statusColor = AppColors.statusColor(claim.status);
    return GlassCard(
      onTap: onTap,
      padding: EdgeInsets.all(compact ? 16 : 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(13),
                  gradient: LinearGradient(
                    colors: [
                      statusColor.withValues(alpha: 0.18),
                      statusColor.withValues(alpha: 0.06),
                    ],
                  ),
                  border: Border.all(color: statusColor.withValues(alpha: 0.22)),
                ),
                child: Icon(_vehicleIcon(claim.vehicleType), color: statusColor, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      claim.claimReference,
                      style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${claim.vehicleTitle} · ${claim.vehicleRegistration}',
                      style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              StatusChip(status: claim.status, label: claim.statusLabel, compact: true),
              if (claim.riskLevel != null) RiskChip(level: claim.riskLevel, compact: true),
              if (claim.estimatedRepairCost != null)
                InfoPill(
                  text: AppFormat.currency(claim.estimatedRepairCost),
                  icon: Icons.payments_outlined,
                  color: AppColors.mint,
                  compact: true,
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: (claim.progressPercent / 100).clamp(0, 1),
                    minHeight: 6,
                    backgroundColor: AppColors.outlineSoft,
                    valueColor: AlwaysStoppedAnimation(statusColor),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '${claim.progressPercent}%',
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: statusColor),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(Icons.calendar_today_rounded, size: 12, color: AppColors.textMuted),
              const SizedBox(width: 5),
              Text(
                AppFormat.date(claim.accidentDate),
                style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
              ),
              const SizedBox(width: 14),
              Icon(Icons.description_outlined, size: 12, color: AppColors.textMuted),
              const SizedBox(width: 5),
              Text(
                '${claim.documentCount} docs',
                style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
              ),
              if (claim.evidenceCompleteness != null) ...[
                const SizedBox(width: 14),
                Icon(Icons.fact_check_outlined, size: 12, color: AppColors.textMuted),
                const SizedBox(width: 5),
                Text(
                  '${claim.evidenceCompleteness!.toStringAsFixed(0)}% evidence',
                  style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  static IconData _vehicleIcon(String type) {
    switch (type) {
      case 'suv':
        return Icons.directions_car_filled_rounded;
      case 'bike':
        return Icons.two_wheeler_rounded;
      case 'truck':
        return Icons.local_shipping_rounded;
      case 'van':
        return Icons.airport_shuttle_rounded;
      default:
        return Icons.directions_car_rounded;
    }
  }
}
