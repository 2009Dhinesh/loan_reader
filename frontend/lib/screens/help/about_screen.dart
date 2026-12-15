import 'package:material_ui/material_ui.dart';

import '../../config/app_config.dart';
import '../../theme/app_colors.dart';
import '../../widgets/badges.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/layout.dart';
import '../../widgets/premium_scaffold.dart';
import 'help_screen.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const _features = <({IconData icon, String title, String detail})>[
    (
      icon: Icons.document_scanner_rounded,
      title: 'Document OCR',
      detail: 'Tesseract OCR with OpenCV preprocessing extracts policy, RC and licence fields.',
    ),
    (
      icon: Icons.broken_image_rounded,
      title: 'Damage detection',
      detail: 'Keras model when installed, transparent OpenCV heuristic demo otherwise.',
    ),
    (
      icon: Icons.fact_check_rounded,
      title: 'Evidence gaps',
      detail: 'Rule-based completeness scoring highlights missing documents before review.',
    ),
    (
      icon: Icons.shield_moon_rounded,
      title: 'Fraud risk',
      detail: 'Explainable rules plus IsolationForest raise human-review flags, never accusations.',
    ),
    (
      icon: Icons.payments_rounded,
      title: 'Repair estimates',
      detail: 'Configured cost tables turn detected damage into an indicative repair budget.',
    ),
    (
      icon: Icons.auto_awesome_rounded,
      title: 'AI assistant',
      detail: 'Rule-based guidance for documents, AI results, fraud flags and next steps.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return PremiumScaffold(
      title: 'About ClaimShield',
      subtitle: 'Final-year AI project',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 34),
        children: [
          GlassCard(
            padding: const EdgeInsets.all(24),
            gradient: LinearGradient(
              colors: [
                AppColors.electric.withValues(alpha: 0.26),
                AppColors.purple.withValues(alpha: 0.12),
                AppColors.cyan.withValues(alpha: 0.05),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            child: Column(
              children: [
                Container(
                  width: 78,
                  height: 78,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    gradient: AppColors.premiumGradient,
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.electric.withValues(alpha: 0.45),
                        blurRadius: 28,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: const Icon(Icons.shield_moon_rounded, color: Colors.white, size: 42),
                ),
                const SizedBox(height: 16),
                const Text(
                  AppConfig.appName,
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: -0.5),
                ),
                const SizedBox(height: 4),
                const Text(
                  AppConfig.tagline,
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: const [
                    InfoPill(text: 'v${AppConfig.version}', icon: Icons.new_releases_rounded, compact: true),
                    SizedBox(width: 8),
                    InfoPill(
                      text: 'ACADEMIC DEMO',
                      icon: Icons.school_rounded,
                      color: AppColors.warning,
                      compact: true,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          const SectionHeader(title: 'What it does', subtitle: 'An end-to-end motor claim workflow'),
          const Text(
            'ClaimShield AI guides a policyholder from first notice of loss to a human review decision. '
            'It combines document intelligence, computer vision, fraud-risk scoring and repair estimation '
            'in one Flutter app backed by a Flask REST API and a relational database.',
            style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary, height: 1.6),
          ),
          const SizedBox(height: 16),
          for (final feature in _features)
            Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: GlassCard(
                padding: const EdgeInsets.all(13),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(11),
                        color: AppColors.cyan.withValues(alpha: 0.1),
                      ),
                      child: Icon(feature.icon, size: 18, color: AppColors.cyan),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            feature.title,
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            feature.detail,
                            style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted, height: 1.4),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 14),
          const SectionHeader(title: 'Technology stack'),
          GlassCard(
            child: Column(
              children: const [
                KvRow(label: 'Mobile app', value: 'Flutter · Dart · Material 3'),
                KvRow(label: 'Backend', value: 'Python Flask REST API'),
                KvRow(label: 'Database', value: 'MySQL (SQLite dev fallback)'),
                KvRow(label: 'OCR', value: 'Tesseract + OpenCV'),
                KvRow(label: 'Vision / ML', value: 'TensorFlow/Keras · scikit-learn'),
                KvRow(label: 'Auth', value: 'JWT · Werkzeug password hashing'),
                KvRow(label: 'Visualisation', value: 'fl_chart · glassmorphism UI'),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const InfoBanner(
            title: 'Honest AI limitations',
            message:
                'Damage detection uses a heuristic demo unless a trained model is installed. The fraud module flags claims for human review and is not a fraud determination. Repair figures are indicative only.',
            icon: Icons.info_outline_rounded,
            color: AppColors.warning,
          ),
          const SizedBox(height: 18),
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Project notes',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text(
                  'Built as a final-year engineering project to demonstrate an AI-assisted insurance claim '
                  'pipeline. Not affiliated with any insurer. The demo account is seeded with sample claims '
                  'for evaluation.',
                  style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted, height: 1.5),
                ),
                const SizedBox(height: 14),
                GradientButton(
                  label: 'Open help & support',
                  icon: Icons.support_agent_rounded,
                  height: 48,
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const HelpScreen()),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const Center(
            child: Text(
              '© 2026 ClaimShield AI · For academic demonstration only',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 10, color: AppColors.textMuted),
            ),
          ),
        ],
      ),
    );
  }
}
