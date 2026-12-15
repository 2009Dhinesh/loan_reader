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
import '../../widgets/indicators.dart';
import '../../widgets/layout.dart';
import '../../widgets/premium_scaffold.dart';

class ClaimTimelineScreen extends StatefulWidget {
  const ClaimTimelineScreen({super.key, required this.claim});

  final Claim claim;

  @override
  State<ClaimTimelineScreen> createState() => _ClaimTimelineScreenState();
}

class _ClaimTimelineScreenState extends State<ClaimTimelineScreen> {
  late Claim _claim;
  bool _refreshing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _claim = widget.claim;
    _refresh(silent: true);
  }

  Future<void> _refresh({bool silent = false}) async {
    if (!silent) setState(() => _refreshing = true);
    try {
      final claim = await context.read<AppSession>().api.claim(_claim.id);
      if (!mounted) return;
      setState(() {
        _claim = claim;
        _error = null;
      });
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not refresh the timeline.');
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final stages = _claim.timeline;
    final completed = stages.where((stage) => stage.isCompleted).length;
    final progress = stages.isEmpty ? _claim.progressPercent / 100 : (completed / stages.length);
    return PremiumScaffold(
      title: 'Claim Timeline',
      subtitle: _claim.claimReference,
      actions: [
        IconButton(
          tooltip: 'Refresh timeline',
          onPressed: _refreshing ? null : () => _refresh(),
          icon: _refreshing
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2.2),
                )
              : const Icon(Icons.refresh_rounded, size: 21),
        ),
      ],
      body: RefreshIndicator(
        onRefresh: () => _refresh(silent: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 34),
          children: [
            GlassCard(
              padding: const EdgeInsets.all(20),
              gradient: LinearGradient(
                colors: [
                  AppColors.statusColor(_claim.status).withValues(alpha: 0.22),
                  AppColors.purple.withValues(alpha: 0.07),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              child: Row(
                children: [
                  ProgressRing(
                    value: progress.clamp(0, 1),
                    size: 80,
                    strokeWidth: 8,
                    color: AppColors.statusColor(_claim.status),
                    sublabel: 'DONE',
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                _claim.claimReference,
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -0.3,
                                ),
                              ),
                            ),
                            StatusChip(
                              status: _claim.status,
                              label: _claim.statusLabel,
                              compact: true,
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          '${_claim.vehicleTitle} · ${_claim.vehicleRegistration}',
                          style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          stages.isEmpty
                              ? 'Your timeline will update as the claim progresses.'
                              : completed == stages.length
                                  ? 'All processing stages are complete.'
                                  : '${stages.length - completed} stage(s) remaining before a decision.',
                          style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              InfoBanner(message: _error!, icon: Icons.wifi_off_rounded, color: AppColors.warning),
            ],
            const SizedBox(height: 20),
            const SectionHeader(
              title: 'Processing stages',
              subtitle: 'Every AI and human checkpoint on this claim',
            ),
            if (stages.isEmpty)
              GlassCard(
                child: Row(
                  children: const [
                    Icon(Icons.timeline_rounded, color: AppColors.textMuted),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'No timeline events recorded yet. Upload documents or run an AI module to start the workflow.',
                        style: TextStyle(fontSize: 12.5, color: AppColors.textMuted, height: 1.45),
                      ),
                    ),
                  ],
                ),
              )
            else
              GlassCard(
                child: Column(
                  children: [
                    for (var i = 0; i < stages.length; i++)
                      _TimelineTile(
                        stage: stages[i],
                        last: i == stages.length - 1,
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 18),
            GlassCard(
              child: Column(
                children: [
                  KvRow(label: 'Policy number', value: _claim.policyNumber),
                  KvRow(label: 'Accident date', value: AppFormat.date(_claim.accidentDate)),
                  KvRow(label: 'Accident type', value: AppFormat.labelize(_claim.accidentType)),
                  KvRow(
                    label: 'Estimated repair',
                    value: _claim.estimatedRepairCost == null
                        ? 'Not estimated'
                        : AppFormat.currency(_claim.estimatedRepairCost),
                    valueColor: AppColors.mint,
                  ),
                  KvRow(label: 'Risk review', value: AppFormat.labelize(_claim.riskLevel ?? 'not scored')),
                  KvRow(label: 'Submitted', value: AppFormat.dateTime(_claim.createdAt)),
                  if (_claim.decidedAt != null)
                    KvRow(label: 'Decided', value: AppFormat.dateTime(_claim.decidedAt)),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const AdvisoryText(
              text:
                  'Timeline events describe workflow progress only. An AI flag is a review prompt, not a fraud finding or an insurance decision.',
            ),
          ],
        ),
      ),
    );
  }
}

class _TimelineTile extends StatelessWidget {
  const _TimelineTile({required this.stage, required this.last});

  final TimelineStage stage;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final color = stage.isCompleted
        ? AppColors.success
        : stage.isCurrent
            ? AppColors.cyan
            : AppColors.textMuted;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color.withValues(alpha: 0.14),
                  border: Border.all(color: color.withValues(alpha: 0.5)),
                  boxShadow: stage.isCurrent
                      ? [
                          BoxShadow(
                            color: color.withValues(alpha: 0.35),
                            blurRadius: 12,
                          ),
                        ]
                      : null,
                ),
                child: Icon(_stageIcon(stage), size: 18, color: color),
              ),
              if (!last)
                Expanded(
                  child: Container(
                    width: 2,
                    margin: const EdgeInsets.symmetric(vertical: 3),
                    color: color.withValues(alpha: 0.25),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          stage.label,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: stage.isPending ? FontWeight.w600 : FontWeight.w800,
                            color: stage.isPending ? AppColors.textSecondary : AppColors.textPrimary,
                          ),
                        ),
                      ),
                      _StagePill(state: stage.state),
                    ],
                  ),
                  if (stage.timestamp != null) ...[
                    const SizedBox(height: 3),
                    Text(
                      AppFormat.dateTime(stage.timestamp),
                      style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted),
                    ),
                  ],
                  if (stage.note != null && stage.note!.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      stage.note!,
                      style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary, height: 1.4),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static IconData _stageIcon(TimelineStage stage) {
    if (stage.state == 'completed') return Icons.check_rounded;
    switch (stage.key) {
      case 'submitted':
        return Icons.upload_file_rounded;
      case 'documents_verification':
        return Icons.document_scanner_rounded;
      case 'ai_assessment':
        return Icons.auto_awesome_rounded;
      case 'evidence_verification':
        return Icons.fact_check_rounded;
      case 'under_review':
        return Icons.manage_search_rounded;
      case 'decision':
        return Icons.gavel_rounded;
      default:
        return stage.isCurrent ? Icons.radio_button_checked_rounded : Icons.circle_outlined;
    }
  }
}

class _StagePill extends StatelessWidget {
  const _StagePill({required this.state});

  final String state;

  @override
  Widget build(BuildContext context) {
    final color = state == 'completed'
        ? AppColors.success
        : state == 'current'
            ? AppColors.cyan
            : AppColors.textMuted;
    final label = state == 'completed'
        ? 'COMPLETED'
        : state == 'current'
            ? 'IN PROGRESS'
            : 'PENDING';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.32)),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w800, letterSpacing: 0.5, color: color),
      ),
    );
  }
}
