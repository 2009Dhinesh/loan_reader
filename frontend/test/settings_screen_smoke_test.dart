import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:claimshield_ai/providers/app_session.dart';
import 'package:claimshield_ai/screens/settings/settings_screen.dart';
import 'package:claimshield_ai/services/storage.dart';
import 'package:claimshield_ai/theme/app_theme.dart';

void main() {
  testWidgets('settings screen renders its sections', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final storage = await AppStorage.create();
    final session = AppSession(storage);

    await tester.pumpWidget(
      ChangeNotifierProvider<AppSession>.value(
        value: session,
        child: MaterialApp(theme: AppTheme.light, home: const SettingsScreen()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Settings'), findsWidgets);
    expect(find.text('API server'), findsOneWidget);
    expect(find.text('Appearance'), findsOneWidget);
  });
}
