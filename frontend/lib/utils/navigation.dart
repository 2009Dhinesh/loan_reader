import 'package:material_ui/material_ui.dart';

/// Shared futuristic page transition.
Route<T> appRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    transitionDuration: const Duration(milliseconds: 340),
    reverseTransitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (_, _, _) => page,
    transitionsBuilder: (_, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      final offset = Tween<Offset>(
        begin: const Offset(0.06, 0.02),
        end: Offset.zero,
      ).animate(curved);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(position: offset, child: child),
      );
    },
  );
}

void pushScreen(BuildContext context, Widget page) {
  Navigator.of(context).push(appRoute(page));
}

/// Pushes a screen and resolves with its typed result.
Future<T?> pushScreenAsync<T>(BuildContext context, Widget page) {
  return Navigator.of(context).push<T>(appRoute(page));
}

void replaceScreen(BuildContext context, Widget page) {
  Navigator.of(context).pushReplacement(appRoute(page));
}
