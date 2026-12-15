import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/notification.dart';
import '../../providers/app_session.dart';
import '../../services/api_exception.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../utils/navigation.dart';
import '../../utils/snackbar.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/layout.dart';
import '../../widgets/premium_scaffold.dart';
import '../claims/claim_detail_screen.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<AppNotification> _items = [];
  bool _loading = true;
  bool _unreadOnly = false;
  String? _error;
  int _unread = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool showLoader = true}) async {
    if (showLoader) setState(() => _loading = true);
    try {
      final page = await context.read<AppSession>().api.notifications(
            perPage: 100,
            unreadOnly: _unreadOnly,
          );
      if (!mounted) return;
      setState(() {
        _items = page.items;
        _unread = page.unreadCount;
        _loading = false;
        _error = null;
      });
      context.read<AppSession>().setUnreadCount(page.unreadCount);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load notifications.';
        _loading = false;
      });
    }
  }

  void _toggleFilter() {
    setState(() => _unreadOnly = !_unreadOnly);
    _load();
  }

  Future<void> _markAllRead() async {
    if (_unread == 0) return;
    try {
      await context.read<AppSession>().api.markAllRead();
      if (!mounted) return;
      showAppSnack(context, 'All notifications marked as read.', isSuccess: true);
      await _load(showLoader: false);
    } on ApiException catch (error) {
      if (mounted) showAppSnack(context, error.message, isError: true);
    }
  }

  Future<void> _clearAll() async {
    if (_items.isEmpty) return;
    final confirmed = await confirmAction(
      context,
      title: 'Clear notifications',
      message: 'Delete every notification? This cannot be undone.',
      confirmLabel: 'Clear all',
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      await context.read<AppSession>().api.clearNotifications();
      if (!mounted) return;
      showAppSnack(context, 'Notifications cleared.', isSuccess: true);
      await _load(showLoader: false);
    } on ApiException catch (error) {
      if (mounted) showAppSnack(context, error.message, isError: true);
    }
  }

  Future<void> _delete(AppNotification item) async {
    try {
      await context.read<AppSession>().api.deleteNotification(item.id);
      if (!mounted) return;
      setState(() {
        _items = _items.where((entry) => entry.id != item.id).toList();
        if (!item.isRead && _unread > 0) _unread--;
      });
      context.read<AppSession>().setUnreadCount(_unread);
      showAppSnack(context, 'Notification deleted.', isSuccess: true);
    } on ApiException catch (error) {
      if (mounted) {
        showAppSnack(context, error.message, isError: true);
        await _load(showLoader: false);
      }
    }
  }

  Future<void> _markRead(AppNotification item) async {
    if (item.isRead) return;
    try {
      await context.read<AppSession>().api.markRead(item.id);
      if (!mounted) return;
      setState(() {
        _items = [
          for (final entry in _items)
            if (entry.id == item.id)
              AppNotification(
                id: entry.id,
                claimId: entry.claimId,
                claimReference: entry.claimReference,
                title: entry.title,
                message: entry.message,
                type: entry.type,
                isRead: true,
                createdAt: entry.createdAt,
              )
            else
              entry,
        ];
        if (_unread > 0) _unread--;
      });
      context.read<AppSession>().setUnreadCount(_unread);
    } catch (_) {}
  }

  Future<void> _open(AppNotification item) async {
    await _markRead(item);
    if (!mounted || item.claimId == null) return;
    try {
      final claim = await context.read<AppSession>().api.claim(item.claimId!);
      if (!mounted) return;
      await pushScreenAsync(
        context,
        ClaimDetailScreen(claimId: claim.id, initial: claim),
      );
      if (mounted) await _load(showLoader: false);
    } on ApiException catch (error) {
      if (mounted) showAppSnack(context, error.message, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PremiumScaffold(
      title: 'Notifications',
      subtitle: _unread == 0 ? 'You are all caught up' : '$_unread unread update(s)',
      actions: [
        IconButton(
          tooltip: _unreadOnly ? 'Show all notifications' : 'Show unread only',
          onPressed: _toggleFilter,
          icon: Icon(
            _unreadOnly ? Icons.mark_email_unread_rounded : Icons.filter_alt_rounded,
            size: 21,
            color: _unreadOnly ? AppColors.cyan : null,
          ),
        ),
        IconButton(
          tooltip: 'Mark all as read',
          onPressed: _unread == 0 ? null : _markAllRead,
          icon: const Icon(Icons.done_all_rounded, size: 21),
        ),
        IconButton(
          tooltip: 'Clear all',
          onPressed: _items.isEmpty ? null : _clearAll,
          icon: const Icon(Icons.delete_sweep_rounded, size: 21),
        ),
      ],
      body: RefreshIndicator(
        onRefresh: () => _load(showLoader: false),
        child: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading && _items.isEmpty) {
      return const AppLoader(message: 'Loading notifications…');
    }
    if (_error != null && _items.isEmpty) {
      return ErrorView(message: _error!, onRetry: () => _load());
    }
    if (_items.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 40),
          EmptyState(
            title: _unreadOnly ? 'No unread notifications' : 'No notifications yet',
            message: _unreadOnly
                ? 'You have read every update. Switch back to see the full history.'
                : 'Claim progress, AI review flags and password alerts will appear here.',
            icon: Icons.notifications_none_rounded,
            actionLabel: _unreadOnly ? 'Show all' : null,
            onAction: _unreadOnly ? _toggleFilter : null,
          ),
        ],
      );
    }
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      itemCount: _items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 9),
      itemBuilder: (context, index) {
        final item = _items[index];
        return Dismissible(
          key: ValueKey(item.id),
          direction: DismissDirection.endToStart,
          onDismissed: (_) => _delete(item),
          background: Container(
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 22),
            decoration: BoxDecoration(
              color: AppColors.danger.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.danger.withValues(alpha: 0.35)),
            ),
            child: const Icon(Icons.delete_outline_rounded, color: AppColors.danger),
          ),
          child: _NotificationTile(
            item: item,
            onTap: () => _open(item),
          ),
        );
      },
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.item, required this.onTap});

  final AppNotification item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = _colorFor(item.type);
    return GlassCard(
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      borderColor: item.isRead ? null : color.withValues(alpha: 0.34),
      gradient: item.isRead
          ? null
          : LinearGradient(
              colors: [
                color.withValues(alpha: 0.14),
                Colors.white.withValues(alpha: 0.72),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(11),
              color: color.withValues(alpha: 0.14),
              border: Border.all(color: color.withValues(alpha: 0.28)),
            ),
            child: Icon(_iconFor(item.type), size: 18, color: color),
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
                        item.title,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: item.isRead ? FontWeight.w600 : FontWeight.w800,
                          color: item.isRead ? AppColors.textSecondary : AppColors.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (!item.isRead)
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: color,
                          boxShadow: [
                            BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 6),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  item.message,
                  style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted, height: 1.4),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 7),
                Row(
                  children: [
                    Text(
                      AppFormat.timeAgo(item.createdAt),
                      style: const TextStyle(fontSize: 9.5, color: AppColors.textMuted),
                    ),
                    if (item.claimReference != null && item.claimReference!.isNotEmpty) ...[
                      const SizedBox(width: 10),
                      Icon(Icons.folder_rounded, size: 11, color: AppColors.textMuted),
                      const SizedBox(width: 3),
                      Flexible(
                        child: Text(
                          item.claimReference!,
                          style: const TextStyle(fontSize: 9.5, color: AppColors.textMuted),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                    const Spacer(),
                    if (item.claimId != null)
                      const Icon(Icons.chevron_right_rounded, size: 16, color: AppColors.textMuted),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static Color _colorFor(String type) {
    switch (type) {
      case 'success':
        return AppColors.success;
      case 'warning':
        return AppColors.warning;
      case 'error':
        return AppColors.danger;
      default:
        return AppColors.cyan;
    }
  }

  static IconData _iconFor(String type) {
    switch (type) {
      case 'success':
        return Icons.check_circle_rounded;
      case 'warning':
        return Icons.warning_amber_rounded;
      case 'error':
        return Icons.error_rounded;
      default:
        return Icons.info_rounded;
    }
  }
}
