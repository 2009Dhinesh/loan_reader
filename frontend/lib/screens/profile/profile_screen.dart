import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../config/app_config.dart';
import '../../models/notification.dart';
import '../../providers/app_session.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../utils/navigation.dart';
import '../../utils/snackbar.dart';
import '../../widgets/badges.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/layout.dart';
import '../help/about_screen.dart';
import '../help/help_screen.dart';
import '../notifications/notifications_screen.dart';
import '../policies/policies_screen.dart';
import '../settings/settings_screen.dart';
import '../vehicles/vehicles_screen.dart';
import 'change_password_screen.dart';
import 'edit_profile_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.onOpenDrawer});

  final VoidCallback onOpenDrawer;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late Future<ClaimStats> _stats;

  @override
  void initState() {
    super.initState();
    _stats = _loadStats();
  }

  Future<ClaimStats> _loadStats() async {
    final session = context.read<AppSession>();
    final stats = await session.api.dashboard();
    session.setUnreadCount(stats.unreadNotifications);
    return stats;
  }

  Future<void> _refresh() async {
    setState(() => _stats = _loadStats());
    await _stats;
  }

  Future<void> _logout() async {
    final confirmed = await confirmAction(
      context,
      title: 'Sign out',
      message: 'Sign out of ClaimShield AI on this device?',
      confirmLabel: 'Sign out',
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;
    await context.read<AppSession>().logout();
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<AppSession>();
    final user = session.user;
    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 120),
          children: [
            Row(
              children: [
                GlassIconButton(
                  onPressed: widget.onOpenDrawer,
                  icon: Icons.menu_rounded,
                  tooltip: 'Menu',
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Profile',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, letterSpacing: -0.5),
                  ),
                ),
                GlassIconButton(
                  onPressed: () async {
                    await pushScreenAsync(context, const NotificationsScreen());
                    if (mounted) await session.refreshUnreadCount();
                  },
                  icon: Icons.notifications_none_rounded,
                  tooltip: 'Notifications',
                ),
              ],
            ),
            const SizedBox(height: 8),
            _ProfileHero(
              name: user?.fullName ?? 'ClaimShield User',
              email: user?.email ?? '—',
              initials: user?.initials ?? 'CS',
              phone: user?.phone,
              location: user?.location ?? 'India',
              memberSince: user?.createdAt,
              onEdit: () => pushScreen(context, const EditProfileScreen()),
            ),
            const SizedBox(height: 16),
            FutureBuilder<ClaimStats>(
              future: _stats,
              builder: (context, snapshot) {
                final stats = snapshot.data;
                return _StatsStrip(stats: stats, loading: snapshot.connectionState == ConnectionState.waiting);
              },
            ),
            const SizedBox(height: 20),
            GlassCard(
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(11),
                      color: AppColors.primarySoft,
                    ),
                    child: const Icon(Icons.light_mode_rounded, size: 18, color: AppColors.primary),
                  ),
                  const SizedBox(width: 11),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Appearance', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                        SizedBox(height: 2),
                        Text(
                          'Premium ultra-light glass theme',
                          style: TextStyle(fontSize: 10.5, color: AppColors.textMuted),
                        ),
                      ],
                    ),
                  ),
                  const InfoPill(
                    text: 'LIGHT',
                    icon: Icons.check_circle_rounded,
                    color: AppColors.success,
                    compact: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const SectionHeader(title: 'Account'),
            _MenuTile(
              icon: Icons.person_outline_rounded,
              accent: AppColors.electric,
              title: 'Edit profile',
              subtitle: 'Name, phone, address and location',
              onTap: () => pushScreen(context, const EditProfileScreen()),
            ),
            _MenuTile(
              icon: Icons.lock_outline_rounded,
              accent: AppColors.cyan,
              title: 'Change password',
              subtitle: 'Keep your account secure',
              onTap: () => pushScreen(context, const ChangePasswordScreen()),
            ),
            const SectionHeader(title: 'Garage'),
            _MenuTile(
              icon: Icons.directions_car_filled_rounded,
              accent: AppColors.mint,
              title: 'My vehicles',
              subtitle: 'Saved cars, bikes and registrations',
              onTap: () => pushScreen(context, const VehiclesScreen()),
            ),
            _MenuTile(
              icon: Icons.policy_rounded,
              accent: AppColors.purple,
              title: 'Insurance policies',
              subtitle: 'Coverage, validity and linked vehicles',
              onTap: () => pushScreen(context, const PoliciesScreen()),
            ),
            const SectionHeader(title: 'Activity & app'),
            _MenuTile(
              icon: Icons.notifications_rounded,
              accent: AppColors.pink,
              title: 'Notifications',
              subtitle: 'Claim updates and AI alerts',
              trailing: session.unreadCount > 0
                  ? Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.danger,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${session.unreadCount}',
                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Colors.white),
                      ),
                    )
                  : null,
              onTap: () async {
                await pushScreenAsync(context, const NotificationsScreen());
                if (mounted) await session.refreshUnreadCount();
              },
            ),
            _MenuTile(
              icon: Icons.settings_rounded,
              accent: AppColors.textSecondary,
              title: 'Settings',
              subtitle: 'API server, theme and AI status',
              onTap: () => pushScreen(context, const SettingsScreen()),
            ),
            _MenuTile(
              icon: Icons.help_outline_rounded,
              accent: AppColors.info,
              title: 'Help & support',
              subtitle: 'FAQs, contact and demo guide',
              onTap: () => pushScreen(context, const HelpScreen()),
            ),
            _MenuTile(
              icon: Icons.info_outline_rounded,
              accent: AppColors.cyan,
              title: 'About ClaimShield',
              subtitle: 'Version ${AppConfig.version} · academic project',
              onTap: () => pushScreen(context, const AboutScreen()),
            ),
            const SizedBox(height: 16),
            GlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              borderColor: AppColors.danger.withValues(alpha: 0.3),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                onTap: _logout,
                leading: Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(11),
                    color: AppColors.danger.withValues(alpha: 0.12),
                  ),
                  child: const Icon(Icons.logout_rounded, color: AppColors.danger, size: 19),
                ),
                title: const Text(
                  'Sign out',
                  style: TextStyle(color: AppColors.danger, fontWeight: FontWeight.w700, fontSize: 14),
                ),
                subtitle: const Text(
                  'Your claims stay safe on the server',
                  style: TextStyle(fontSize: 10.5, color: AppColors.textMuted),
                ),
                trailing: const Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.textMuted),
              ),
            ),
            const SizedBox(height: 18),
            const Center(
              child: Text(
                'ClaimShield AI · Final-year project demo',
                style: TextStyle(fontSize: 10.5, color: AppColors.textMuted),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

class _ProfileHero extends StatelessWidget {
  const _ProfileHero({
    required this.name,
    required this.email,
    required this.initials,
    required this.location,
    required this.onEdit,
    this.phone,
    this.memberSince,
  });

  final String name;
  final String email;
  final String initials;
  final String location;
  final String? phone;
  final DateTime? memberSince;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(20),
      gradient: LinearGradient(
        colors: [
          AppColors.electric.withValues(alpha: 0.24),
          AppColors.purple.withValues(alpha: 0.1),
          AppColors.cyan.withValues(alpha: 0.04),
        ],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: AppColors.premiumGradient,
                  boxShadow: [
                    BoxShadow(color: AppColors.electric.withValues(alpha: 0.4), blurRadius: 22),
                  ],
                ),
                child: Center(
                  child: Text(
                    initials,
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, letterSpacing: -0.3),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      email,
                      style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 7),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _Tag(icon: Icons.verified_user_rounded, label: 'Verified account', color: AppColors.success),
                        _Tag(icon: Icons.location_on_rounded, label: location, color: AppColors.cyan),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Edit profile',
                onPressed: onEdit,
                icon: const Icon(Icons.edit_rounded, size: 19, color: AppColors.cyan),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _Info(
                  icon: Icons.phone_rounded,
                  label: 'Phone',
                  value: (phone == null || phone!.isEmpty) ? 'Not added' : phone!,
                ),
              ),
              Container(width: 1, height: 34, color: AppColors.outlineSoft),
              Expanded(
                child: _Info(
                  icon: Icons.calendar_month_rounded,
                  label: 'Member since',
                  value: AppFormat.date(memberSince, fallback: 'New member'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.icon, required this.label, required this.color});

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: color)),
        ],
      ),
    );
  }
}

class _Info extends StatelessWidget {
  const _Info({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppColors.textMuted),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 9.5, color: AppColors.textMuted)),
              Text(
                value,
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatsStrip extends StatelessWidget {
  const _StatsStrip({required this.stats, required this.loading});

  final ClaimStats? stats;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      child: Row(
        children: [
          _Stat(
            label: 'Total claims',
            value: loading ? '…' : '${stats?.totalClaims ?? 0}',
            color: AppColors.electric,
            icon: Icons.folder_copy_rounded,
          ),
          _divider(),
          _Stat(
            label: 'Approved',
            value: loading ? '…' : '${stats?.approvedClaims ?? 0}',
            color: AppColors.success,
            icon: Icons.verified_rounded,
          ),
          _divider(),
          _Stat(
            label: 'In review',
            value: loading ? '…' : '${stats?.underReviewClaims ?? 0}',
            color: AppColors.warning,
            icon: Icons.manage_search_rounded,
          ),
          _divider(),
          _Stat(
            label: 'Flagged',
            value: loading ? '…' : '${stats?.highRiskClaims ?? 0}',
            color: AppColors.danger,
            icon: Icons.gpp_maybe_rounded,
          ),
        ],
      ),
    );
  }

  Widget _divider() => Container(width: 1, height: 34, color: AppColors.outlineSoft);
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, required this.color, required this.icon});

  final String label;
  final String value;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: color, size: 17),
          const SizedBox(height: 5),
          Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: color)),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 9, color: AppColors.textMuted),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailing,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        onTap: onTap,
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(11),
                color: accent.withValues(alpha: 0.13),
                border: Border.all(color: accent.withValues(alpha: 0.25)),
              ),
              child: Icon(icon, size: 18, color: accent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            ?trailing,
            const SizedBox(width: 6),
            const Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }
}
