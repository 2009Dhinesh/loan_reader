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
import '../../widgets/layout.dart';
import '../../widgets/premium_scaffold.dart';

class RepairEstimateScreen extends StatefulWidget {
  const RepairEstimateScreen({super.key, required this.claim});

  final Claim claim;

  @override
  State<RepairEstimateScreen> createState() => _RepairEstimateScreenState();
}

class _RepairEstimateScreenState extends State<RepairEstimateScreen> {
  RepairEstimate? _estimate;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _estimate = widget.claim.latestRepair;
    _run();
  }

  Future<void> _run() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await context.read<AppSession>().api.repairEstimate(widget.claim.id);
      if (mounted) setState(() => _estimate = result);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Repair estimate failed. Please try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final estimate = _estimate;
    return PremiumScaffold(
      title: 'Repair Cost Estimate',
      subtitle: widget.claim.claimReference,
      actions: [
        IconButton(
          onPressed: _loading ? null : _run,
          icon: const Icon(Icons.refresh_rounded),
          tooltip: 'Re-run estimate',
        ),
      ],
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 30),
        children: [
          AiModeNote(
            mode: estimate?.mode ?? 'configured_cost_table',
            text:
                'Costs are produced from the configured repair cost table combined with the detected damage. '
                'They are planning estimates only and are not a settlement offer. A surveyor must confirm the final amount.',
            isDemo: (estimate?.mode ?? '').contains('demo'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 14),
            InfoBanner(message: _error!, icon: Icons.error_outline_rounded, color: AppColors.danger),
          ],
          if (estimate == null && _loading)
            const Padding(
              padding: EdgeInsets.only(top: 60),
              child: AppLoader(message: 'Building your repair estimate…'),
            )
          else if (estimate != null) ...[
            const SizedBox(height: 16),
            _TotalCard(estimate: estimate),
            const SizedBox(height: 20),
            const SectionHeader(
              title: 'Damage line items',
              subtitle: 'Parts and labour derived from AI findings',
            ),
            if (estimate.lineItems.isEmpty)
              GlassCard(
                child: Row(
                  children: const [
                    Icon(Icons.info_outline_rounded, color: AppColors.textMuted),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'No damage line items were produced. Run damage detection with clear photos, then estimate again.',
                        style: TextStyle(fontSize: 12.5, color: AppColors.textMuted, height: 1.45),
                      ),
                    ),
                  ],
                ),
              )
            else
              ...estimate.lineItems.map((item) => _LineItemTile(item: item)),
            const SizedBox(height: 18),
            const SectionHeader(title: 'Cost breakdown'),
            GlassCard(
              child: Column(
                children: [
                  _AmountRow(label: 'Parts subtotal', value: estimate.subtotal),
                  _AmountRow(label: 'Labour', value: estimate.laborCost),
                  _AmountRow(label: 'Tax', value: estimate.taxAmount),
                  const Divider(height: 22),
                  _AmountRow(label: 'Estimated total', value: estimate.totalAmount, emphasize: true),
                  const SizedBox(height: 8),
                  KvRow(label: 'Currency', value: estimate.currency),
                  KvRow(label: 'Mode', value: AppFormat.labelize(estimate.mode)),
                  if (estimate.createdAt != null)
                    KvRow(label: 'Generated', value: AppFormat.dateTime(estimate.createdAt)),
                ],
              ),
            ),
            if (estimate.costTableNote != null && estimate.costTableNote!.isNotEmpty) ...[
              const SizedBox(height: 14),
              InfoBanner(
                title: 'Cost table note',
                message: estimate.costTableNote!,
                icon: Icons.table_chart_rounded,
                color: AppColors.info,
              ),
            ],
            if (estimate.disclaimer != null && estimate.disclaimer!.isNotEmpty) ...[
              const SizedBox(height: 14),
              AdvisoryText(text: estimate.disclaimer!),
            ],
          ],
          const SizedBox(height: 20),
          GradientButton(
            label: 'Re-run Repair Estimate',
            icon: Icons.payments_rounded,
            loading: _loading,
            onPressed: _run,
          ),
        ],
      ),
    );
  }
}

class _TotalCard extends StatelessWidget {
  const _TotalCard({required this.estimate});

  final RepairEstimate estimate;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      gradient: LinearGradient(
        colors: [
          AppColors.mint.withValues(alpha: 0.2),
          AppColors.electric.withValues(alpha: 0.06),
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
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: AppColors.mint.withValues(alpha: 0.16),
                ),
                child: const Icon(Icons.payments_rounded, color: AppColors.mint, size: 24),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Estimated repair cost',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                ),
              ),
              InfoPill(
                text: '${estimate.lineItems.length} items',
                color: AppColors.cyan,
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            AppFormat.currency(estimate.totalAmount),
            style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: -1.2),
          ),
          const SizedBox(height: 4),
          const Text(
            'AI-assisted estimate · subject to surveyor approval',
            style: TextStyle(fontSize: 11, color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }
}

class _LineItemTile extends StatelessWidget {
  const _LineItemTile({required this.item});

  final RepairLineItem item;

  @override
  Widget build(BuildContext context) {
    final range = item.rangeLow > 0 || item.rangeHigh > 0
        ? '${AppFormat.currency(item.rangeLow)} – ${AppFormat.currency(item.rangeHigh)}'
        : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: GlassCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: AppColors.warning.withValues(alpha: 0.13),
              ),
              child: const Icon(Icons.build_circle_rounded, color: AppColors.warning, size: 21),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.label.isNotEmpty ? item.label : AppFormat.labelize(item.category),
                          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                        ),
                      ),
                      SeverityChip(severity: item.severity, compact: true),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      if (item.part != null && item.part!.isNotEmpty)
                        Text(
                          AppFormat.labelize(item.part),
                          style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                        ),
                      Text(
                        '${AppFormat.confidence(item.confidence)} confidence',
                        style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                      ),
                    ],
                  ),
                  if (range != null) ...[
                    const SizedBox(height: 3),
                    Text(
                      'Market range $range',
                      style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted),
                    ),
                  ],
                  if (item.source != null && item.source!.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      'Source: ${item.source}',
                      style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(
              AppFormat.currency(item.amount),
              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: AppColors.mint),
            ),
          ],
        ),
      ),
    );
  }
}

class _AmountRow extends StatelessWidget {
  const _AmountRow({required this.label, required this.value, this.emphasize = false});

  final String label;
  final double value;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: emphasize ? 14 : 12.5,
                fontWeight: emphasize ? FontWeight.w800 : FontWeight.w500,
                color: emphasize ? AppColors.textPrimary : AppColors.textMuted,
              ),
            ),
          ),
          Text(
            AppFormat.currency(value),
            style: TextStyle(
              fontSize: emphasize ? 17 : 13,
              fontWeight: emphasize ? FontWeight.w900 : FontWeight.w600,
              color: emphasize ? AppColors.mint : AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
