import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/claim.dart';
import '../../models/notification.dart';
import '../../providers/app_session.dart';
import '../../services/api_exception.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../utils/navigation.dart';
import '../../utils/snackbar.dart';
import '../../widgets/badges.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/layout.dart';
import '../../widgets/stat_card.dart';
import '../claims/claim_detail_screen.dart';
import '../claims/claim_picker_screen.dart';
import '../claims/new_claim_screen.dart';
import '../notifications/notifications_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.onOpenDrawer,
    required this.onSelectTab,
  });

  final VoidCallback onOpenDrawer;
  final ValueChanged<int> onSelectTab;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late Future<ClaimStats> _future;
  bool _runningPipeline = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<ClaimStats> _load() async {
    final session = context.read<AppSession>();
    final stats = await session.api.dashboard();
    session.setUnreadCount(stats.unreadNotifications);
    return stats;
  }

  Future<void> _refresh() async {
    setState(() => _future = _load());
    await _future;
  }

  Future<void> _runPipeline() async {
    final claim = await pickClaim(context, title: 'Run AI Pipeline');
    if (claim == null || !mounted) return;
    setState(() => _runningPipeline = true);
    try {
      final result = await context.read<AppSession>().api.runPipeline(claim.id);
      if (!mounted) return;
      showAppSnack(
        context,
        'AI pipeline complete for ${claim.claimReference}.',
        isSuccess: true,
      );
      pushScreen(
        context,
        ClaimDetailScreen(claimId: result.claim.id, initial: result.claim),
      );
    } on ApiException catch (error) {
      if (mounted) showAppSnack(context, error.message, isError: true);
    } catch (_) {
      if (mounted) {
        showAppSnack(
          context,
          'AI pipeline failed. Please try again.',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _runningPipeline = false);
    }
  }

  Future<void> _openNewClaim() async {
    final created = await Navigator.of(context)
        .push<Claim>(MaterialPageRoute(builder: (_) => const NewClaimScreen()));
    if (created != null && mounted) {
      await _refresh();
      if (!mounted) return;
      pushScreen(
        context,
        ClaimDetailScreen(claimId: created.id, initial: created),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<AppSession>();
    final user = session.user;
    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: AppColors.primary,
        backgroundColor: Colors.white,
        onRefresh: _refresh,
        child: FutureBuilder<ClaimStats>(
          future: _future,
          builder: (context, snapshot) {
            final stats = snapshot.data;
            final loading =
                snapshot.connectionState == ConnectionState.waiting &&
                stats == null;
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 124),
              children: [
                _Header(
                  name: user?.fullName ?? 'Driver',
                  initials: user?.initials ?? 'CS',
                  unread: session.unreadCount,
                  onMenu: widget.onOpenDrawer,
                  onProfile: () => widget.onSelectTab(3),
                  onNotifications: () =>
                      pushScreen(context, const NotificationsScreen()),
                ),
                const SizedBox(height: 18),
                if (snapshot.hasError && stats == null)
                  ErrorView(
                    message: snapshot.error is ApiException
                        ? (snapshot.error as ApiException).message
                        : 'Could not load your dashboard.',
                    onRetry: _refresh,
                  )
                else if (loading)
                  const Padding(
                    padding: EdgeInsets.only(top: 60),
                    child: AppLoader(message: 'Syncing your claims…'),
                  )
                else ...[
                  _AiInsightCard(
                    insight:
                        stats?.aiInsight ??
                        'Submit a claim to unlock AI insights.',
                    highRisk: stats?.highRiskClaims ?? 0,
                    total: stats?.totalClaims ?? 0,
                    onRun: _runningPipeline ? null : _runPipeline,
                    running: _runningPipeline,
                  ),
                  const SizedBox(height: 20),
                  _StatsGrid(stats: stats ?? ClaimStats.empty),
                  const SizedBox(height: 22),
                  const SectionHeader(
                    title: 'Quick actions',
                    subtitle: 'Jump straight into the AI workflow',
                  ),
                  _QuickActions(
                    onNewClaim: _openNewClaim,
                    onAssistant: () => widget.onSelectTab(2),
                    onPipeline: _runningPipeline ? null : _runPipeline,
                    onClaims: () => widget.onSelectTab(1),
                  ),
                  const SizedBox(height: 22),
                  SectionHeader(
                    title: 'Monthly activity',
                    subtitle: 'Claims submitted over recent months',
                    actionLabel: (stats?.recentClaims.isNotEmpty ?? false)
                        ? 'View all'
                        : null,
                    onAction: () => widget.onSelectTab(1),
                  ),
                  _MonthlyChart(data: stats?.monthlyClaims ?? const []),
                  const SizedBox(height: 22),
                  SectionHeader(
                    title: 'Recent claims',
                    subtitle: 'Your latest submissions',
                    actionLabel: (stats?.recentClaims.isNotEmpty ?? false)
                        ? 'View all'
                        : null,
                    onAction: () => widget.onSelectTab(1),
                  ),
                  if ((stats?.recentClaims ?? const []).isEmpty)
                    GlassCard(
                      child: Column(
                        children: [
                          Container(
                            width: 62,
                            height: 62,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.primarySoft,
                            ),
                            child: const Icon(
                              Icons.folder_open_rounded,
                              size: 28,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'No claims yet',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 5),
                          const Text(
                            'Start your first claim to see the AI pipeline in action.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textMuted,
                            ),
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            width: 180,
                            child: FilledButton.icon(
                              onPressed: _openNewClaim,
                              style: FilledButton.styleFrom(
                                minimumSize: const Size.fromHeight(44),
                              ),
                              icon: const Icon(Icons.add_rounded, size: 18),
                              label: const Text('New claim'),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ...stats!.recentClaims.map(
                      (summary) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _RecentClaimTile(
                          summary: summary,
                          onTap: () => pushScreen(
                            context,
                            ClaimDetailScreen(claimId: summary.id),
                          ),
                        ),
                      ),
                    ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.name,
    required this.initials,
    required this.unread,
    required this.onMenu,
    required this.onProfile,
    required this.onNotifications,
  });

  final String name;
  final String initials;
  final int unread;
  final VoidCallback onMenu;
  final VoidCallback onProfile;
  final VoidCallback onNotifications;

  @override
  Widget build(BuildContext context) {
    final firstName = name.trim().split(RegExp(r'\s+')).first;
    return Row(
      children: [
        GlassIconButton(
          icon: Icons.menu_rounded,
          tooltip: 'Menu',
          onPressed: onMenu,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Welcome back,',
                style: TextStyle(
                  fontSize: 11.5,
                  color: AppColors.textMuted,
                  letterSpacing: 0.2,
                ),
              ),
              Text(
                firstName.isEmpty ? 'Driver' : firstName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.5,
                ),
              ),
            ],
          ),
        ),
        GlassIconButton(
          icon: Icons.notifications_none_rounded,
          tooltip: 'Notifications',
          onPressed: onNotifications,
          badgeCount: unread,
        ),
        const SizedBox(width: 9),
        GestureDetector(
          onTap: onProfile,
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppColors.premiumGradient,
              border: Border.all(color: Colors.white, width: 1.6),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.24),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Center(
              child: Text(
                initials,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 13.5,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _AiInsightCard extends StatelessWidget {
  const _AiInsightCard({
    required this.insight,
    required this.highRisk,
    required this.total,
    required this.onRun,
    required this.running,
  });

  final String insight;
  final int highRisk;
  final int total;
  final VoidCallback? onRun;
  final bool running;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(18),
      borderRadius: 26,
      gradient: const LinearGradient(
        colors: [Color(0xC9EAF3FF), Color(0x99F3EDFF), Color(0xCCFFFFFF)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(13),
                  gradient: AppColors.premiumGradient,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.22),
                      blurRadius: 14,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Icon(
                  running ? Icons.sync_rounded : Icons.auto_awesome_rounded,
                  color: Colors.white,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'AI Claim Intelligence',
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                ),
              ),
              if (highRisk > 0)
                InfoPill(
                  text: '$highRisk flagged',
                  icon: Icons.gpp_maybe_rounded,
                  color: AppColors.warning,
                  compact: true,
                )
              else
                const InfoPill(
                  text: 'All clear',
                  icon: Icons.verified_user_rounded,
                  color: AppColors.success,
                  compact: true,
                ),
            ],
          ),
          const SizedBox(height: 13),
          Text(
            insight.isEmpty
                ? 'Your AI insights will appear here after your first claim is assessed.'
                : insight,
            style: const TextStyle(
              fontSize: 12.5,
              height: 1.55,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    const Icon(
                      Icons.radar_rounded,
                      size: 13,
                      color: AppColors.textMuted,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        total == 0
                            ? 'No claims to analyse yet'
                            : '$total claims monitored',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 38,
                child: FilledButton.icon(
                  onPressed: onRun,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 38),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  icon: running
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.bolt_rounded, size: 17),
                  label: Text(running ? 'Running…' : 'Run pipeline'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'AI results are decision support only and require human review.',
            style: TextStyle(
              fontSize: 9.5,
              color: AppColors.textMuted,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.stats});

  final ClaimStats stats;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: StatCard(
                label: 'Total claims',
                value: '${stats.totalClaims}',
                icon: Icons.folder_copy_rounded,
                accent: AppColors.primary,
                caption: 'ALL',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: StatCard(
                label: 'Active claims',
                value: '${stats.pendingClaims}',
                icon: Icons.pending_actions_rounded,
                accent: AppColors.cyan,
                caption: 'LIVE',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: StatCard(
                label: 'Approved',
                value: '${stats.approvedClaims}',
                icon: Icons.verified_rounded,
                accent: AppColors.success,
                caption: stats.approvalRate > 0
                    ? '${stats.approvalRate.toStringAsFixed(0)}% rate'
                    : null,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: StatCard(
                label: 'High risk flags',
                value: '${stats.highRiskClaims}',
                icon: Icons.gpp_maybe_rounded,
                accent: AppColors.danger,
                caption: 'REVIEW',
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({
    required this.onNewClaim,
    required this.onAssistant,
    required this.onPipeline,
    required this.onClaims,
  });

  final VoidCallback onNewClaim;
  final VoidCallback onAssistant;
  final VoidCallback? onPipeline;
  final VoidCallback onClaims;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _QuickAction(
                icon: Icons.add_circle_outline_rounded,
                label: 'New claim',
                subtitle: 'Start a submission',
                accent: AppColors.primary,
                onTap: onNewClaim,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _QuickAction(
                icon: Icons.auto_awesome_rounded,
                label: 'AI assistant',
                subtitle: 'Ask anything',
                accent: AppColors.purple,
                onTap: onAssistant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _QuickAction(
                icon: Icons.bolt_rounded,
                label: 'Run AI pipeline',
                subtitle: 'Analyse a claim',
                accent: AppColors.warning,
                onTap: onPipeline,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _QuickAction(
                icon: Icons.folder_open_rounded,
                label: 'My claims',
                subtitle: 'Track progress',
                accent: AppColors.mint,
                onTap: onClaims,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final Color accent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            color: Colors.white.withValues(alpha: 0.58),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.9),
              width: 1.1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  color: accent.withValues(alpha: 0.13),
                ),
                child: Icon(icon, color: accent, size: 19),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 9.5,
                        color: AppColors.textMuted,
                      ),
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

class _MonthlyChart extends StatelessWidget {
  const _MonthlyChart({required this.data});

  final List<MonthlyCount> data;

  @override
  Widget build(BuildContext context) {
    if (data.isEmpty) {
      return GlassCard(
        padding: const EdgeInsets.symmetric(vertical: 26),
        child: const Center(
          child: Text(
            'No monthly activity to display yet.',
            style: TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
        ),
      );
    }
    final maxCount = data
        .map((item) => item.count)
        .reduce((a, b) => a > b ? a : b);
    final maxY = (maxCount < 4 ? 4 : maxCount + 1).toDouble();
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(14, 20, 14, 10),
      borderRadius: 26,
      child: SizedBox(
        height: 158,
        child: BarChart(
          BarChartData(
            maxY: maxY,
            alignment: BarChartAlignment.spaceAround,
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              horizontalInterval: (maxY / 3).clamp(1, maxY),
              getDrawingHorizontalLine: (value) =>
                  const FlLine(color: AppColors.outlineSoft, strokeWidth: 1),
            ),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              rightTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              leftTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 26,
                  getTitlesWidget: (value, meta) {
                    final index = value.toInt();
                    if (index < 0 || index >= data.length) {
                      return const SizedBox.shrink();
                    }
                    return Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        AppFormat.monthLabel(data[index].month),
                        style: const TextStyle(
                          fontSize: 9.5,
                          color: AppColors.textMuted,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            barTouchData: BarTouchData(
              enabled: true,
              touchTooltipData: BarTouchTooltipData(
                getTooltipColor: (_) => Colors.white,
                getTooltipItem: (group, groupIndex, rod, rodIndex) =>
                    BarTooltipItem(
                      '${data[group.x].count} claims\n${AppFormat.monthLabel(data[group.x].month)}',
                      const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
              ),
            ),
            barGroups: [
              for (var i = 0; i < data.length; i++)
                BarChartGroupData(
                  x: i,
                  barRods: [
                    BarChartRodData(
                      toY: data[i].count.toDouble(),
                      width: 16,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(7),
                      ),
                      gradient: const LinearGradient(
                        colors: [AppColors.primary, AppColors.sky],
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                      ),
                      backDrawRodData: BackgroundBarChartRodData(
                        show: true,
                        toY: maxY,
                        color: AppColors.outlineSoft.withValues(alpha: 0.45),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecentClaimTile extends StatelessWidget {
  const _RecentClaimTile({required this.summary, required this.onTap});

  final ClaimSummary summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final statusColor = AppColors.statusColor(summary.status);
    return GlassCard(
      padding: const EdgeInsets.all(14),
      borderRadius: 20,
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(13),
              color: statusColor.withValues(alpha: 0.12),
              border: Border.all(color: statusColor.withValues(alpha: 0.18)),
            ),
            child: Icon(Icons.shield_rounded, color: statusColor, size: 21),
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
                        summary.claimReference,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    StatusChip(
                      status: summary.status,
                      label: summary.statusLabel,
                      compact: true,
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  '${summary.vehicleModel ?? summary.vehicleRegistration} · ${AppFormat.date(summary.createdAt)}',
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: AppColors.textMuted,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(5),
                        child: LinearProgressIndicator(
                          value: (summary.progressPercent / 100).clamp(0, 1),
                          minHeight: 4,
                          backgroundColor: AppColors.outlineSoft,
                          valueColor: AlwaysStoppedAnimation(statusColor),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${summary.progressPercent}%',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                        color: statusColor,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (summary.estimatedRepairCost != null) ...[
            const SizedBox(width: 10),
            Text(
              AppFormat.compactCurrency(summary.estimatedRepairCost),
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.mint,
              ),
            ),
          ],
          const SizedBox(width: 2),
          const Icon(
            Icons.chevron_right_rounded,
            size: 17,
            color: AppColors.textMuted,
          ),
        ],
      ),
    );
  }
}
