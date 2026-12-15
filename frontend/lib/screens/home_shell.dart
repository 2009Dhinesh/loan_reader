import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/claim.dart';
import '../providers/app_session.dart';
import '../widgets/animated_background.dart';
import '../widgets/app_bottom_nav.dart';
import '../widgets/app_drawer.dart';
import 'ai/ai_assistant_screen.dart';
import 'claims/claim_detail_screen.dart';
import 'claims/claims_list_screen.dart';
import 'claims/new_claim_screen.dart';
import 'home/dashboard_screen.dart';
import 'profile/profile_screen.dart';

/// Signed-in shell hosting the four primary tabs and the raised New Claim action.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  int _index = 0;
  int _claimsRevision = 0;

  void _openDrawer() => _scaffoldKey.currentState?.openDrawer();

  void _selectTab(int index) {
    if (index == _index) return;
    setState(() => _index = index);
  }

  Future<void> _newClaim() async {
    final created = await Navigator.of(context).push<Claim>(
      MaterialPageRoute(builder: (_) => const NewClaimScreen()),
    );
    if (created == null || !mounted) return;
    setState(() {
      _claimsRevision++;
      _index = 1;
    });
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ClaimDetailScreen(claimId: created.id, initial: created),
      ),
    );
    if (!mounted) return;
    setState(() => _claimsRevision++);
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<AppSession>();
    return AnimatedBackground(
      child: Scaffold(
        key: _scaffoldKey,
        backgroundColor: Colors.transparent,
        drawer: AppDrawer(
          currentTab: _index,
          onSelectTab: _selectTab,
          onNewClaim: _newClaim,
        ),
        body: IndexedStack(
          index: _index,
          children: [
            DashboardScreen(onOpenDrawer: _openDrawer, onSelectTab: _selectTab),
            ClaimsListScreen(
              key: ValueKey('claims-$_claimsRevision'),
              onOpenDrawer: _openDrawer,
            ),
            AiAssistantScreen(onOpenDrawer: _openDrawer),
            ProfileScreen(onOpenDrawer: _openDrawer),
          ],
        ),
        bottomNavigationBar: AppBottomNav(
          currentIndex: _index,
          onSelect: _selectTab,
          onNewClaim: _newClaim,
          unreadCount: session.unreadCount,
        ),
      ),
    );
  }
}
