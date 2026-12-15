import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/claim.dart';
import '../../providers/app_session.dart';
import '../../services/api_exception.dart';
import '../../theme/app_colors.dart';
import '../../utils/navigation.dart';
import '../../widgets/claim_card.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/layout.dart';
import 'claim_detail_screen.dart';
import 'new_claim_screen.dart';

class ClaimsListScreen extends StatefulWidget {
  const ClaimsListScreen({super.key, required this.onOpenDrawer});

  final VoidCallback onOpenDrawer;

  @override
  State<ClaimsListScreen> createState() => _ClaimsListScreenState();
}

class _ClaimsListScreenState extends State<ClaimsListScreen> {
  final _search = TextEditingController();
  final _claims = <Claim>[];
  Timer? _debounce;

  String _status = 'all';
  int _page = 1;
  int _pages = 1;
  int _total = 0;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  static const _filters = <String, String>{
    'all': 'All',
    'pending': 'Active',
    'under_review': 'Under review',
    'approved': 'Approved',
    'rejected': 'Rejected',
  };

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _fetch({bool reset = false}) async {
    if (reset) {
      setState(() {
        _page = 1;
        _pages = 1;
        _error = null;
        _loading = true;
      });
    } else if (_claims.isEmpty) {
      setState(() => _loading = true);
    }
    try {
      final result = await context.read<AppSession>().api.claims(
            page: _page,
            perPage: 20,
            status: _status == 'all' ? null : _status,
            search: _search.text.trim().isEmpty ? null : _search.text.trim(),
          );
      if (!mounted) return;
      setState(() {
        if (reset || _page == 1) {
          _claims
            ..clear()
            ..addAll(result.items);
        } else {
          _claims.addAll(result.items);
        }
        _pages = result.pages;
        _total = result.total;
        _loading = false;
        _error = null;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load your claims.';
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || _page >= _pages) return;
    setState(() => _loadingMore = true);
    _page += 1;
    await _fetch();
    if (mounted) setState(() => _loadingMore = false);
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 380), () {
      _fetch(reset: true);
    });
  }

  void _setStatus(String status) {
    if (_status == status) return;
    setState(() => _status = status);
    _fetch(reset: true);
  }

  Future<void> _openNewClaim() async {
    final created = await Navigator.of(context).push<Claim>(
      MaterialPageRoute(builder: (_) => const NewClaimScreen()),
    );
    if (created == null || !mounted) return;
    await _fetch(reset: true);
    if (!mounted) return;
    pushScreen(context, ClaimDetailScreen(claimId: created.id, initial: created));
  }

  Future<void> _openClaim(Claim claim) async {
    await pushScreenAsync(
      context,
      ClaimDetailScreen(claimId: claim.id, initial: claim),
    );
    if (mounted) _fetch(reset: true);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
            child: Row(
              children: [
                GlassIconButton(
                  onPressed: widget.onOpenDrawer,
                  icon: Icons.menu_rounded,
                  tooltip: 'Menu',
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'My Claims',
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, letterSpacing: -0.5),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Track every claim and AI result',
                        style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(30),
                    color: AppColors.primarySoft,
                    border: Border.all(color: AppColors.primary.withValues(alpha: 0.18)),
                  ),
                  child: Text(
                    '$_total total',
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: TextField(
              controller: _search,
              onChanged: _onSearch,
              textInputAction: TextInputAction.search,
              style: const TextStyle(fontSize: 13.5),
              decoration: InputDecoration(
                hintText: 'Search reference, registration or policy…',
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () {
                          _search.clear();
                          _fetch(reset: true);
                          setState(() {});
                        },
                        icon: const Icon(Icons.close_rounded, size: 18),
                      ),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              children: [
                for (final entry in _filters.entries)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(entry.value),
                      selected: _status == entry.key,
                      onSelected: (_) => _setStatus(entry.key),
                      selectedColor: AppColors.primary,
                      backgroundColor: Colors.white.withValues(alpha: 0.55),
                      side: BorderSide(
                        color: _status == entry.key
                            ? AppColors.primary
                            : Colors.white.withValues(alpha: 0.9),
                      ),
                      labelStyle: TextStyle(
                        fontSize: 11,
                        fontWeight: _status == entry.key ? FontWeight.w600 : FontWeight.w500,
                        color: _status == entry.key ? Colors.white : AppColors.textSecondary,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_loading && _claims.isEmpty) {
      return const AppLoader(message: 'Loading claims…');
    }
    if (_error != null && _claims.isEmpty) {
      return ErrorView(message: _error!, onRetry: () => _fetch(reset: true));
    }
    if (_claims.isEmpty) {
      return EmptyState(
        title: _search.text.isEmpty ? 'No claims found' : 'Nothing matches your search',
        message: _search.text.isEmpty
            ? 'Create your first motor claim and let the AI pipeline help you through it.'
            : 'Try a different reference, registration number or policy number.',
        icon: Icons.folder_open_rounded,
        actionLabel: _search.text.isEmpty ? 'Start a New Claim' : null,
        onAction: _openNewClaim,
      );
    }
    return RefreshIndicator(
      onRefresh: () => _fetch(reset: true),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 120),
        itemCount: _claims.length + (_page < _pages ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          if (index >= _claims.length) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: _loadingMore
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2.4),
                      )
                    : TextButton.icon(
                        onPressed: _loadMore,
                        icon: const Icon(Icons.expand_more_rounded),
                        label: const Text('Load more claims'),
                      ),
              ),
            );
          }
          final claim = _claims[index];
          return ClaimCard(claim: claim, onTap: () => _openClaim(claim));
        },
      ),
    );
  }
}
