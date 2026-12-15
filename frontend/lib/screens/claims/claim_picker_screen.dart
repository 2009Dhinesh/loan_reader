import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/claim.dart';
import '../../providers/app_session.dart';
import '../../services/api_exception.dart';
import '../../widgets/claim_card.dart';
import '../../widgets/layout.dart';
import '../../widgets/premium_scaffold.dart';
import 'new_claim_screen.dart';

/// Presents the user's claims and returns the selected one.
class ClaimPickerScreen extends StatefulWidget {
  const ClaimPickerScreen({super.key, this.title = 'Select a Claim'});

  final String title;

  @override
  State<ClaimPickerScreen> createState() => _ClaimPickerScreenState();
}

class _ClaimPickerScreenState extends State<ClaimPickerScreen> {
  late Future<List<Claim>> _future;

  @override
  void initState() {
    super.initState();
    _future = context.read<AppSession>().api.allClaims();
  }

  void _reload() {
    setState(() => _future = context.read<AppSession>().api.allClaims());
  }

  @override
  Widget build(BuildContext context) {
    return PremiumScaffold(
      title: widget.title,
      subtitle: 'Choose the claim to run AI tools on',
      body: FutureBuilder<List<Claim>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const AppLoader(message: 'Loading your claims…');
          }
          if (snapshot.hasError) {
            final error = snapshot.error;
            return ErrorView(
              message: error is ApiException ? error.message : 'Could not load claims.',
              onRetry: _reload,
            );
          }
          final claims = snapshot.data ?? [];
          if (claims.isEmpty) {
            return EmptyState(
              title: 'No claims yet',
              message: 'Submit your first claim to unlock the AI modules.',
              icon: Icons.shield_outlined,
              actionLabel: 'Start a New Claim',
              onAction: () async {
                final navigator = Navigator.of(context);
                final created = await navigator.push<Claim>(
                  MaterialPageRoute(builder: (_) => const NewClaimScreen()),
                );
                if (created != null && mounted) {
                  navigator.pop(created);
                }
              },
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            itemCount: claims.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final claim = claims[index];
              return ClaimCard(
                claim: claim,
                onTap: () => Navigator.of(context).pop(claim),
              );
            },
          );
        },
      ),
    );
  }
}

Future<Claim?> pickClaim(BuildContext context, {String title = 'Select a Claim'}) {
  return Navigator.of(context).push<Claim>(
    MaterialPageRoute(builder: (_) => ClaimPickerScreen(title: title)),
  );
}
