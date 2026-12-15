import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/claim.dart';
import '../../providers/app_session.dart';
import '../../services/api_exception.dart';
import '../../services/api_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../utils/navigation.dart';
import '../../utils/snackbar.dart';
import '../../widgets/ai_notes.dart';
import '../../widgets/badges.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/indicators.dart';
import '../../widgets/layout.dart';
import '../../widgets/premium_scaffold.dart';
import '../ai/damage_detection_screen.dart';
import '../ai/evidence_gap_screen.dart';
import '../ai/fraud_risk_screen.dart';
import '../ai/policy_validation_screen.dart';
import '../ai/repair_estimate_screen.dart';
import 'claim_timeline_screen.dart';
import 'document_verification_screen.dart';

class ClaimDetailScreen extends StatefulWidget {
  const ClaimDetailScreen({super.key, required this.claimId, this.initial});

  final int claimId;
  final Claim? initial;

  @override
  State<ClaimDetailScreen> createState() => _ClaimDetailScreenState();
}

class _ClaimDetailScreenState extends State<ClaimDetailScreen> {
  Claim? _claim;
  bool _loading = false;
  String? _error;
  bool _pipelineRunning = false;
  PipelineResult? _pipelineResult;

  @override
  void initState() {
    super.initState();
    _claim = widget.initial;
    _load();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => _loading = _claim == null);
    try {
      final claim = await context.read<AppSession>().api.claim(widget.claimId);
      if (!mounted) return;
      setState(() {
        _claim = claim;
        _error = null;
        _loading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load this claim.';
        _loading = false;
      });
    }
  }

  Future<void> _runPipeline() async {
    final claim = _claim;
    if (claim == null) return;
    setState(() => _pipelineRunning = true);
    try {
      final result = await context.read<AppSession>().api.runPipeline(claim.id);
      if (!mounted) return;
      setState(() {
        _claim = result.claim;
        _pipelineResult = result;
      });
      showAppSnack(context, 'Full AI pipeline complete.', isSuccess: true);
    } on ApiException catch (error) {
      if (mounted) showAppSnack(context, error.message, isError: true);
    } catch (_) {
      if (mounted) showAppSnack(context, 'AI pipeline failed. Please try again.', isError: true);
    } finally {
      if (mounted) setState(() => _pipelineRunning = false);
    }
  }

  Future<void> _open(Widget screen) async {
    await pushScreenAsync(context, screen);
    if (mounted) _load(silent: true);
  }

  Future<void> _demoDecision(String decision) async {
    final claim = _claim;
    if (claim == null) return;
    final confirmed = await confirmAction(
      context,
      title: decision == 'approved' ? 'Simulate approval' : 'Simulate rejection',
      message:
          'This records a DEMO officer decision on ${claim.claimReference}. It does not represent a real insurance decision. Continue?',
      confirmLabel: 'Record demo',
      isDestructive: decision == 'rejected',
    );
    if (!confirmed || !mounted) return;
    try {
      final updated = await context.read<AppSession>().api.demoDecision(claim.id, decision);
      if (!mounted) return;
      setState(() => _claim = updated);
      showAppSnack(context, 'Demo decision recorded.', isSuccess: true);
    } on ApiException catch (error) {
      if (mounted) showAppSnack(context, error.message, isError: true);
    }
  }

  Future<void> _withdraw() async {
    final claim = _claim;
    if (claim == null) return;
    final confirmed = await confirmAction(
      context,
      title: 'Withdraw claim',
      message: 'Withdraw ${claim.claimReference}? This cannot be undone.',
      confirmLabel: 'Withdraw',
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      await context.read<AppSession>().api.deleteClaim(claim.id);
      if (!mounted) return;
      showAppSnack(context, 'Claim withdrawn.', isSuccess: true);
      Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (mounted) showAppSnack(context, error.message, isError: true);
    }
  }

  void _copyReference() {
    final claim = _claim;
    if (claim == null) return;
    Clipboard.setData(ClipboardData(text: claim.claimReference));
    showAppSnack(context, 'Claim reference copied.', isSuccess: true);
  }

  @override
  Widget build(BuildContext context) {
    final claim = _claim;
    return PremiumScaffold(
      title: 'Claim Details',
      subtitle: claim?.claimReference ?? 'Loading…',
      actions: [
        IconButton(
          tooltip: 'Copy reference',
          onPressed: claim == null ? null : _copyReference,
          icon: const Icon(Icons.copy_rounded, size: 20),
        ),
        IconButton(
          tooltip: 'Refresh',
          onPressed: () => _load(),
          icon: const Icon(Icons.refresh_rounded, size: 21),
        ),
      ],
      body: RefreshIndicator(
        onRefresh: _load,
        child: _buildBody(claim),
      ),
    );
  }

  Widget _buildBody(Claim? claim) {
    if (claim == null && _loading) {
      return const AppLoader(message: 'Loading claim details…');
    }
    if (claim == null) {
      return ErrorView(
        message: _error ?? 'Claim not found.',
        onRetry: () => _load(),
      );
    }
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 34),
      children: [
        _StatusHero(claim: claim),
        if (_error != null) ...[
          const SizedBox(height: 12),
          InfoBanner(message: _error!, icon: Icons.wifi_off_rounded, color: AppColors.warning),
        ],
        const SizedBox(height: 20),
        const SectionHeader(
          title: 'AI actions',
          subtitle: 'Run any module or the complete pipeline',
        ),
        _ActionGrid(
          claim: claim,
          pipelineRunning: _pipelineRunning,
          onDocuments: () => _open(DocumentVerificationScreen(claim: claim)),
          onDamage: () => _open(DamageDetectionScreen(claim: claim)),
          onEvidence: () => _open(EvidenceGapScreen(claim: claim)),
          onFraud: () => _open(FraudRiskScreen(claim: claim)),
          onPolicy: () => _open(PolicyValidationScreen(claim: claim)),
          onRepair: () => _open(RepairEstimateScreen(claim: claim)),
          onTimeline: () => _open(ClaimTimelineScreen(claim: claim)),
          onPipeline: _pipelineRunning ? null : _runPipeline,
        ),
        const SizedBox(height: 16),
        GradientButton(
          label: _pipelineRunning ? 'Running full AI pipeline…' : 'Run Full AI Pipeline',
          icon: Icons.bolt_rounded,
          loading: _pipelineRunning,
          onPressed: _runPipeline,
        ),
        const SizedBox(height: 8),
        const AdvisoryText(
          text:
              'The pipeline validates policy, evidence, fraud risk and repair cost. All outputs are advisory and reviewed by a human officer.',
        ),
        if (_pipelineResult != null) ...[
          const SizedBox(height: 16),
          _PipelineSummary(result: _pipelineResult!),
        ],
        const SizedBox(height: 22),
        const SectionHeader(title: 'AI results', subtitle: 'Latest assessment for this claim'),
        _ResultsPanel(claim: claim),
        const SizedBox(height: 22),
        const SectionHeader(title: 'Claim information'),
        _OverviewCard(claim: claim),
        if (claim.decisionNotes != null && claim.decisionNotes!.isNotEmpty) ...[
          const SizedBox(height: 16),
          InfoBanner(
            title: 'Decision notes',
            message: claim.decisionNotes!,
            icon: Icons.gavel_rounded,
            color: claim.isApproved
                ? AppColors.success
                : claim.isRejected
                    ? AppColors.danger
                    : AppColors.warning,
          ),
        ],
        const SizedBox(height: 22),
        const SectionHeader(title: 'Status timeline', subtitle: 'Track each processing stage'),
        _TimelinePreview(
          stages: claim.timeline,
          onViewAll: () => _open(ClaimTimelineScreen(claim: claim)),
        ),
        if (!claim.isDecided) ...[
          const SizedBox(height: 22),
          _DemoDecisionCard(onDecision: _demoDecision),
        ],
        if (claim.status == 'submitted') ...[
          const SizedBox(height: 16),
          GlassButton(
            label: 'Withdraw claim',
            icon: Icons.delete_outline_rounded,
            accent: AppColors.danger,
            onPressed: _withdraw,
          ),
        ],
      ],
    );
  }
}

class _StatusHero extends StatelessWidget {
  const _StatusHero({required this.claim});

  final Claim claim;

  @override
  Widget build(BuildContext context) {
    final statusColor = AppColors.statusColor(claim.status);
    return GlassCard(
      padding: const EdgeInsets.all(20),
      gradient: LinearGradient(
        colors: [
          statusColor.withValues(alpha: 0.22),
          AppColors.purple.withValues(alpha: 0.06),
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
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(15),
                  gradient: LinearGradient(
                    colors: [statusColor.withValues(alpha: 0.35), statusColor.withValues(alpha: 0.12)],
                  ),
                  border: Border.all(color: statusColor.withValues(alpha: 0.45)),
                ),
                child: Icon(_vehicleIcon(claim.vehicleType), color: statusColor, size: 25),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      claim.claimReference,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, letterSpacing: -0.3),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${claim.vehicleTitle} · ${claim.vehicleRegistration}',
                      style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              StatusChip(status: claim.status, label: claim.statusLabel),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (claim.riskLevel != null) RiskChip(level: claim.riskLevel, score: claim.riskScore, compact: true),
              InfoPill(
                text: AppFormat.date(claim.accidentDate),
                icon: Icons.calendar_today_rounded,
                compact: true,
              ),
              InfoPill(
                text: AppFormat.labelize(claim.accidentType),
                icon: Icons.report_gmailerrorred_rounded,
                color: AppColors.pink,
                compact: true,
              ),
              if (claim.estimatedRepairCost != null)
                InfoPill(
                  text: AppFormat.currency(claim.estimatedRepairCost),
                  icon: Icons.payments_rounded,
                  color: AppColors.mint,
                  compact: true,
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(7),
                  child: LinearProgressIndicator(
                    value: (claim.progressPercent / 100).clamp(0, 1),
                    minHeight: 8,
                    backgroundColor: AppColors.outlineSoft,
                    valueColor: AlwaysStoppedAnimation(statusColor),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '${claim.progressPercent}%',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: statusColor),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Submitted ${AppFormat.dateTime(claim.createdAt)}',
            style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted),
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

class _ActionGrid extends StatelessWidget {
  const _ActionGrid({
    required this.claim,
    required this.onDocuments,
    required this.onDamage,
    required this.onEvidence,
    required this.onFraud,
    required this.onPolicy,
    required this.onRepair,
    required this.onTimeline,
    required this.onPipeline,
    required this.pipelineRunning,
  });

  final Claim claim;
  final VoidCallback onDocuments;
  final VoidCallback onDamage;
  final VoidCallback onEvidence;
  final VoidCallback onFraud;
  final VoidCallback onPolicy;
  final VoidCallback onRepair;
  final VoidCallback onTimeline;
  final VoidCallback? onPipeline;
  final bool pipelineRunning;

  @override
  Widget build(BuildContext context) {
    final tiles = [
      _Action('Documents', Icons.document_scanner_rounded, AppColors.info, '${claim.documentCount} files', onDocuments),
      _Action(
        'Damage AI',
        Icons.broken_image_rounded,
        AppColors.pink,
        claim.latestDamage == null ? 'Not analysed' : claim.latestDamage!.categoryLabel,
        onDamage,
      ),
      _Action(
        'Evidence',
        Icons.fact_check_rounded,
        AppColors.purple,
        claim.evidenceCompleteness == null ? 'Not checked' : '${claim.evidenceCompleteness!.toStringAsFixed(0)}%',
        onEvidence,
      ),
      _Action(
        'Fraud risk',
        Icons.shield_moon_rounded,
        AppColors.danger,
        claim.riskLevel == null ? 'Not scored' : '${AppFormat.labelize(claim.riskLevel)} risk',
        onFraud,
      ),
      _Action(
        'Policy',
        Icons.policy_rounded,
        AppColors.mint,
        claim.policyValidation?.status == null ? 'Not validated' : AppFormat.labelize(claim.policyValidation!.status),
        onPolicy,
      ),
      _Action(
        'Repair cost',
        Icons.payments_rounded,
        AppColors.warning,
        claim.latestRepair == null ? 'No estimate' : AppFormat.compactCurrency(claim.latestRepair!.totalAmount),
        onRepair,
      ),
      _Action('Timeline', Icons.timeline_rounded, AppColors.cyan, '${claim.timeline.length} stages', onTimeline),
      _Action(
        'Full pipeline',
        pipelineRunning ? Icons.sync_rounded : Icons.bolt_rounded,
        AppColors.electric,
        pipelineRunning ? 'Running…' : 'All modules',
        onPipeline,
      ),
    ];
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: tiles.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.95,
      ),
      itemBuilder: (context, index) => tiles[index],
    );
  }
}

class _Action extends StatelessWidget {
  const _Action(this.label, this.icon, this.accent, this.detail, this.onTap);

  final String label;
  final IconData icon;
  final Color accent;
  final String detail;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: Colors.white.withValues(alpha: 0.56),
            border: Border.all(color: Colors.white.withValues(alpha: 0.9)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  color: accent.withValues(alpha: 0.16),
                ),
                child: Icon(icon, size: 18, color: accent),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      detail,
                      style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PipelineSummary extends StatelessWidget {
  const _PipelineSummary({required this.result});

  final PipelineResult result;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      borderColor: AppColors.success.withValues(alpha: 0.4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.check_circle_rounded, color: AppColors.success, size: 20),
              const SizedBox(width: 8),
              const Expanded(
                child: Text('Pipeline executed', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
              ),
              InfoPill(
                text: '${result.evidence.completeness.toStringAsFixed(0)}% evidence',
                color: AppColors.cyan,
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _Metric(
                  label: 'Policy',
                  value: AppFormat.labelize(result.policy.status),
                  color: result.policy.valid ? AppColors.success : AppColors.warning,
                ),
              ),
              Expanded(
                child: _Metric(
                  label: 'Fraud risk',
                  value: AppFormat.labelize(result.fraud.riskLevel),
                  color: AppColors.riskColor(result.fraud.riskLevel),
                ),
              ),
              Expanded(
                child: _Metric(
                  label: 'Repair',
                  value: result.repair == null ? '—' : AppFormat.compactCurrency(result.repair!.totalAmount),
                  color: AppColors.mint,
                ),
              ),
            ],
          ),
          if (result.disclaimer.isNotEmpty) ...[
            const SizedBox(height: 12),
            AdvisoryText(text: result.disclaimer),
          ],
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value, required this.color});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: color)),
        Text(label, style: const TextStyle(fontSize: 10, color: AppColors.textMuted)),
      ],
    );
  }
}

class _ResultsPanel extends StatelessWidget {
  const _ResultsPanel({required this.claim});

  final Claim claim;

  @override
  Widget build(BuildContext context) {
    final damage = claim.latestDamage;
    final evidence = claim.latestEvidence;
    final fraud = claim.latestFraud;
    final repair = claim.latestRepair;
    final policy = claim.policyValidation;

    if (damage == null && evidence == null && fraud == null && repair == null && policy == null) {
      return GlassCard(
        child: Row(
          children: [
            const Icon(Icons.auto_awesome_rounded, color: AppColors.textMuted, size: 24),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'No AI modules have run yet. Upload documents or tap an action above to start.',
                style: TextStyle(fontSize: 12.5, color: AppColors.textMuted, height: 1.45),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        if (damage != null)
          _ResultTile(
            icon: Icons.broken_image_rounded,
            accent: AppColors.pink,
            title: 'Damage: ${damage.categoryLabel}',
            subtitle: '${AppFormat.labelize(damage.severity)} severity · ${AppFormat.confidence(damage.confidence)} confidence',
            badge: DemoBadge(label: damage.isDemo ? 'DEMO' : 'MODEL', color: damage.isDemo ? AppColors.warning : AppColors.success),
          ),
        if (evidence != null)
          _ResultTile(
            icon: Icons.fact_check_rounded,
            accent: AppColors.purple,
            title: 'Evidence completeness',
            subtitle: evidence.missing.isEmpty
                ? 'All required evidence is present.'
                : 'Missing: ${evidence.missing.join(', ')}',
            trailing: ProgressRing(
              value: evidence.completeness / 100,
              size: 48,
              strokeWidth: 6,
              color: evidence.completeness >= 80
                  ? AppColors.success
                  : evidence.completeness >= 50
                      ? AppColors.warning
                      : AppColors.danger,
            ),
          ),
        if (fraud != null)
          _ResultTile(
            icon: Icons.shield_moon_rounded,
            accent: AppColors.riskColor(fraud.riskLevel),
            title: '${AppFormat.labelize(fraud.riskLevel)} fraud risk',
            subtitle: 'Score ${fraud.riskScore.toStringAsFixed(0)}/100 · ${fraud.indicators.length} indicator(s)',
            badge: const InfoPill(text: 'ADVISORY', color: AppColors.warning, compact: true),
          ),
        if (policy != null)
          _ResultTile(
            icon: Icons.policy_rounded,
            accent: policy.valid ? AppColors.success : AppColors.warning,
            title: 'Policy ${AppFormat.labelize(policy.status)}',
            subtitle: policy.summary.isEmpty ? 'Coverage check recorded.' : policy.summary,
          ),
        if (repair != null)
          _ResultTile(
            icon: Icons.payments_rounded,
            accent: AppColors.mint,
            title: 'Repair estimate ${AppFormat.currency(repair.totalAmount)}',
            subtitle: '${repair.lineItems.length} line item(s) · ${AppFormat.labelize(repair.mode)}',
            badge: const InfoPill(text: 'ESTIMATE', color: AppColors.info, compact: true),
          ),
      ],
    );
  }
}

class _ResultTile extends StatelessWidget {
  const _ResultTile({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    this.badge,
    this.trailing,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final Widget? badge;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GlassCard(
        padding: const EdgeInsets.all(13),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                color: accent.withValues(alpha: 0.14),
              ),
              child: Icon(icon, color: accent, size: 18),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      ?badge,
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(fontSize: 11, color: AppColors.textMuted, height: 1.35),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 10), trailing!],
          ],
        ),
      ),
    );
  }
}

class _OverviewCard extends StatelessWidget {
  const _OverviewCard({required this.claim});

  final Claim claim;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      child: Column(
        children: [
          KvRow(label: 'Policy number', value: claim.policyNumber),
          KvRow(label: 'Vehicle', value: '${claim.vehicleTitle} (${AppFormat.labelize(claim.vehicleType)})'),
          KvRow(label: 'Registration', value: claim.vehicleRegistration),
          KvRow(
            label: 'Accident',
            value: '${AppFormat.date(claim.accidentDate)}${claim.accidentTime == null ? '' : ' · ${claim.accidentTime}'}',
          ),
          KvRow(label: 'Type', value: AppFormat.labelize(claim.accidentType)),
          KvRow(label: 'Location', value: claim.accidentLocation.isEmpty ? '—' : claim.accidentLocation),
          KvRow(label: 'Contact phone', value: claim.contactPhone ?? '—'),
          KvRow(label: 'Contact email', value: claim.contactEmail ?? '—'),
          KvRow(label: 'Documents', value: '${claim.documentCount} uploaded'),
        ],
      ),
    );
  }
}

class _TimelinePreview extends StatelessWidget {
  const _TimelinePreview({required this.stages, required this.onViewAll});

  final List<TimelineStage> stages;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context) {
    if (stages.isEmpty) {
      return GlassCard(
        child: Row(
          children: [
            const Icon(Icons.timeline_rounded, color: AppColors.textMuted),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Timeline will appear as your claim progresses.',
                style: TextStyle(fontSize: 12, color: AppColors.textMuted),
              ),
            ),
          ],
        ),
      );
    }
    final visible = stages.take(4).toList();
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ...visible.map(
            (stage) => _TimelineRow(stage: stage, last: stage == visible.last),
          ),
          if (stages.length > visible.length)
            TextButton.icon(
              onPressed: onViewAll,
              icon: const Icon(Icons.expand_more_rounded, size: 18),
              label: Text('View all ${stages.length} stages'),
            ),
        ],
      ),
    );
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({required this.stage, required this.last});

  final TimelineStage stage;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final color = stage.isCompleted
        ? AppColors.success
        : stage.isCurrent
            ? AppColors.primary
            : AppColors.textMuted;
    final icon = stage.isCompleted
        ? Icons.check_rounded
        : stage.isCurrent
            ? Icons.radio_button_checked_rounded
            : Icons.circle_outlined;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color.withValues(alpha: 0.16),
                  border: Border.all(color: color.withValues(alpha: 0.5)),
                ),
                child: Icon(icon, size: 13, color: color),
              ),
              if (!last)
                Expanded(
                  child: Container(width: 2, color: color.withValues(alpha: 0.25)),
                ),
            ],
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    stage.label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: stage.isCurrent ? FontWeight.w800 : FontWeight.w600,
                      color: stage.isPending ? AppColors.textMuted : AppColors.textPrimary,
                    ),
                  ),
                  if (stage.timestamp != null)
                    Text(
                      AppFormat.dateTime(stage.timestamp),
                      style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DemoDecisionCard extends StatelessWidget {
  const _DemoDecisionCard({required this.onDecision});

  final ValueChanged<String> onDecision;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      borderColor: AppColors.warning.withValues(alpha: 0.4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.science_rounded, color: AppColors.warning, size: 19),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Demo review simulation',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                ),
              ),
              DemoBadge(label: 'DEMO'),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'For the academic walkthrough you can simulate the officer decision. This records a clearly '
            'labelled demo decision; it is never sent to an insurer.',
            style: TextStyle(fontSize: 11.5, color: AppColors.textMuted, height: 1.45),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => onDecision('approved'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.success,
                    side: BorderSide(color: AppColors.success.withValues(alpha: 0.45)),
                  ),
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: const Text('Simulate approval'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => onDecision('rejected'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.danger,
                    side: BorderSide(color: AppColors.danger.withValues(alpha: 0.45)),
                  ),
                  icon: const Icon(Icons.close_rounded, size: 18),
                  label: const Text('Simulate rejection'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
