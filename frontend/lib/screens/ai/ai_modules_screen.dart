import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/claim.dart';
import '../../providers/app_session.dart';
import '../../services/api_exception.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../utils/navigation.dart';
import '../../utils/snackbar.dart';
import '../../widgets/ai_notes.dart';
import '../../widgets/badges.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/layout.dart';
import '../../widgets/premium_scaffold.dart';
import '../claims/claim_picker_screen.dart';
import '../claims/document_verification_screen.dart';
import 'damage_detection_screen.dart';
import 'evidence_gap_screen.dart';
import 'fraud_risk_screen.dart';
import 'policy_validation_screen.dart';
import 'repair_estimate_screen.dart';

/// Hub that lets the user run every claim-scoped AI module on one claim.
class AiModulesScreen extends StatefulWidget {
  const AiModulesScreen({super.key});

  @override
  State<AiModulesScreen> createState() => _AiModulesScreenState();
}

class _AiModulesScreenState extends State<AiModulesScreen> {
  Claim? _claim;
  bool _runningPipeline = false;

  Future<Claim?> _ensureClaim() async {
    if (_claim != null) return _claim;
    final picked = await pickClaim(context, title: 'Choose a claim');
    if (picked != null && mounted) setState(() => _claim = picked);
    return picked;
  }

  Future<void> _open(Widget Function(Claim claim) builder) async {
    final claim = await _ensureClaim();
    if (claim == null || !mounted) return;
    await pushScreenAsync(context, builder(claim));
    if (!mounted) return;
    try {
      final refreshed = await context.read<AppSession>().api.claim(claim.id);
      if (mounted) setState(() => _claim = refreshed);
    } catch (_) {}
  }

  Future<void> _runPipeline() async {
    final claim = await _ensureClaim();
    if (claim == null || !mounted) return;
    setState(() => _runningPipeline = true);
    try {
      final result = await context.read<AppSession>().api.runPipeline(claim.id);
      if (!mounted) return;
      setState(() => _claim = result.claim);
      showAppSnack(
        context,
        'Pipeline complete: policy, evidence, fraud and repair analysis saved.',
        isSuccess: true,
      );
    } on ApiException catch (error) {
      if (mounted) showAppSnack(context, error.message, isError: true);
    } catch (_) {
      if (mounted) showAppSnack(context, 'Could not run the AI pipeline.', isError: true);
    } finally {
      if (mounted) setState(() => _runningPipeline = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final claim = _claim;
    return PremiumScaffold(
      title: 'AI Modules',
      subtitle: 'Decision support for a selected claim',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 34),
        children: [
          GlassCard(
            gradient: LinearGradient(
              colors: [
                AppColors.electric.withValues(alpha: 0.2),
                AppColors.purple.withValues(alpha: 0.08),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        gradient: AppColors.premiumGradient,
                      ),
                      child: const Icon(Icons.psychology_alt_rounded, color: Colors.white, size: 21),
                    ),
                    const SizedBox(width: 11),
                    const Expanded(
                      child: Text(
                        'Claim context',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
                      ),
                    ),
                    if (claim != null)
                      IconButton(
                        tooltip: 'Change claim',
                        onPressed: () async {
                          final picked = await pickClaim(context, title: 'Choose a claim');
                          if (picked != null && mounted) setState(() => _claim = picked);
                        },
                        icon: const Icon(Icons.swap_horiz_rounded, size: 21, color: AppColors.cyan),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                if (claim == null) ...[
                  const Text(
                    'Select a claim once and every module below runs against it. '
                    'Results are saved to the claim timeline.',
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.5),
                  ),
                  const SizedBox(height: 14),
                  GradientButton(
                    label: 'Select a claim',
                    icon: Icons.folder_open_rounded,
                    height: 48,
                    onPressed: () async {
                      final picked = await pickClaim(context, title: 'Choose a claim');
                      if (picked != null && mounted) setState(() => _claim = picked);
                    },
                  ),
                ] else ...[
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              claim.claimReference,
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${claim.vehicleTitle} · ${claim.vehicleRegistration}',
                              style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      StatusChip(status: claim.status, label: claim.statusLabel, compact: true),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: [
                      InfoPill(
                        text: '${claim.documentCount} document(s)',
                        icon: Icons.description_rounded,
                        compact: true,
                      ),
                      InfoPill(
                        text: claim.evidenceCompleteness == null
                            ? 'Evidence not checked'
                            : 'Evidence ${claim.evidenceCompleteness!.toStringAsFixed(0)}%',
                        icon: Icons.fact_check_rounded,
                        color: AppColors.mint,
                        compact: true,
                      ),
                      InfoPill(
                        text: claim.riskLevel == null
                            ? 'Risk not scored'
                            : '${AppFormat.labelize(claim.riskLevel)} risk',
                        icon: Icons.shield_moon_rounded,
                        color: AppColors.riskColor(claim.riskLevel),
                        compact: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  GradientButton(
                    label: 'Run full AI pipeline',
                    icon: Icons.bolt_rounded,
                    loading: _runningPipeline,
                    height: 48,
                    onPressed: _runningPipeline ? null : _runPipeline,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 22),
          const SectionHeader(
            title: 'Available modules',
            subtitle: 'Each output is advisory and human-reviewable',
          ),
          _ModuleTile(
            icon: Icons.policy_rounded,
            color: AppColors.electric,
            title: 'Policy validation',
            detail: 'Coverage, validity and deductible checks against the claim date.',
            onTap: () => _open(
              (claim) => PolicyValidationScreen(
                claim: claim,
                initial: claim.policyValidation,
              ),
            ),
          ),
          _ModuleTile(
            icon: Icons.document_scanner_rounded,
            color: AppColors.cyan,
            title: 'Document OCR & verification',
            detail: 'Tesseract OCR, field extraction and readability review.',
            onTap: () => _open((claim) => DocumentVerificationScreen(claim: claim)),
          ),
          _ModuleTile(
            icon: Icons.broken_image_rounded,
            color: AppColors.pink,
            title: 'Damage detection',
            detail: 'Vision model or clearly labelled heuristic demo on damage photos.',
            onTap: () => _open((claim) => DamageDetectionScreen(claim: claim)),
          ),
          _ModuleTile(
            icon: Icons.fact_check_rounded,
            color: AppColors.mint,
            title: 'Evidence gap analysis',
            detail: 'Completeness score and the documents still missing.',
            onTap: () => _open(
              (claim) => EvidenceGapScreen(claim: claim, initial: claim.latestEvidence),
            ),
          ),
          _ModuleTile(
            icon: Icons.shield_moon_rounded,
            color: AppColors.warning,
            title: 'Fraud risk review',
            detail: 'Explainable indicators that flag a claim for human review only.',
            onTap: () => _open(
              (claim) => FraudRiskScreen(claim: claim, initial: claim.latestFraud),
            ),
          ),
          _ModuleTile(
            icon: Icons.payments_rounded,
            color: AppColors.purple,
            title: 'Repair estimate',
            detail: 'Indicative parts, labour and tax based on detected damage.',
            onTap: () => _open((claim) => RepairEstimateScreen(claim: claim)),
          ),
          const SizedBox(height: 10),
          const AdvisoryText(
            text:
                'AI modules provide decision support only. A human surveyor confirms damage, coverage and settlement. Demo/heuristic modes are labelled in every result.',
          ),
        ],
      ),
    );
  }
}

class _ModuleTile extends StatelessWidget {
  const _ModuleTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.detail,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        padding: const EdgeInsets.all(14),
        onTap: onTap,
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: color.withValues(alpha: 0.13),
                border: Border.all(color: color.withValues(alpha: 0.28)),
              ),
              child: Icon(icon, size: 20, color: color),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 3),
                  Text(
                    detail,
                    style: const TextStyle(fontSize: 11, color: AppColors.textMuted, height: 1.4),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.chevron_right_rounded, size: 19, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }
}
