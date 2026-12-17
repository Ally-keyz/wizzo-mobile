import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../data/kyc_repository.dart';
import '../models/kyc.dart';

/// Private document preview used across the seller verification wizard.
///
/// Freshly picked images render from local bytes; documents resumed from the
/// server are fetched through the authorised content endpoint and shown from
/// memory. Images open in a zoomable dialog. PDFs show a private document tile.
class KycDocumentPreview extends ConsumerStatefulWidget {
  const KycDocumentPreview({
    super.key,
    required this.label,
    this.description,
    this.document,
    this.localBytes,
    this.onRemove,
    this.removing = false,
    this.emptyLabel = 'Not uploaded yet',
    this.tall = false,
  });

  final String label;
  final String? description;
  final KycDocument? document;
  final Uint8List? localBytes;
  final VoidCallback? onRemove;
  final bool removing;
  final String emptyLabel;
  final bool tall;

  @override
  ConsumerState<KycDocumentPreview> createState() => _KycDocumentPreviewState();
}

class _KycDocumentPreviewState extends ConsumerState<KycDocumentPreview> {
  Uint8List? _bytes;
  bool _loading = false;
  String? _error;
  int _loadToken = 0;

  @override
  void initState() {
    super.initState();
    _syncFromWidgets();
    WidgetsBinding.instance.addPostFrameCallback((_) => _fetchIfNeeded());
  }

  @override
  void didUpdateWidget(covariant KycDocumentPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.localBytes != widget.localBytes ||
        oldWidget.document?.id != widget.document?.id) {
      _syncFromWidgets();
      WidgetsBinding.instance.addPostFrameCallback((_) => _fetchIfNeeded());
    }
  }

  void _syncFromWidgets() {
    _bytes = widget.localBytes;
    _error = null;
    _loading = false;
  }

  Future<void> _fetchIfNeeded({bool force = false}) async {
    final doc = widget.document;
    if (widget.localBytes != null) return;
    if (doc == null || doc.isPdf) {
      if (mounted) {
        setState(() {
          _bytes = null;
          _loading = false;
          _error = null;
        });
      }
      return;
    }
    if (!force && _bytes != null) return;

    final token = ++_loadToken;
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final bytes = await ref
          .read(kycRepositoryProvider)
          .getDocumentBytes(doc.id);
      if (!mounted || token != _loadToken) return;
      setState(() {
        _bytes = bytes;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || token != _loadToken) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  void _openZoom() {
    final bytes = _bytes;
    if (bytes == null) return;
    showDialog<void>(
      context: context,
      barrierColor: Colors.black,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(10),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned.fill(
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 4,
                child: Center(
                  child: Image.memory(bytes, fit: BoxFit.contain),
                ),
              ),
            ),
            Positioned(
              top: 6,
              right: 6,
              child: Material(
                color: Colors.black54,
                shape: const CircleBorder(),
                child: IconButton(
                  tooltip: 'Close',
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.of(dialogContext).pop(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final doc = widget.document;
    final isPdf = doc?.isPdf == true;
    final hasImage = _bytes != null && !isPdf;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.label,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (widget.description != null &&
                      widget.description!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      widget.description!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        height: 1.25,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (widget.onRemove != null)
              IconButton(
                tooltip: 'Remove ${widget.label.toLowerCase()}',
                visualDensity: VisualDensity.compact,
                onPressed: widget.removing ? null : widget.onRemove,
                icon: widget.removing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(Icons.close, color: scheme.onSurfaceVariant),
              ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: double.infinity,
            height: widget.tall ? 220 : 164,
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
              border: Border.all(color: scheme.outlineVariant),
              borderRadius: BorderRadius.circular(14),
            ),
            child: _content(theme, scheme, doc, isPdf, hasImage),
          ),
        ),
      ],
    );
  }

  Widget _content(
    ThemeData theme,
    ColorScheme scheme,
    KycDocument? doc,
    bool isPdf,
    bool hasImage,
  ) {
    if (doc == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.add_a_photo_outlined,
                size: 30,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(height: 8),
              Text(
                widget.emptyLabel,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (isPdf) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Icon(Icons.picture_as_pdf_outlined, color: scheme.error),
            ),
            const SizedBox(height: 10),
            Text(
              'PDF document',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Stored privately',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }

    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.broken_image_outlined, color: scheme.onSurfaceVariant),
              const SizedBox(height: 6),
              Text(
                'Could not load preview',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              TextButton(
                onPressed: () => _fetchIfNeeded(force: true),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (!hasImage) {
      return Center(
        child: Text(
          'Preview unavailable',
          style: theme.textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      );
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: _openZoom,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.memory(
              _bytes!,
              fit: BoxFit.cover,
              gaplessPlayback: true,
            ),
            Positioned(
              right: 8,
              bottom: 8,
              child: Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.62),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.zoom_in,
                  size: 18,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small green/blue "Verified Seller" style pill for KYC headers.
class KycStatusPill extends StatelessWidget {
  const KycStatusPill({super.key, required this.status});
  final KycStatus status;

  @override
  Widget build(BuildContext context) {
    final (Color color, IconData icon) = switch (status) {
      KycStatus.draft => (const Color(0xFF71717A), Icons.edit_outlined),
      KycStatus.underReview => (const Color(0xFFD97706), Icons.hourglass_top),
      KycStatus.infoRequested => (const Color(0xFF2563EB), Icons.info_outline),
      KycStatus.verified => (const Color(0xFF16A34A), Icons.verified_user),
      KycStatus.rejected => (const Color(0xFFDC2626), Icons.cancel_outlined),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(
            status.label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Gold brand accent reused by KYC call-to-action buttons.
const Color kKycAccent = Palette.gold;
