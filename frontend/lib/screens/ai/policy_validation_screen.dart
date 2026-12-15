import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/claim.dart';
import '../../providers/app_session.dart';
import '../../services/api_exception.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../widgets/badges.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/layout.dart';
import '../../widgets/premium_scaffold.dart';

class PolicyValidationScreen extends StatefulWidget {
  const PolicyValidationScreen({super.key, required this.claim, this.initial});

  final Claim claim;
  final PolicyValidation? initial;

  @override
  State<PolicyValidationScreen> createState() => _PolicyValidationScreenState();
}

class _PolicyValidationScreenState extends State<PolicyValidationScreen> {
  PolicyValidation? _validation;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _validation = widget.initial ?? widget.claim.policyValidation;
    _run();
  }

  Future<void> _run() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await context.read<AppSession>().api.policyValidation(widget.claim.id);
      if (mounted) setState(() => _validation = result);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Policy validation failed. Please try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final validation = _validation;
    return PremiumScaffold(
      title: 'Policy Validation',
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
          const InfoBanner(
            message:
                'Validation is conservative. If any policy detail is missing it returns "unverified" instead of assuming coverage.',
            icon: Icons.rule_rounded,
            color: AppColors.info,
          ),
          if (_error != null) ...[
            const SizedBox(height: 14),
            InfoBanner(message: _error!, icon: Icons.error_outline_rounded, color: AppColors.danger),
          ],
          if (validation == null && _loading) ...[
            const SizedBox(height: 60),
            const AppLoader(message: 'Checking policy coverage…'),
          ] else if (validation != null) ...[
            const SizedBox(height: 16),
            _statusCard(validation),
            const SizedBox(height: 18),
            const SectionHeader(title: 'Validation checks'),
            ...validation.checks.map((check) => _CheckTile(check: check)),
            if (validation.missingFields.isNotEmpty) ...[
              const SizedBox(height: 14),
              InfoBanner(
                title: 'Missing details',
                message: 'The following details could not be verified: ${validation.missingFields.join(', ')}.',
                icon: Icons.help_outline_rounded,
                color: AppColors.warning,
              ),
            ],
            const SizedBox(height: 18),
            const SectionHeader(title: 'Policy record'),
            GlassCard(
              child: Column(
                children: [
                  KvRow(label: 'Policy number', value: validation.policyNumber ?? widget.claim.policyNumber),
                  KvRow(label: 'Insurer', value: validation.insurerName ?? '—'),
                  KvRow(label: 'Policy type', value: AppFormat.labelize(validation.policyType)),
                  KvRow(
                    label: 'Policy period',
                    value: '${validation.policyStart ?? '—'}  →  ${validation.policyEnd ?? '—'}',
                  ),
                  KvRow(label: 'Coverage', value: AppFormat.currency(validation.coverageAmount)),
                  KvRow(label: 'Deductible', value: AppFormat.currency(validation.deductible)),
                ],
              ),
            ),
          ],
          const SizedBox(height: 18),
          GradientButton(
            label: 'Re-run Policy Validation',
            icon: Icons.verified_user_rounded,
            loading: _loading,
            onPressed: _run,
          ),
        ],
      ),
    );
  }

  Widget _statusCard(PolicyValidation validation) {
    final color = switch (validation.status) {
      'valid' => AppColors.success,
      'invalid' => AppColors.danger,
      _ => AppColors.warning,
    };
    final icon = switch (validation.status) {
      'valid' => Icons.verified_rounded,
      'invalid' => Icons.cancel_rounded,
      _ => Icons.help_rounded,
    };
    return GlassCard(
      gradient: LinearGradient(
        colors: [color.withValues(alpha: 0.2), AppColors.purple.withValues(alpha: 0.05)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: 0.18)),
                child: Icon(icon, color: color, size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Policy ${AppFormat.labelize(validation.status)}',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: color),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      validation.summary,
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.4),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CheckTile extends StatelessWidget {
  const _CheckTile({required this.check});

  final PolicyCheck check;

  @override
  Widget build(BuildContext context) {
    final (color, icon) = switch (check.state) {
      'pass' => (AppColors.success, Icons.check_circle_rounded),
      'fail' => (AppColors.danger, Icons.cancel_rounded),
      _ => (AppColors.warning, Icons.help_rounded),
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
                  Text(check.label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  if (check.detail.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      check.detail,
                      style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted, height: 1.4),
                    ),
                  ],
                ],
              ),
            ),
            InfoPill(
              text: check.state == 'pass' ? 'PASS' : check.state == 'fail' ? 'FAIL' : 'N/A',
              color: color,
              compact: true,
            ),
          ],
        ),
      ),
    );
  }
}
