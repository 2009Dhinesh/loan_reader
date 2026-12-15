import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/assistant.dart';
import '../../models/claim.dart';
import '../../providers/app_session.dart';
import '../../services/api_exception.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../utils/snackbar.dart';
import '../../widgets/badges.dart';
import '../../widgets/glass_card.dart';
import '../claims/claim_picker_screen.dart';

class AiAssistantScreen extends StatefulWidget {
  const AiAssistantScreen({super.key, required this.onOpenDrawer});

  final VoidCallback onOpenDrawer;

  @override
  State<AiAssistantScreen> createState() => _AiAssistantScreenState();
}

class _AiAssistantScreenState extends State<AiAssistantScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _messages = <ChatMessage>[];
  final _suggestions = <String>[];

  Claim? _contextClaim;
  bool _sending = false;
  String _mode = 'rule_based';
  String _disclaimer = '';

  static const _starterSuggestions = [
    'What documents do I need for a claim?',
    'How is my repair cost estimated?',
    'What does high fraud risk mean?',
    'How long does a claim take?',
  ];

  @override
  void initState() {
    super.initState();
    _messages.add(
      ChatMessage(
        text:
            'Hi, I am your ClaimShield assistant. I can explain the claim process, required documents, AI results and next steps. '
            'Pick a claim below for answers specific to that claim, or ask me anything about motor insurance.',
        isUser: false,
      ),
    );
    _suggestions.addAll(_starterSuggestions);
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _input.text).trim();
    if (text.isEmpty || _sending) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _messages.add(ChatMessage(text: text, isUser: true));
      _suggestions.clear();
      _sending = true;
      _input.clear();
    });
    _scrollToBottom();
    try {
      final reply = await context.read<AppSession>().api.chat(
            text,
            claimId: _contextClaim?.id,
          );
      if (!mounted) return;
      setState(() {
        _messages.add(
          ChatMessage(
            text: reply.reply,
            isUser: false,
            suggestions: reply.suggestions,
          ),
        );
        _suggestions
          ..clear()
          ..addAll(reply.suggestions);
        _mode = reply.mode;
        _disclaimer = reply.disclaimer;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _messages.add(
          ChatMessage(
            text: 'I could not reach the assistant: ${error.message}',
            isUser: false,
          ),
        );
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _messages.add(
          ChatMessage(
            text: 'I could not reach the assistant right now. Please check your connection and try again.',
            isUser: false,
          ),
        );
      });
    } finally {
      if (mounted) {
        setState(() => _sending = false);
        _scrollToBottom();
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent + 120,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    });
  }

  Future<void> _pickContext() async {
    final claim = await pickClaim(context, title: 'Assistant claim context');
    if (claim != null && mounted) {
      setState(() => _contextClaim = claim);
      showAppSnack(context, 'Assistant is now focused on ${claim.claimReference}.', isSuccess: true);
    }
  }

  void _newChat() {
    setState(() {
      _messages
        ..clear()
        ..add(
          ChatMessage(
            text:
                'New conversation started. Ask me about documents, AI results, fraud checks, repair estimates or the claim timeline.',
            isUser: false,
          ),
        );
      _suggestions
        ..clear()
        ..addAll(_starterSuggestions);
      _mode = 'rule_based';
      _disclaimer = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 10, 12, 4),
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
                        'AI Assistant',
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, letterSpacing: -0.5),
                      ),
                      Text(
                        'Claims guidance, instantly',
                        style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                      ),
                    ],
                  ),
                ),
                GlassIconButton(
                  onPressed: _newChat,
                  icon: Icons.add_comment_rounded,
                  tooltip: 'New chat',
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: GlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
              onTap: _pickContext,
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      color: AppColors.primarySoft,
                    ),
                    child: const Icon(Icons.link_rounded, color: AppColors.primary, size: 17),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _contextClaim == null ? 'General assistant' : 'Focused on ${_contextClaim!.claimReference}',
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          _contextClaim == null
                              ? 'Tap to attach a claim for tailored answers'
                              : '${_contextClaim!.vehicleTitle} · ${_contextClaim!.statusLabel}',
                          style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  if (_contextClaim != null)
                    InkWell(
                      onTap: () => setState(() => _contextClaim = null),
                      borderRadius: BorderRadius.circular(20),
                      child: const Padding(
                        padding: EdgeInsets.all(6),
                        child: Icon(Icons.close_rounded, size: 17, color: AppColors.textMuted),
                      ),
                    )
                  else
                    const Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.textMuted),
                ],
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              itemCount: _messages.length + (_sending ? 1 : 0),
              itemBuilder: (context, index) {
                if (index >= _messages.length) {
                  return const _TypingBubble();
                }
                return _MessageBubble(message: _messages[index]);
              },
            ),
          ),
          if (_suggestions.isNotEmpty)
            SizedBox(
              height: 38,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  for (final suggestion in _suggestions)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        onPressed: _sending ? null : () => _send(suggestion),
                        avatar: const Icon(Icons.auto_awesome_rounded, size: 14, color: AppColors.primary),
                        label: Text(suggestion, style: const TextStyle(fontSize: 11.5)),
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.74),
              border: const Border(top: BorderSide(color: AppColors.outlineSoft)),
            ),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _input,
                        minLines: 1,
                        maxLines: 4,
                        textCapitalization: TextCapitalization.sentences,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _send(),
                        style: const TextStyle(fontSize: 13.5),
                        decoration: InputDecoration(
                          hintText: _contextClaim == null
                              ? 'Ask about claims, documents or AI results…'
                              : 'Ask about ${_contextClaim!.claimReference}…',
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    GestureDetector(
                      onTap: _sending ? null : () => _send(),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: _sending ? null : AppColors.primaryGradient,
                          color: _sending ? AppColors.outlineSoft : null,
                          boxShadow: _sending
                              ? null
                              : [
                                  BoxShadow(
                                    color: AppColors.electric.withValues(alpha: 0.4),
                                    blurRadius: 16,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                        ),
                        child: _sending
                            ? const Padding(
                                padding: EdgeInsets.all(14),
                                child: CircularProgressIndicator(strokeWidth: 2.2),
                              )
                            : const Icon(Icons.send_rounded, color: Colors.white, size: 21),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                Row(
                  children: [
                    InfoPill(
                      text: _mode == 'rule_based' ? 'RULE-BASED' : _mode.toUpperCase(),
                      icon: Icons.memory_rounded,
                      color: AppColors.cyan,
                      compact: true,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Advisory guidance only — never an insurance decision.',
                        style: TextStyle(fontSize: 9.5, color: AppColors.textMuted),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                if (_disclaimer.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Text(
                      _disclaimer,
                      style: const TextStyle(fontSize: 9.5, color: AppColors.textMuted, fontStyle: FontStyle.italic),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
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

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final isUser = message.isUser;
    final bubble = Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(18),
          topRight: const Radius.circular(18),
          bottomLeft: Radius.circular(isUser ? 18 : 5),
          bottomRight: Radius.circular(isUser ? 5 : 18),
        ),
        gradient: isUser ? AppColors.primaryGradient : null,
        color: isUser ? null : Colors.white.withValues(alpha: 0.78),
        border: isUser ? null : Border.all(color: AppColors.outline),
      ),
      child: Text(
        message.text,
        style: TextStyle(
          fontSize: 13,
          height: 1.5,
          color: isUser ? Colors.white : AppColors.textPrimary,
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isUser) ...[
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: AppColors.premiumGradient,
              ),
              child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 15),
            ),
            const SizedBox(width: 9),
          ],
          Flexible(
            child: Column(
              crossAxisAlignment: isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                bubble,
                const SizedBox(height: 3),
                Text(
                  AppFormat.time(message.timestamp),
                  style: const TextStyle(fontSize: 9, color: AppColors.textMuted),
                ),
              ],
            ),
          ),
          if (isUser) ...[
            const SizedBox(width: 9),
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.primarySoft,
                border: Border.all(color: AppColors.primary.withValues(alpha: 0.24)),
              ),
              child: const Icon(Icons.person_rounded, color: AppColors.primary, size: 17),
            ),
          ],
        ],
      ),
    );
  }
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: const BoxDecoration(shape: BoxShape.circle, gradient: AppColors.premiumGradient),
            child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 15),
          ),
          const SizedBox(width: 9),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.78),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.outline),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: const [
                SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                SizedBox(width: 10),
                Text(
                  'Checking your claim…',
                  style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
