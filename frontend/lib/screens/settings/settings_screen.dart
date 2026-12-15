import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../config/app_config.dart';
import '../../models/assistant.dart';
import '../../providers/app_session.dart';
import '../../services/api_exception.dart';
import '../../services/api_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/navigation.dart';
import '../../utils/snackbar.dart';
import '../../widgets/badges.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/layout.dart';
import '../../widgets/premium_scaffold.dart';
import '../help/about_screen.dart';
import '../help/help_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _url;
  HealthInfo? _health;
  String? _healthError;
  bool _checking = false;
  bool _savingNotifications = false;

  @override
  void initState() {
    super.initState();
    _url = TextEditingController(text: context.read<AppSession>().baseUrl);
    _checkConnection(silent: true);
  }

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _checkConnection({bool silent = false}) async {
    final session = context.read<AppSession>();
    final url = _url.text.trim();
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      setState(
        () => _healthError =
            'The API address must start with http:// or https://',
      );
      return;
    }
    if (!silent) setState(() => _checking = true);
    try {
      await session.setBaseUrl(url);
      final health = await session.api.health();
      if (!mounted) return;
      setState(() {
        _health = health;
        _healthError = null;
      });
      try {
        await session.refreshAiStatus();
      } catch (_) {}
      if (!silent && mounted) {
        showAppSnack(
          context,
          'Connected to ${health.service} v${health.version}.',
          isSuccess: true,
        );
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _healthError = error.message;
          _health = null;
        });
        if (!silent) showAppSnack(context, error.message, isError: true);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _healthError = 'Could not reach the server.';
          _health = null;
        });
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _resetUrl() async {
    _url.text = AppConfig.defaultApiBase;
    await _checkConnection();
  }

  Future<void> _saveNotificationPrefs({bool? push, bool? email}) async {
    setState(() => _savingNotifications = true);
    try {
      await context.read<AppSession>().updateProfile({
        'push_notifications': ?push,
        'email_notifications': ?email,
      });
      if (mounted) {
        showAppSnack(
          context,
          'Notification preferences saved.',
          isSuccess: true,
        );
      }
    } on ApiException catch (error) {
      if (mounted) showAppSnack(context, error.message, isError: true);
    } finally {
      if (mounted) setState(() => _savingNotifications = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<AppSession>();
    final user = session.user;
    final ai = session.aiStatus;
    return PremiumScaffold(
      title: 'Settings',
      subtitle: 'Server, appearance and AI status',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 34),
        children: [
          const SectionHeader(
            title: 'API server',
            subtitle: 'Where the app sends requests',
          ),
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _url,
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  style: const TextStyle(fontSize: 13.5),
                  decoration: const InputDecoration(
                    labelText: 'Base API URL',
                    prefixIcon: Icon(Icons.dns_rounded, size: 20),
                    hintText: 'http://127.0.0.1:5000/api',
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    InfoPill(
                      text: 'Device: 127.0.0.1 (adb reverse)',
                      icon: Icons.phone_android_rounded,
                      color: AppColors.cyan,
                      compact: true,
                    ),
                    InfoPill(
                      text: 'Emulator: 10.0.2.2',
                      icon: Icons.computer_rounded,
                      color: AppColors.purple,
                      compact: true,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: GradientButton(
                        label: _checking ? 'Testing…' : 'Save & test',
                        icon: Icons.wifi_tethering_rounded,
                        loading: _checking,
                        height: 46,
                        onPressed: _checking ? null : () => _checkConnection(),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 138,
                      height: 46,
                      child: OutlinedButton(
                        onPressed: _checking ? null : _resetUrl,
                        child: const Text('Reset default'),
                      ),
                    ),
                  ],
                ),
                if (_health != null) ...[
                  const SizedBox(height: 12),
                  _HealthBanner(health: _health!),
                ],
                if (_healthError != null) ...[
                  const SizedBox(height: 12),
                  InfoBanner(
                    title: 'Connection issue',
                    message: _healthError!,
                    icon: Icons.cloud_off_rounded,
                    color: AppColors.danger,
                  ),
                ],
                const SizedBox(height: 12),
                const Text(
                  'On a physical device run "adb reverse tcp:5000 tcp:5000" while the Flask server is running. '
                  'Use your PC LAN IP if reverse tethering is unavailable.',
                  style: TextStyle(
                    fontSize: 10.5,
                    color: AppColors.textMuted,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          const SectionHeader(
            title: 'Appearance',
            subtitle: 'Premium ultra-light glass theme',
          ),
          GlassCard(
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(13),
                    gradient: AppColors.premiumGradient,
                  ),
                  child: const Icon(
                    Icons.light_mode_rounded,
                    size: 18,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Light glass interface',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'ClaimShield AI uses one carefully tuned pastel theme so every screen stays consistent and readable.',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: AppColors.textMuted,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const InfoPill(
                  text: 'ACTIVE',
                  icon: Icons.check_circle_rounded,
                  color: AppColors.success,
                  compact: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          const SectionHeader(
            title: 'Notifications',
            subtitle: 'Control claim alerts',
          ),
          GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Column(
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: user?.pushNotifications ?? true,
                  onChanged: _savingNotifications
                      ? null
                      : (value) => _saveNotificationPrefs(push: value),
                  secondary: const Icon(
                    Icons.notifications_active_rounded,
                    color: AppColors.cyan,
                  ),
                  title: const Text(
                    'In-app notifications',
                    style: TextStyle(fontSize: 13.5),
                  ),
                  subtitle: const Text(
                    'Claim progress and AI review alerts',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: user?.emailNotifications ?? true,
                  onChanged: _savingNotifications
                      ? null
                      : (value) => _saveNotificationPrefs(email: value),
                  secondary: const Icon(
                    Icons.mark_email_read_rounded,
                    color: AppColors.mint,
                  ),
                  title: const Text(
                    'Email notifications',
                    style: TextStyle(fontSize: 13.5),
                  ),
                  subtitle: const Text(
                    'Email copies for important claim events',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          SectionHeader(
            title: 'AI engine status',
            subtitle: 'Transparent view of every module',
            actionLabel: 'Refresh',
            onAction: () async {
              try {
                await session.refreshAiStatus();
                if (!context.mounted) return;
                showAppSnack(context, 'AI status refreshed.', isSuccess: true);
              } on ApiException catch (error) {
                if (context.mounted) {
                  showAppSnack(context, error.message, isError: true);
                }
              }
            },
          ),
          GlassCard(
            child: ai == null
                ? const Row(
                    children: [
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'AI status is unavailable. Check the server connection.',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                    ],
                  )
                : Column(
                    children: [
                      _AiStatusRow(
                        label: 'OCR',
                        status: ai.ocr,
                        icon: Icons.document_scanner_rounded,
                      ),
                      _AiStatusRow(
                        label: 'Image processing',
                        status: ai.imageProcessing,
                        icon: Icons.image_rounded,
                      ),
                      _AiStatusRow(
                        label: 'Damage detection',
                        status: ai.damage,
                        icon: Icons.broken_image_rounded,
                      ),
                      _AiStatusRow(
                        label: 'Fraud detection',
                        status: ai.fraud,
                        icon: Icons.shield_moon_rounded,
                      ),
                      _AiStatusRow(
                        label: 'Assistant',
                        status: ai.assistant,
                        icon: Icons.auto_awesome_rounded,
                        last: true,
                      ),
                      if (ai.demoMode.isNotEmpty && ai.demoMode != 'never') ...[
                        const SizedBox(height: 10),
                        InfoPill(
                          text: 'DEMO MODE: ${ai.demoMode.toUpperCase()}',
                          icon: Icons.science_rounded,
                          color: AppColors.warning,
                          compact: true,
                        ),
                      ],
                    ],
                  ),
          ),
          const SizedBox(height: 8),
          const Text(
            'If a real model or Tesseract binary is unavailable, the server transparently falls back to a clearly labelled demo mode. '
            'AI outputs never replace a human decision.',
            style: TextStyle(
              fontSize: 10.5,
              color: AppColors.textMuted,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 22),
          const SectionHeader(title: 'About the app'),
          GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Column(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  onTap: () => pushScreen(context, const HelpScreen()),
                  leading: const Icon(
                    Icons.help_outline_rounded,
                    color: AppColors.info,
                  ),
                  title: const Text(
                    'Help & support',
                    style: TextStyle(fontSize: 13.5),
                  ),
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: AppColors.textMuted,
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  onTap: () => pushScreen(context, const AboutScreen()),
                  leading: const Icon(
                    Icons.info_outline_rounded,
                    color: AppColors.cyan,
                  ),
                  title: const Text(
                    'About ClaimShield AI',
                    style: TextStyle(fontSize: 13.5),
                  ),
                  subtitle: Text(
                    'Version ${AppConfig.version} · final-year project',
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: AppColors.textMuted,
                    ),
                  ),
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HealthBanner extends StatelessWidget {
  const _HealthBanner({required this.health});

  final HealthInfo health;

  @override
  Widget build(BuildContext context) {
    final ok = health.status == 'ok' || health.status == 'healthy';
    final color = ok ? AppColors.success : AppColors.warning;
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(
            ok ? Icons.cloud_done_rounded : Icons.cloud_sync_rounded,
            color: color,
            size: 20,
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${health.service} · ${health.status.toUpperCase()}',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'v${health.version} · ${health.databaseEngine.toUpperCase()}'
                  '${health.fallbackActive ? ' (fallback)' : ''}'
                  ' · DB ${health.databaseConnected ? 'connected' : 'offline'}',
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AiStatusRow extends StatelessWidget {
  const _AiStatusRow({
    required this.label,
    required this.status,
    required this.icon,
    this.last = false,
  });

  final String label;
  final AiModuleStatus status;
  final IconData icon;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final detail = status.mode == null || status.mode!.isEmpty
        ? status.engine
        : '${status.engine} · ${AppFormatLabelize.value(status.mode!)}';
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  color: AppColors.cyan.withValues(alpha: 0.1),
                ),
                child: Icon(icon, size: 16, color: AppColors.cyan),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      detail,
                      style: const TextStyle(
                        fontSize: 10,
                        color: AppColors.textMuted,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              InfoPill(
                text: status.available ? 'LIVE' : 'FALLBACK',
                color: status.available ? AppColors.success : AppColors.warning,
                compact: true,
              ),
            ],
          ),
        ),
        if (!last) const Divider(height: 1),
      ],
    );
  }
}

class AppFormatLabelize {
  AppFormatLabelize._();

  static String value(String value) {
    return value
        .replaceAll('_', ' ')
        .split(' ')
        .map(
          (word) => word.isEmpty
              ? word
              : '${word[0].toUpperCase()}${word.substring(1)}',
        )
        .join(' ');
  }
}
