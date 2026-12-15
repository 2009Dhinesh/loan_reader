import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import 'animated_background.dart';

/// Standard page shell with the pastel backdrop and a transparent scaffold.
class PremiumScaffold extends StatelessWidget {
  const PremiumScaffold({
    super.key,
    required this.body,
    this.title,
    this.subtitle,
    this.actions,
    this.showBack = true,
    this.floatingActionButton,
    this.bottomNavigationBar,
    this.drawer,
    this.safeArea = true,
    this.resizeToAvoidBottomInset = true,
    this.showGrid = true,
    this.padding = EdgeInsets.zero,
  });

  final Widget body;
  final String? title;
  final String? subtitle;
  final List<Widget>? actions;
  final bool showBack;
  final Widget? floatingActionButton;
  final Widget? bottomNavigationBar;
  final Widget? drawer;
  final bool safeArea;
  final bool resizeToAvoidBottomInset;
  final bool showGrid;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    return AnimatedBackground(
      showGrid: showGrid,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        resizeToAvoidBottomInset: resizeToAvoidBottomInset,
        extendBody: bottomNavigationBar != null,
        drawer: drawer,
        appBar: title == null
            ? null
            : AppBar(
                automaticallyImplyLeading: false,
                leading: showBack && canPop
                    ? Padding(
                        padding: const EdgeInsets.only(left: 14),
                        child: IconButton(
                          onPressed: () => Navigator.of(context).maybePop(),
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.white.withValues(alpha: 0.62),
                            side: BorderSide(color: Colors.white.withValues(alpha: 0.9)),
                          ),
                          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 17),
                        ),
                      )
                    : null,
                titleSpacing: showBack && canPop ? 4 : 20,
                title: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      title!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w400,
                          color: AppColors.textMuted,
                          letterSpacing: 0.1,
                        ),
                      ),
                  ],
                ),
                actions: actions,
              ),
        body: SafeArea(
          top: title == null,
          bottom: bottomNavigationBar == null,
          child: Padding(padding: padding, child: body),
        ),
        floatingActionButton: floatingActionButton,
      ),
    );
  }
}

/// Frosted hero header used on dashboards and detail screens.
class HeroHeader extends StatelessWidget {
  const HeroHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.leading,
    this.accent = AppColors.primary,
  });

  final String title;
  final String subtitle;
  final Widget? trailing;
  final Widget? leading;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      padding: const EdgeInsets.fromLTRB(18, 16, 16, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(
          colors: [
            Colors.white.withValues(alpha: 0.82),
            accent.withValues(alpha: 0.10),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.9), width: 1.2),
        boxShadow: const [
          BoxShadow(
            color: AppColors.shadow,
            blurRadius: 28,
            offset: Offset(0, 12),
            spreadRadius: -8,
          ),
        ],
      ),
      child: Row(
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 14)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.4,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: AppColors.textMuted, height: 1.4),
                ),
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 10), trailing!],
        ],
      ),
    );
  }
}
