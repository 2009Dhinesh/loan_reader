import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/app_config.dart';
import '../../theme/app_colors.dart';
import '../../utils/snackbar.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/layout.dart';
import '../../widgets/premium_scaffold.dart';

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  static const _faqs = <({String question, String answer})>[
    (
      question: 'How do I submit a motor claim?',
      answer:
          'Tap the central + button, confirm your vehicle and policy, describe the accident, then upload your RC, driving licence, policy and damage photos. The AI modules review the evidence and the claim moves to manual review.',
    ),
    (
      question: 'Which documents are mandatory?',
      answer:
          'Registration Certificate (RC), driving licence, insurance policy and at least one clear damage photograph. An FIR is recommended for theft or third-party injury cases.',
    ),
    (
      question: 'What does the damage AI actually do?',
      answer:
          'It analyses uploaded photos with a trained Keras model when available. If no model is installed it runs a clearly labelled OpenCV/Pillow heuristic demo. Both outputs are decision support for a surveyor, not a final damage verdict.',
    ),
    (
      question: 'Why was my claim flagged for review?',
      answer:
          'The fraud module combines explainable rules with an IsolationForest baseline and raises a review flag for a human. A flag is never proof of fraud and never triggers an automatic rejection in this demo.',
    ),
    (
      question: 'How is the repair estimate calculated?',
      answer:
          'Detected damage categories are matched to a configured repair cost table, then parts, labour and tax are combined. It is an indicative planning estimate only; a surveyor confirms the final amount.',
    ),
    (
      question: 'Can I use the app offline?',
      answer:
          'No. The Flutter app calls a Flask REST API. Keep the backend running and use adb reverse tcp:5000 tcp:5000 for a USB-connected device, or set your PC LAN address in Settings.',
    ),
    (
      question: 'How do I reset my password?',
      answer:
          'On the sign-in screen choose Forgot password. In this academic demo the backend returns a development reset token so the flow can be demonstrated without an email server.',
    ),
    (
      question: 'Is my data secure?',
      answer:
          'Passwords are hashed with Werkzeug, API calls use JWT bearer tokens, uploads are validated, and database queries are parameterised through SQLAlchemy. This is a student project, not a production insurer system.',
    ),
  ];

  Future<void> _contact(BuildContext context, String uri) async {
    final parsed = Uri.parse(uri);
    try {
      final opened = await launchUrl(parsed, mode: LaunchMode.externalApplication);
      if (!opened && context.mounted) {
        showAppSnack(context, 'No app available to open $uri', isError: true);
      }
    } catch (_) {
      if (context.mounted) showAppSnack(context, 'Could not open $uri', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PremiumScaffold(
      title: 'Help & Support',
      subtitle: 'Guides, FAQs and contact',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 34),
        children: [
          GlassCard(
            gradient: LinearGradient(
              colors: [
                AppColors.electric.withValues(alpha: 0.2),
                AppColors.purple.withValues(alpha: 0.08),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        gradient: AppColors.primaryGradient,
                      ),
                      child: const Icon(Icons.support_agent_rounded, color: Colors.white, size: 21),
                    ),
                    const SizedBox(width: 11),
                    const Expanded(
                      child: Text(
                        'We are here to help',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Text(
                  'ClaimShield AI is a final-year academic project. For questions about the demo, the API or the AI modules, reach out using the options below.',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.5),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: GradientButton(
                        label: 'Email support',
                        icon: Icons.mail_rounded,
                        height: 46,
                        onPressed: () => _contact(
                          context,
                          'mailto:support@claimshield.ai?subject=ClaimShield%20AI%20support',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => _contact(context, 'tel:+911800000000'),
                  icon: const Icon(Icons.call_rounded, size: 18),
                  label: const Text('Call the demo helpline'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          const SectionHeader(title: 'Demo walkthrough', subtitle: 'A five-minute tour'),
          GlassCard(
            child: Column(
              children: const [
                _Step(
                  number: '1',
                  title: 'Sign in with the demo account',
                  detail: 'demo@claimshield.ai / Demo@1234 (seeded sample claims).',
                ),
                _Step(
                  number: '2',
                  title: 'Open My Claims',
                  detail: 'Review status, timeline and the latest AI findings for each claim.',
                ),
                _Step(
                  number: '3',
                  title: 'Run the AI pipeline',
                  detail: 'Policy, evidence, fraud and repair modules execute and save transparent results.',
                ),
                _Step(
                  number: '4',
                  title: 'Upload a real document',
                  detail: 'Tesseract OCR extracts fields; low-confidence documents are flagged for review.',
                ),
                _Step(
                  number: '5',
                  title: 'Try the assistant',
                  detail: 'Ask about documents, fraud flags or next steps with optional claim context.',
                  last: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          const SectionHeader(title: 'Frequently asked questions'),
          GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Column(
              children: [
                for (var i = 0; i < _faqs.length; i++)
                  ExpansionTile(
                    tilePadding: const EdgeInsets.symmetric(horizontal: 12),
                    childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    iconColor: AppColors.cyan,
                    collapsedIconColor: AppColors.textMuted,
                    title: Text(
                      _faqs[i].question,
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, height: 1.35),
                    ),
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          _faqs[i].answer,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textSecondary,
                            height: 1.55,
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          const SectionHeader(title: 'Important limitations'),
          const InfoBanner(
            title: 'Academic decision support',
            message:
                'ClaimShield AI demonstrates an end-to-end workflow. It is not a licensed insurer, does not issue real policies and never makes a final fraud or settlement decision. AI outputs are advisory and require human review.',
            icon: Icons.gavel_rounded,
            color: AppColors.warning,
          ),
          const SizedBox(height: 12),
          const InfoBanner(
            title: 'Server dependency',
            message:
                'The mobile app needs the Flask API to be running. If you see connection errors, start the backend and run "adb reverse tcp:5000 tcp:5000", then test again in Settings.',
            icon: Icons.dns_rounded,
            color: AppColors.info,
          ),
          const SizedBox(height: 18),
          Center(
            child: Text(
              '${AppConfig.appName} v${AppConfig.version}',
              style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted),
            ),
          ),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.number,
    required this.title,
    required this.detail,
    this.last = false,
  });

  final String number;
  final String title;
  final String detail;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.cyan.withValues(alpha: 0.15),
              border: Border.all(color: AppColors.cyan.withValues(alpha: 0.4)),
            ),
            child: Center(
              child: Text(
                number,
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: AppColors.cyan),
              ),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(
                  detail,
                  style: const TextStyle(fontSize: 11, color: AppColors.textMuted, height: 1.45),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
