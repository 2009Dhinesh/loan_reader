import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/claim.dart';
import '../../providers/app_session.dart';
import '../../services/api_exception.dart';
import '../../theme/app_colors.dart';
import '../../widgets/badges.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/indicators.dart';
import '../../widgets/layout.dart';
import '../../widgets/premium_scaffold.dart';

class EvidenceGapScreen extends StatefulWidget {
  const EvidenceGapScreen({super.key, required this.claim, this.initial});

  final Claim claim;
  final EvidenceCheck? initial;

  @override
  State<EvidenceGapScreen> createState() => _EvidenceGapScreenState();
}

class _EvidenceGapScreenState extends State<EvidenceGapScreen> {
  EvidenceCheck? _check;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _check = widget.initial ?? widget.claim.latestEvidence;
    _run();
  }

  Future<void> _run() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await context.read<AppSession>().api.evidenceCheck(widget.claim.id);
      if (mounted) setState(() => _check = result);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Evidence check failed. Please try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final check = _check;
    return PremiumScaffold(
      title: 'Evidence Gap Detector',
      subtitle: widget.claim.claimReference,
      actions: [
        IconButton(
          onPressed: _loading ? null : _run,
          icon: const Icon(Icons.refresh_rounded),
          tooltip: 'Re-run check',
        ),
      ],
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 30),
        children: [
          if (_error != null) ...[
            InfoBanner(message: _error!, icon: Icons.error_outline_rounded, color: AppColors.danger),
            const SizedBox(height: 14),
          ],
          if (check == null && _loading)
            const Padding(
              padding: EdgeInsets.only(top: 60),
              child: AppLoader(message: 'Checking evidence completeness…'),
            )
          else if (check != null) ...[
            GlassCard(
              gradient: LinearGradient(
                colors: [AppColors.purple.withValues(alpha: 0.2), AppColors.electric.withValues(alpha: 0.06)],
              ),
              child: Row(
                children: [
                  ProgressRing(
                    value: check.completeness / 100,
                    size: 96,
                    color: check.completeness >= 80
                        ? AppColors.success
                        : check.completeness >= 50
                            ? AppColors.warning
                            : AppColors.danger,
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _statusTitle(check),
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          check.missing.isEmpty
                              ? 'All required evidence is present.'
                              : '${check.missing.length} item(s) still needed.',
                          style: const TextStyle(fontSize: 12, color: AppColors.textMuted, height: 1.4),
                        ),
                        const SizedBox(height: 8),
                        InfoPill(
                          text: 'Rule-based checklist',
                          icon: Icons.rule_rounded,
                          color: AppColors.cyan,
                          compact: true,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (check.missing.isNotEmpty) ...[
              const SizedBox(height: 16),
              _MissingCard(missing: check.missing),
            ],
            const SizedBox(height: 18),
            const SectionHeader(title: 'Checklist', subtitle: 'Every requirement, scored'),
            ...check.checklist.map((item) => _ChecklistTile(item: item)),
            if (check.actions.isNotEmpty) ...[
              const SizedBox(height: 18),
              const SectionHeader(title: 'Next actions'),
              GlassCard(
                child: Column(
                  children: check.actions
                      .map(
                        (action) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.arrow_forward_rounded, size: 16, color: AppColors.cyan),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  action,
                                  style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary, height: 1.45),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
            ],
          ],
          const SizedBox(height: 18),
          GradientButton(
            label: 'Re-run Evidence Check',
            icon: Icons.fact_check_rounded,
            loading: _loading,
            onPressed: _run,
          ),
        ],
      ),
    );
  }

  String _statusTitle(EvidenceCheck check) {
    switch (check.status) {
      case 'complete':
        return 'Evidence complete';
      case 'partial':
        return 'Partially complete';
      default:
        return 'Evidence incomplete';
    }
  }
}

class _MissingCard extends StatelessWidget {
  const _MissingCard({required this.missing});

  final List<String> missing;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      borderColor: AppColors.warning.withValues(alpha: 0.4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.report_problem_rounded, color: AppColors.warning, size: 18),
              SizedBox(width: 8),
              Text('Missing items', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.warning)),
            ],
          ),
          const SizedBox(height: 10),
          ...missing.map(
            (item) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  const Icon(Icons.close_rounded, size: 14, color: AppColors.danger),
                  const SizedBox(width: 6),
                  Expanded(child: Text(item, style: const TextStyle(fontSize: 12.5))),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChecklistTile extends StatelessWidget {
  const _ChecklistTile({required this.item});

  final EvidenceItem item;

  @override
  Widget build(BuildContext context) {
    final (color, icon) = switch (item.state) {
      'complete' => (AppColors.success, Icons.check_circle_rounded),
      'warning' => (AppColors.warning, Icons.error_rounded),
      _ => (AppColors.textMuted, Icons.radio_button_unchecked_rounded),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GlassCard(
        padding: const EdgeInsets.all(13),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.label,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                      ),
                      Text(
                        '${item.weight} pts',
                        style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    item.detail,
                    style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted, height: 1.4),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
