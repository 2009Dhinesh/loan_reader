import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/claim.dart';
import '../../providers/app_session.dart';
import '../../services/api_exception.dart';
import '../../services/file_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../utils/snackbar.dart';
import '../../widgets/ai_notes.dart';
import '../../widgets/badges.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/indicators.dart';
import '../../widgets/layout.dart';
import '../../widgets/premium_scaffold.dart';

class DamageDetectionScreen extends StatefulWidget {
  const DamageDetectionScreen({super.key, required this.claim});

  final Claim claim;

  @override
  State<DamageDetectionScreen> createState() => _DamageDetectionScreenState();
}

class _DamageDetectionScreenState extends State<DamageDetectionScreen> {
  final List<_AnalysedImage> _results = [];
  bool _analyzing = false;
  String? _error;

  Future<void> _analyse({required bool fromCamera}) async {
    List<PickedFile> picked;
    if (fromCamera) {
      final single = await FileService.pickImage(fromCamera: true);
      picked = single == null ? [] : [single];
    } else {
      picked = await FileService.pickImages();
    }
    if (picked.isEmpty) return;
    await _runAnalysis(picked);
  }

  Future<void> _runAnalysis(List<PickedFile> picked) async {
    setState(() {
      _analyzing = true;
      _error = null;
    });
    try {
      for (final file in picked) {
        final result = await context.read<AppSession>().api.analyseDamage(
              claimId: widget.claim.id,
              bytes: file.bytes,
              filename: file.filename,
            );
        final primary = result.primary ?? (result.assessments.isNotEmpty ? result.assessments.first : null);
        if (primary != null) {
          _results.insert(0, _AnalysedImage(bytes: file.bytes, assessment: primary, disclaimer: result.disclaimer));
        }
      }
      if (mounted) {
        setState(() {});
        showAppSnack(context, 'Analysis complete for ${picked.length} image(s).', isSuccess: true);
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Damage analysis failed. Please try again.');
    } finally {
      if (mounted) setState(() => _analyzing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PremiumScaffold(
      title: 'AI Damage Detection',
      subtitle: widget.claim.claimReference,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 30),
        children: [
          const AiModeNote(
            mode: 'auto',
            text:
                'Images are analysed with a trained Keras model when installed, otherwise an explainable OpenCV heuristic demo. '
                'Heuristic results are preliminary and must be confirmed by a surveyor.',
            isDemo: true,
          ),
          const SizedBox(height: 16),
          GlassCard(
            gradient: LinearGradient(
              colors: [AppColors.pink.withValues(alpha: 0.18), AppColors.purple.withValues(alpha: 0.06)],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.document_scanner_rounded, color: AppColors.pink, size: 22),
                    SizedBox(width: 10),
                    Text('Upload vehicle photos', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Use clear, well-lit photos from multiple angles. Capture the whole panel and a close-up of the damage.',
                  style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary, height: 1.5),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: GradientButton(
                        label: 'Camera',
                        icon: Icons.photo_camera_rounded,
                        loading: _analyzing,
                        onPressed: () => _analyse(fromCamera: true),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: GradientButton(
                        label: 'Gallery',
                        icon: Icons.photo_library_rounded,
                        loading: _analyzing,
                        gradient: AppColors.purpleGradient,
                        onPressed: () => _analyse(fromCamera: false),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 16),
            InfoBanner(message: _error!, icon: Icons.error_outline_rounded, color: AppColors.danger),
          ],
          if (_analyzing) ...[
            const SizedBox(height: 24),
            const AppLoader(message: 'Analysing images with OpenCV…'),
          ],
          if (_results.isNotEmpty) ...[
            const SizedBox(height: 22),
            const SectionHeader(title: 'AI findings', subtitle: 'Most recent first'),
            ..._results.map((result) => _ResultCard(result: result)),
          ],
          if (_results.isEmpty && !_analyzing) ...[
            const SizedBox(height: 40),
            const EmptyState(
              title: 'No analysis yet',
              message: 'Add a photo of the damaged vehicle to see the AI damage assessment.',
              icon: Icons.broken_image_outlined,
              accent: AppColors.pink,
            ),
          ],
        ],
      ),
    );
  }
}

class _AnalysedImage {
  _AnalysedImage({required this.bytes, required this.assessment, required this.disclaimer});

  final Uint8List bytes;
  final DamageAssessment assessment;
  final String disclaimer;
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.result});

  final _AnalysedImage result;

  @override
  Widget build(BuildContext context) {
    final assessment = result.assessment;
    final isDemo = assessment.isDemo;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: GlassCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Stack(
                children: [
                  Container(
                    height: 190,
                    width: double.infinity,
                    color: Colors.black.withValues(alpha: 0.4),
                    child: Image.memory(result.bytes, fit: BoxFit.cover),
                  ),
                  Positioned(
                    top: 10,
                    left: 10,
                    child: DemoBadge(label: isDemo ? 'DEMO ANALYSIS' : 'TRAINED MODEL', color: isDemo ? AppColors.warning : AppColors.success),
                  ),
                  Positioned(
                    bottom: 10,
                    left: 10,
                    right: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Text(
                            assessment.categoryLabel,
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15),
                          ),
                          const Spacer(),
                          Text(
                            AppFormat.confidence(assessment.confidence),
                            style: const TextStyle(color: AppColors.cyan, fontWeight: FontWeight.w800),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                SeverityChip(severity: assessment.severity),
                const SizedBox(width: 8),
                if (assessment.location != null && assessment.location!.isNotEmpty)
                  InfoPill(text: assessment.location!, icon: Icons.my_location_rounded, compact: true),
              ],
            ),
            const SizedBox(height: 14),
            ConfidenceBar(value: assessment.confidence, label: 'Model confidence'),
            if (assessment.scoreEntries.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Text('Class probabilities', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              ScoreBars(entries: assessment.scoreEntries),
            ],
            if (assessment.notes != null && assessment.notes!.isNotEmpty) ...[
              const SizedBox(height: 12),
              AdvisoryText(text: assessment.notes!),
            ],
            if (result.disclaimer.isNotEmpty) ...[
              const SizedBox(height: 8),
              AdvisoryText(text: result.disclaimer, color: AppColors.warning),
            ],
          ],
        ),
      ),
    );
  }
}
