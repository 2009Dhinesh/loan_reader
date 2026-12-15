import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../config/app_config.dart';
import '../../models/claim.dart';
import '../../providers/app_session.dart';
import '../../services/api_exception.dart';
import '../../services/file_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../utils/snackbar.dart';
import '../../widgets/badges.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/indicators.dart';
import '../../widgets/layout.dart';
import '../../widgets/premium_scaffold.dart';

class DocumentVerificationScreen extends StatefulWidget {
  const DocumentVerificationScreen({super.key, required this.claim});

  final Claim claim;

  @override
  State<DocumentVerificationScreen> createState() => _DocumentVerificationScreenState();
}

class _DocumentVerificationScreenState extends State<DocumentVerificationScreen> {
  late Future<List<ClaimDocument>> _future;
  bool _busy = false;
  String? _busyLabel;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<ClaimDocument>> _load() {
    return context.read<AppSession>().api.documents(widget.claim.id);
  }

  void _reload() {
    setState(() => _future = _load());
  }

  Future<void> _runBusy(String label, Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _busyLabel = label;
    });
    try {
      await action();
      if (mounted) _reload();
    } on ApiException catch (error) {
      if (mounted) showAppSnack(context, error.message, isError: true);
    } catch (_) {
      if (mounted) showAppSnack(context, 'Something went wrong. Please try again.', isError: true);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _busyLabel = null;
        });
      }
    }
  }

  Future<PickedFile?> _chooseSource(String docType) async {
    final hasImageSupportOnly = docType == 'damage_photo';
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        margin: const EdgeInsets.all(14),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.98),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.outline),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Add document', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(
              AppConfig.documentTypeLabels[docType] ?? docType,
              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
            const SizedBox(height: 16),
            _sourceTile(Icons.photo_camera_rounded, 'Take a photo', AppColors.cyan, () => Navigator.pop(context, 'camera')),
            _sourceTile(Icons.photo_library_rounded, 'Choose from gallery', AppColors.electric, () => Navigator.pop(context, 'gallery')),
            if (!hasImageSupportOnly)
              _sourceTile(Icons.upload_file_rounded, 'Choose a file (PDF/image)', AppColors.purple, () => Navigator.pop(context, 'file')),
          ],
        ),
      ),
    );
    if (choice == null) return null;
    try {
      switch (choice) {
        case 'camera':
          return await FileService.pickImage(fromCamera: true);
        case 'gallery':
          return await FileService.pickImage();
        default:
          return await FileService.pickDocument();
      }
    } catch (error) {
      if (mounted) showAppSnack(context, 'Could not open the picker: $error', isError: true);
      return null;
    }
  }

  Future<void> _upload(String docType) async {
    final picked = await _chooseSource(docType);
    if (picked == null) return;
    await _runBusy('Uploading and verifying…', () async {
      final docs = await context.read<AppSession>().api.uploadDocuments(
            claimId: widget.claim.id,
            bytes: picked.bytes,
            filename: picked.filename,
            docType: docType,
          );
      if (!mounted) return;
      final demo = docs.any((doc) => doc.isDemo);
      showAppSnack(
        context,
        demo
            ? 'Uploaded. OCR ran in demo mode (Tesseract unavailable).'
            : 'Uploaded and processed successfully.',
        isSuccess: true,
      );
    });
  }

  Future<void> _runOcrAll() async {
    await _runBusy('Re-running OCR on all documents…', () async {
      await context.read<AppSession>().api.runAllOcr(widget.claim.id);
      if (mounted) showAppSnack(context, 'Documents re-processed.', isSuccess: true);
    });
  }

  Future<void> _delete(ClaimDocument doc) async {
    final confirmed = await confirmAction(
      context,
      title: 'Remove document',
      message: 'Delete ${doc.fileName}? This cannot be undone.',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (!confirmed) return;
    await _runBusy('Removing…', () async {
      await context.read<AppSession>().api.deleteDocument(doc.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    return PremiumScaffold(
      title: 'Document Verification',
      subtitle: widget.claim.claimReference,
      actions: [
        IconButton(
          tooltip: 'Re-run OCR',
          onPressed: _busy ? null : _runOcrAll,
          icon: const Icon(Icons.autorenew_rounded),
        ),
      ],
      body: Stack(
        children: [
          FutureBuilder<List<ClaimDocument>>(
            future: _future,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const AppLoader(message: 'Loading documents…');
              }
              if (snapshot.hasError) {
                final error = snapshot.error;
                return ErrorView(
                  message: error is ApiException ? error.message : 'Could not load documents.',
                  onRetry: _reload,
                );
              }
              final documents = snapshot.data ?? [];
              final byType = <String, List<ClaimDocument>>{};
              for (final doc in documents) {
                byType.putIfAbsent(doc.docType, () => []).add(doc);
              }
              final missingRequired = AppConfig.requiredDocumentTypes
                  .where((type) => !byType.containsKey(type))
                  .toList();
              return RefreshIndicator(
                onRefresh: () async => _reload(),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 30),
                  children: [
                    _completionCard(documents, missingRequired),
                    const SizedBox(height: 18),
                    const SectionHeader(
                      title: 'Required documents',
                      subtitle: 'Upload each item for AI verification',
                    ),
                    ...AppConfig.requiredDocumentTypes.map(
                      (type) => _DocumentSlot(
                        docType: type,
                        documents: byType[type] ?? const [],
                        onUpload: _busy ? null : () => _upload(type),
                        onView: _viewDocument,
                        onDelete: _delete,
                      ),
                    ),
                    const SizedBox(height: 18),
                    const SectionHeader(
                      title: 'Optional supporting evidence',
                      subtitle: 'Strengthens your claim file',
                    ),
                    ...['supporting_evidence', 'fir', 'repair_invoice'].map(
                      (type) => _DocumentSlot(
                        docType: type,
                        documents: byType[type] ?? const [],
                        onUpload: _busy ? null : () => _upload(type),
                        onView: _viewDocument,
                        onDelete: _delete,
                        optional: true,
                      ),
                    ),
                    if (documents.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      const SectionHeader(title: 'All uploaded files'),
                      ...documents.map(
                        (doc) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _UploadedTile(
                            document: doc,
                            onTap: () => _viewDocument(doc),
                            onDelete: () => _delete(doc),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
          if (_busy)
            Positioned.fill(
              child: Container(
                color: Colors.black.withValues(alpha: 0.45),
                child: Center(
                  child: GlassCard(
                    padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: 16),
                        Text(_busyLabel ?? 'Working…', style: const TextStyle(fontSize: 13)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _sourceTile(IconData icon, String label, Color color, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: [
                Icon(icon, size: 20, color: color),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                  ),
                ),
                Icon(Icons.chevron_right_rounded, size: 18, color: color),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _completionCard(List<ClaimDocument> docs, List<String> missing) {
    final total = AppConfig.requiredDocumentTypes.length;
    final present = total - missing.length;
    final ratio = total == 0 ? 0.0 : present / total;
    final demoMode = docs.any((d) => d.isDemo);
    return GlassCard(
      gradient: LinearGradient(
        colors: [AppColors.electric.withValues(alpha: 0.2), AppColors.purple.withValues(alpha: 0.08)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.document_scanner_rounded, color: AppColors.cyan, size: 22),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Verification status',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                ),
              ),
              if (demoMode) const DemoBadge(label: 'OCR DEMO'),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Text(
                '$present / $total',
                style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
              ),
              const SizedBox(width: 8),
              const Text('required documents', style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 8,
              backgroundColor: AppColors.outlineSoft,
              valueColor: AlwaysStoppedAnimation(
                ratio >= 1 ? AppColors.success : ratio >= 0.5 ? AppColors.warning : AppColors.danger,
              ),
            ),
          ),
          if (missing.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'Missing: ${missing.map((t) => AppConfig.documentTypeLabels[t] ?? t).join(', ')}',
              style: const TextStyle(fontSize: 11.5, color: AppColors.warning, height: 1.4),
            ),
          ],
          if (demoMode) ...[
            const SizedBox(height: 12),
            const Text(
              'Some documents were processed in demo OCR mode because Tesseract was unavailable. '
              'Extracted fields are illustrative, not real OCR output.',
              style: TextStyle(fontSize: 11, color: AppColors.textMuted, height: 1.4),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _viewDocument(ClaimDocument doc) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _DocumentDetailSheet(document: doc),
    );
  }
}

class _DocumentSlot extends StatelessWidget {
  const _DocumentSlot({
    required this.docType,
    required this.documents,
    required this.onUpload,
    required this.onView,
    required this.onDelete,
    this.optional = false,
  });

  final String docType;
  final List<ClaimDocument> documents;
  final VoidCallback? onUpload;
  final ValueChanged<ClaimDocument> onView;
  final ValueChanged<ClaimDocument> onDelete;
  final bool optional;

  @override
  Widget build(BuildContext context) {
    final hasDocs = documents.isNotEmpty;
    final color = AppConfig.documentColor(docType);
    final label = AppConfig.documentTypeLabels[docType] ?? AppFormat.labelize(docType);
    final latest = hasDocs ? documents.first : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        padding: const EdgeInsets.all(14),
        onTap: hasDocs ? () => onView(latest!) : onUpload,
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: color.withValues(alpha: 0.14),
                border: Border.all(color: color.withValues(alpha: 0.35)),
              ),
              child: Icon(
                hasDocs ? Icons.check_circle_rounded : Icons.add_rounded,
                color: hasDocs ? AppColors.success : color,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          label,
                          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (optional && !hasDocs)
                        const Text('Optional', style: TextStyle(fontSize: 10, color: AppColors.textMuted)),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    hasDocs
                        ? '${documents.length} file(s) · ${latest!.isDemo ? 'demo OCR' : latest.verificationStatus.replaceAll('_', ' ')}'
                        : 'Not uploaded',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: hasDocs ? AppColors.textMuted : AppColors.warning,
                    ),
                  ),
                ],
              ),
            ),
            if (hasDocs)
              IconButton(
                tooltip: 'Remove',
                onPressed: () => onDelete(latest!),
                icon: const Icon(Icons.delete_outline_rounded, size: 19, color: AppColors.danger),
              )
            else
              IconButton(
                tooltip: 'Upload',
                onPressed: onUpload,
                icon: Icon(Icons.upload_rounded, color: color),
              ),
          ],
        ),
      ),
    );
  }
}

class _UploadedTile extends StatelessWidget {
  const _UploadedTile({required this.document, required this.onTap, required this.onDelete});

  final ClaimDocument document;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final color = AppConfig.documentColor(document.docType);
    return GlassCard(
      padding: const EdgeInsets.all(12),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              color: color.withValues(alpha: 0.14),
            ),
            child: Icon(Icons.description_rounded, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  document.fileName,
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    _statusBadge(document),
                    const SizedBox(width: 6),
                    if (document.isDemo) const DemoBadge(label: 'DEMO'),
                    const SizedBox(width: 6),
                    Text(
                      FileService.formatBytes(document.fileSize),
                      style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted),
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onDelete,
            icon: const Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }

  Widget _statusBadge(ClaimDocument doc) {
    final color = switch (doc.verificationStatus) {
      'verified' => AppColors.success,
      'needs_review' => AppColors.warning,
      'failed' => AppColors.danger,
      'stored' => AppColors.info,
      _ => AppColors.textMuted,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        doc.verificationStatus.replaceAll('_', ' '),
        style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: color),
      ),
    );
  }
}

class _DocumentDetailSheet extends StatefulWidget {
  const _DocumentDetailSheet({required this.document});

  final ClaimDocument document;

  @override
  State<_DocumentDetailSheet> createState() => _DocumentDetailSheetState();
}

class _DocumentDetailSheetState extends State<_DocumentDetailSheet> {
  Uint8List? _bytes;
  bool _loading = false;
  bool _isImage = false;

  @override
  void initState() {
    super.initState();
    _isImage = (widget.document.mimeType ?? '').startsWith('image/');
    if (_isImage) _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final bytes = await context.read<AppSession>().api.documentBytes(widget.document.id);
      if (mounted) setState(() => _bytes = bytes);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final doc = widget.document;
    final fields = doc.fieldList;
    return DraggableScrollableSheet(
      initialChildSize: 0.8,
      maxChildSize: 0.95,
      minChildSize: 0.4,
      expand: false,
      builder: (context, controller) => Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.outline,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: Text(
                    doc.fileName,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (doc.isDemo) const DemoBadge(label: 'OCR DEMO'),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${AppConfig.documentTypeLabels[doc.docType] ?? doc.docType} · ${FileService.formatBytes(doc.fileSize)}',
              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
            const SizedBox(height: 18),
            if (_isImage) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  constraints: const BoxConstraints(maxHeight: 240),
                  color: Colors.black.withValues(alpha: 0.3),
                  width: double.infinity,
                  child: _loading
                      ? const Center(child: CircularProgressIndicator())
                      : _bytes != null
                          ? Image.memory(_bytes!, fit: BoxFit.contain)
                          : const Center(
                              child: Padding(
                                padding: EdgeInsets.all(24),
                                child: Icon(Icons.broken_image_rounded, color: AppColors.textMuted, size: 40),
                              ),
                            ),
                ),
              ),
              const SizedBox(height: 18),
            ],
            if (fields.isNotEmpty) ...[
              const SectionHeader(title: 'Extracted fields', subtitle: 'Parsed from the document'),
              GlassCard(
                child: Column(
                  children: fields
                      .map((field) => KvRow(label: field.label, value: field.value))
                      .toList(),
                ),
              ),
              const SizedBox(height: 16),
            ],
            if (doc.notes != null && doc.notes!.isNotEmpty) ...[
              const SectionHeader(title: 'Processing notes'),
              InfoBanner(
                message: doc.notes!,
                icon: Icons.info_outline_rounded,
                color: doc.isDemo ? AppColors.warning : AppColors.info,
              ),
              const SizedBox(height: 16),
            ],
            const SectionHeader(title: 'Raw OCR text'),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.glassBorder),
              ),
              child: Text(
                (doc.ocrText == null || doc.ocrText!.trim().isEmpty)
                    ? 'No text extracted.'
                    : doc.ocrText!,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11,
                  color: AppColors.textSecondary,
                  height: 1.5,
                ),
              ),
            ),
            if (doc.readabilityScore != null) ...[
              const SizedBox(height: 16),
              ConfidenceBar(
                value: doc.readabilityScore!.clamp(0, 1),
                label: 'Readability',
              ),
            ],
          ],
        ),
      ),
    );
  }
}
