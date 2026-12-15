import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/app_session.dart';
import '../screens/ai/ai_modules_screen.dart';
import '../screens/help/about_screen.dart';
import '../screens/help/help_screen.dart';
import '../screens/notifications/notifications_screen.dart';
import '../screens/policies/policies_screen.dart';
import '../screens/settings/settings_screen.dart';
import '../screens/vehicles/vehicles_screen.dart';
import '../theme/app_colors.dart';
import '../utils/navigation.dart';
import '../utils/snackbar.dart';
import 'badges.dart';

/// Signed-in navigation drawer with quick access to every area of the app.
class AppDrawer extends StatelessWidget {
  const AppDrawer({
    super.key,
    required this.onSelectTab,
    required this.onNewClaim,
    this.currentTab = 0,
  });

  final ValueChanged<int> onSelectTab;
  final VoidCallback onNewClaim;
  final int currentTab;

  void _selectTab(BuildContext context, int index) {
    Navigator.of(context).pop();
    onSelectTab(index);
  }

  void _push(BuildContext context, Widget screen) {
    Navigator.of(context).pop();
    pushScreen(context, screen);
  }

  void _startClaim(BuildContext context) {
    Navigator.of(context).pop();
    onNewClaim();
  }

  Future<void> _openNotifications(BuildContext context) async {
    Navigator.of(context).pop();
    await pushScreenAsync(context, const NotificationsScreen());
    if (context.mounted) {
      await context.read<AppSession>().refreshUnreadCount();
    }
  }

  Future<void> _logout(BuildContext context) async {
    final confirmed = await confirmAction(
      context,
      title: 'Sign out',
      message: 'Sign out of ClaimShield AI on this device?',
      confirmLabel: 'Sign out',
      isDestructive: true,
    );
    if (!confirmed || !context.mounted) return;
    Navigator.of(context).pop();
    await context.read<AppSession>().logout();
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<AppSession>();
    final user = session.user;
    return Drawer(
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Color(0xF7FFFFFF),
              Color(0xF2EFF7FF),
              Color(0xF2F4F0FF),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 22, 16, 18),
                child: Row(
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        gradient: AppColors.premiumGradient,
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.electric.withValues(alpha: 0.4),
                            blurRadius: 22,
                          ),
                        ],
                      ),
                      child: const Icon(Icons.shield_moon_rounded, color: Colors.white, size: 28),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ClaimShield AI',
                            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, letterSpacing: -0.3),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Smarter Claims. Faster Settlements.',
                            style: TextStyle(fontSize: 10, color: AppColors.textMuted, letterSpacing: 0.2),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded, size: 20),
                    ),
                  ],
                ),
              ),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  color: Colors.white.withValues(alpha: 0.62),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.9)),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: AppColors.primarySoft,
                      child: Text(
                        user?.initials ?? 'CS',
                        style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.primary),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user?.fullName ?? 'ClaimShield User',
                            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            user?.email ?? '',
                            style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Open profile',
                      onPressed: () => _selectTab(context, 3),
                      icon: const Icon(Icons.chevron_right_rounded, size: 19, color: AppColors.textMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    const _DrawerSectionLabel('CLAIMS'),
                    _DrawerItem(
                      icon: Icons.space_dashboard_rounded,
                      label: 'Dashboard',
                      selected: currentTab == 0,
                      onTap: () => _selectTab(context, 0),
                    ),
                    _DrawerItem(
                      icon: Icons.folder_copy_rounded,
                      label: 'My Claims',
                      selected: currentTab == 1,
                      onTap: () => _selectTab(context, 1),
                    ),
                    _DrawerItem(
                      icon: Icons.add_circle_outline_rounded,
                      label: 'New Claim',
                      onTap: () => _startClaim(context),
                    ),
                    _DrawerItem(
                      icon: Icons.auto_awesome_rounded,
                      label: 'AI Assistant',
                      selected: currentTab == 2,
                      onTap: () => _selectTab(context, 2),
                    ),
                    _DrawerItem(
                      icon: Icons.psychology_alt_rounded,
                      label: 'AI Modules',
                      onTap: () => _push(context, const AiModulesScreen()),
                    ),
                    const _DrawerSectionLabel('GARAGE'),
                    _DrawerItem(
                      icon: Icons.directions_car_filled_rounded,
                      label: 'My Vehicles',
                      onTap: () => _push(context, const VehiclesScreen()),
                    ),
                    _DrawerItem(
                      icon: Icons.policy_rounded,
                      label: 'Insurance Policies',
                      onTap: () => _push(context, const PoliciesScreen()),
                    ),
                    const _DrawerSectionLabel('ACCOUNT'),
                    _DrawerItem(
                      icon: Icons.notifications_rounded,
                      label: 'Notifications',
                      trailing: session.unreadCount > 0 ? CountBadge(count: session.unreadCount) : null,
                      onTap: () => _openNotifications(context),
                    ),
                    _DrawerItem(
                      icon: Icons.person_rounded,
                      label: 'Profile',
                      selected: currentTab == 3,
                      onTap: () => _selectTab(context, 3),
                    ),
                    _DrawerItem(
                      icon: Icons.settings_rounded,
                      label: 'Settings',
                      onTap: () => _push(context, const SettingsScreen()),
                    ),
                    _DrawerItem(
                      icon: Icons.help_outline_rounded,
                      label: 'Help & Support',
                      onTap: () => _push(context, const HelpScreen()),
                    ),
                    _DrawerItem(
                      icon: Icons.info_outline_rounded,
                      label: 'About',
                      onTap: () => _push(context, const AboutScreen()),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              ListTile(
                onTap: () => _logout(context),
                leading: const Icon(Icons.logout_rounded, color: AppColors.danger, size: 21),
                title: const Text(
                  'Sign out',
                  style: TextStyle(color: AppColors.danger, fontWeight: FontWeight.w600, fontSize: 13.5),
                ),
                subtitle: const Text(
                  'Your claims stay safe on the server',
                  style: TextStyle(fontSize: 10, color: AppColors.textMuted),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}

class _DrawerSectionLabel extends StatelessWidget {
  const _DrawerSectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 6),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 9.5,
          letterSpacing: 1.4,
          fontWeight: FontWeight.w800,
          color: AppColors.textMuted,
        ),
      ),
    );
  }
}

class _DrawerItem extends StatelessWidget {
  const _DrawerItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.trailing,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool selected;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.primary : AppColors.textSecondary;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Material(
        color: selected ? AppColors.primarySoft : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(
              children: [
                Icon(icon, size: 19, color: color),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected ? AppColors.primary : AppColors.textSecondary,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
