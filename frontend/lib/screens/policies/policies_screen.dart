import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/vehicle.dart';
import '../../providers/app_session.dart';
import '../../services/api_exception.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../utils/navigation.dart';
import '../../utils/snackbar.dart';
import '../../widgets/ai_notes.dart';
import '../../widgets/badges.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/layout.dart';
import '../../widgets/premium_scaffold.dart';
import 'policy_form_screen.dart';

class PoliciesScreen extends StatefulWidget {
  const PoliciesScreen({super.key});

  @override
  State<PoliciesScreen> createState() => _PoliciesScreenState();
}

class _PoliciesScreenState extends State<PoliciesScreen> {
  late Future<List<InsurancePolicy>> _future;

  @override
  void initState() {
    super.initState();
    _future = context.read<AppSession>().api.policies();
  }

  void _reload() {
    setState(() => _future = context.read<AppSession>().api.policies());
  }

  Future<void> _openForm([InsurancePolicy? policy]) async {
    final changed = await pushScreenAsync<bool>(
      context,
      PolicyFormScreen(policy: policy),
    );
    if (changed == true && mounted) _reload();
  }

  Future<void> _delete(InsurancePolicy policy) async {
    final confirmed = await confirmAction(
      context,
      title: 'Remove policy',
      message: 'Remove policy ${policy.policyNumber}? Claims already linked to it are kept.',
      confirmLabel: 'Remove',
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      await context.read<AppSession>().api.deletePolicy(policy.id);
      if (!mounted) return;
      showAppSnack(context, 'Policy removed.', isSuccess: true);
      _reload();
    } on ApiException catch (error) {
      if (mounted) showAppSnack(context, error.message, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PremiumScaffold(
      title: 'Insurance Policies',
      subtitle: 'Coverage and validity',
      actions: [
        IconButton(
          tooltip: 'Add policy',
          onPressed: () => _openForm(),
          icon: const Icon(Icons.add_circle_outline_rounded, size: 23),
        ),
      ],
      body: FutureBuilder<List<InsurancePolicy>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const AppLoader(message: 'Loading policies…');
          }
          if (snapshot.hasError) {
            final error = snapshot.error;
            return ErrorView(
              message: error is ApiException ? error.message : 'Could not load your policies.',
              onRetry: _reload,
            );
          }
          final policies = snapshot.data ?? [];
          if (policies.isEmpty) {
            return EmptyState(
              title: 'No policies yet',
              message: 'Add your insurance policy so the policy validation AI can check coverage on claims.',
              icon: Icons.policy_outlined,
              actionLabel: 'Add your first policy',
              onAction: () => _openForm(),
            );
          }
          return RefreshIndicator(
            onRefresh: () async {
              _reload();
              await _future;
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 34),
              children: [
                for (final policy in policies)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 11),
                    child: _PolicyCard(
                      policy: policy,
                      onEdit: () => _openForm(policy),
                      onDelete: () => _delete(policy),
                    ),
                  ),
                const SizedBox(height: 4),
                const AdvisoryText(
                  text: 'The policy check compares entered details with claim dates and coverage. It is not a live insurer verification.',
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _PolicyCard extends StatelessWidget {
  const _PolicyCard({
    required this.policy,
    required this.onEdit,
    required this.onDelete,
  });

  final InsurancePolicy policy;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final valid = policy.isActive;
    final color = valid
        ? AppColors.success
        : policy.status == 'cancelled'
            ? AppColors.danger
            : AppColors.warning;
    return GlassCard(
      padding: const EdgeInsets.all(15),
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
                  color: color.withValues(alpha: 0.13),
                  border: Border.all(color: color.withValues(alpha: 0.33)),
                ),
                child: Icon(Icons.verified_user_rounded, color: color, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      policy.policyNumber,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      policy.insurerName?.isNotEmpty == true
                          ? policy.insurerName!
                          : 'Insurer not specified',
                      style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              InfoPill(
                text: valid ? 'ACTIVE' : policy.status.toUpperCase(),
                color: color,
                compact: true,
              ),
              PopupMenuButton<String>(
                tooltip: 'Policy actions',
                onSelected: (value) {
                  if (value == 'edit') onEdit();
                  if (value == 'delete') onDelete();
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(
                    value: 'edit',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.edit_rounded, size: 18),
                      title: Text('Edit policy'),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.danger),
                      title: Text('Remove', style: TextStyle(color: AppColors.danger)),
                    ),
                  ),
                ],
                child: const Padding(
                  padding: EdgeInsets.only(left: 6),
                  child: Icon(Icons.more_vert_rounded, size: 19, color: AppColors.textMuted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _Field(
                  label: 'Coverage',
                  value: policy.coverageAmount == null ? '—' : AppFormat.currency(policy.coverageAmount),
                  color: AppColors.mint,
                ),
              ),
              Expanded(
                child: _Field(
                  label: 'Type',
                  value: AppFormat.labelize(policy.policyType ?? '—'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _Field(
                  label: 'Valid from',
                  value: AppFormat.date(policy.startDate),
                ),
              ),
              Expanded(
                child: _Field(
                  label: 'Valid to',
                  value: AppFormat.date(policy.endDate),
                  color: policy.isActive ? AppColors.textPrimary : AppColors.warning,
                ),
              ),
            ],
          ),
          if (policy.vehicleRegistration != null && policy.vehicleRegistration!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.directions_car_rounded, size: 14, color: AppColors.textMuted),
                const SizedBox(width: 6),
                Text(
                  policy.vehicleRegistration!,
                  style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 9.5, color: AppColors.textMuted)),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: color ?? AppColors.textSecondary,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}
