import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'config/app_config.dart';
import 'providers/app_session.dart';
import 'screens/auth/login_screen.dart';
import 'screens/home_shell.dart';
import 'screens/onboarding_screen.dart';
import 'screens/splash_screen.dart';
import 'services/storage.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.dark,
      systemNavigationBarDividerColor: Colors.transparent,
    ),
  );
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final storage = await AppStorage.create();
  final session = AppSession(storage);
  runApp(ClaimShieldApp(session: session));
  // Bootstrap after the first frame so the splash animation is visible.
  session.bootstrap();
}

class ClaimShieldApp extends StatelessWidget {
  const ClaimShieldApp({super.key, required this.session});

  final AppSession session;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<AppSession>.value(
      value: session,
      child: Consumer<AppSession>(
        builder: (context, session, _) {
          return MaterialApp(
            // Rebuild the whole navigator when auth changes so a signed-out
            // user can never pop back into a cached signed-in screen.
            key: ValueKey(session.isAuthenticated),
            title: AppConfig.appName,
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            darkTheme: AppTheme.light,
            themeMode: ThemeMode.light,
            home: const _RootGate(),
          );
        },
      ),
    );
  }
}

class _RootGate extends StatelessWidget {
  const _RootGate();

  @override
  Widget build(BuildContext context) {
    final session = context.watch<AppSession>();
    if (session.booting) {
      return const SplashScreen();
    }
    if (!session.onboardingComplete) {
      return const OnboardingScreen();
    }
    if (!session.isAuthenticated) {
      return const LoginScreen();
    }
    return const HomeShell();
  }
}
