import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/claim.dart';
import '../../providers/app_session.dart';
import '../../services/api_exception.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../widgets/ai_notes.dart';
import '../../widgets/badges.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/indicators.dart';
import '../../widgets/layout.dart';
import '../../widgets/premium_scaffold.dart';

class FraudRiskScreen extends StatefulWidget {
  const FraudRiskScreen({super.key, required this.claim, this.initial});

  final Claim claim;
  final FraudAssessment? initial;

  @override
  State<FraudRiskScreen> createState() => _FraudRiskScreenState();
}

class _FraudRiskScreenState extends State<FraudRiskScreen> {
  FraudAssessment? _assessment;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _assessment = widget.initial ?? widget.claim.latestFraud;
    _run();
  }

  Future<void> _run() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await context.read<AppSession>().api.fraudCheck(widget.claim.id);
      if (mounted) setState(() => _assessment = result);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Risk assessment failed. Please try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final assessment = _assessment;
    return PremiumScaffold(
      title: 'Fraud Risk Analysis',
      subtitle: widget.claim.claimReference,
      actions: [
        IconButton(
          onPressed: _loading ? null : _run,
          icon: const Icon(Icons.refresh_rounded),
          tooltip: 'Re-run',
        ),
      ],
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 30),
        children: [
          const AiModeNote(
            mode: 'rule_based',
            text:
                'Explainable rules are combined with an IsolationForest baseline. A high score flags a claim for human review only. '
                'It is never proof of fraud and never automatically rejects a customer.',
            isDemo: false,
          ),
          if (_error != null) ...[
            const SizedBox(height: 14),
            InfoBanner(message: _error!, icon: Icons.error_outline_rounded, color: AppColors.danger),
          ],
          if (assessment == null && _loading) ...[
            const SizedBox(height: 60),
            const AppLoader(message: 'Scoring claim indicators…'),
          ] else if (assessment != null) ...[
            const SizedBox(height: 16),
            GlassCard(
              gradient: LinearGradient(
                colors: [
                  AppColors.riskColor(assessment.riskLevel).withValues(alpha: 0.2),
                  AppColors.purple.withValues(alpha: 0.05),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.riskColor(assessment.riskLevel).withValues(alpha: 0.16),
                        ),
                        child: Icon(
                          _riskIcon(assessment.riskLevel),
                          color: AppColors.riskColor(assessment.riskLevel),
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${AppFormat.labelize(assessment.riskLevel)} risk',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                                color: AppColors.riskColor(assessment.riskLevel),
                              ),
                            ),
                            Text(
                              'Model: ${assessment.modelName ?? 'rules engine'}',
                              style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                            ),
                          ],
                        ),
                      ),
                      InfoPill(
                        text: assessment.mode,
                        icon: Icons.memory_rounded,
                        color: AppColors.cyan,
                        compact: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  RiskMeter(score: assessment.riskScore, level: assessment.riskLevel),
                ],
              ),
            ),
            const SizedBox(height: 18),
            const SectionHeader(title: 'Risk indicators', subtitle: 'Each rule that contributed'),
            if (assessment.indicators.isEmpty)
              GlassCard(
                child: Row(
                  children: const [
                    Icon(Icons.verified_user_rounded, color: AppColors.success, size: 20),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'No risk indicators were triggered for this claim.',
                        style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                      ),
                    ),
                  ],
                ),
              )
            else
              ...assessment.indicators.map((indicator) => _IndicatorTile(indicator: indicator)),
            if (assessment.features.isNotEmpty) ...[
              const SizedBox(height: 18),
              const SectionHeader(title: 'Signals used', subtitle: 'Transparent feature values'),
              GlassCard(
                child: Column(
                  children: assessment.features.entries
                      .map(
                        (entry) => KvRow(
                          label: AppFormat.labelize(entry.key),
                          value: entry.value?.toString() ?? '—',
                        ),
                      )
                      .toList(),
                ),
              ),
            ],
            const SizedBox(height: 18),
            InfoBanner(
              message: assessment.recommendation.isNotEmpty
                  ? assessment.recommendation
                  : 'Flag for manual review by a claims officer. This is not proof of fraud.',
              title: 'What happens next',
              icon: Icons.gavel_rounded,
              color: AppColors.warning,
            ),
            if (assessment.disclaimer != null) ...[
              const SizedBox(height: 10),
              AdvisoryText(text: assessment.disclaimer!),
            ],
          ],
          const SizedBox(height: 18),
          GradientButton(
            label: 'Re-run Risk Assessment',
            icon: Icons.shield_moon_rounded,
            loading: _loading,
            onPressed: _run,
          ),
        ],
      ),
    );
  }

  IconData _riskIcon(String level) {
    switch (level) {
      case 'high':
        return Icons.gpp_maybe_rounded;
      case 'medium':
        return Icons.shield_moon_rounded;
      default:
        return Icons.verified_user_rounded;
    }
  }
}

class _IndicatorTile extends StatelessWidget {
  const _IndicatorTile({required this.indicator});

  final FraudIndicator indicator;

  @override
  Widget build(BuildContext context) {
    final color = switch (indicator.severity) {
      'high' => AppColors.danger,
      'medium' => AppColors.warning,
      'low' => AppColors.info,
      _ => AppColors.textMuted,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GlassCard(
        padding: const EdgeInsets.all(13),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.flag_rounded, color: color, size: 19),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          indicator.label,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                      ),
                      if (indicator.points > 0)
                        InfoPill(text: '+${indicator.points}', color: color, compact: true),
                    ],
                  ),
                  if (indicator.detail.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      indicator.detail,
                      style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted, height: 1.4),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
