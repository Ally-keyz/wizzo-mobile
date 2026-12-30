import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/app_colors.dart';
import '../models/image_search.dart';

/// Opens the "Search by image" sheet, then pushes the Similar Products screen
/// with the chosen photo. Does nothing when the user backs out.
Future<void> startImageSearch(BuildContext context) async {
  final payload = await showImageSearchSheet(context);
  if (payload != null && context.mounted) {
    context.push('/search/image', extra: payload);
  }
}

/// Modal bottom sheet with Take Photo / Choose from Gallery (mirrors the
/// mobile mockup). Resolves to the picked image or null when dismissed.
Future<ImageSearchPayload?> showImageSearchSheet(BuildContext context) {
  final theme = Theme.of(context);
  return showModalBottomSheet<ImageSearchPayload>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: theme.colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => const _ImageSearchSheet(),
  );
}

class _ImageSearchSheet extends StatefulWidget {
  const _ImageSearchSheet();

  @override
  State<_ImageSearchSheet> createState() => _ImageSearchSheetState();
}

class _ImageSearchSheetState extends State<_ImageSearchSheet> {
  bool _busy = false;
  ImageSource? _activeSource;
  String? _error;

  Future<void> _pick(ImageSource source) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _activeSource = source;
      _error = null;
    });
    try {
      // image_picker resizes + JPEG-compresses natively, keeping uploads small
      // on mobile data (the backend also normalises to 64x64 for matching).
      final picked = await ImagePicker().pickImage(
        source: source,
        preferredCameraDevice: CameraDevice.rear,
        maxWidth: 1280,
        maxHeight: 1280,
        imageQuality: 85,
      );
      if (picked == null) {
        if (mounted) {
          setState(() {
            _busy = false;
            _activeSource = null;
          });
        }
        return;
      }
      final bytes = await picked.readAsBytes();
      if (bytes.isEmpty) {
        throw Exception('empty image');
      }
      var name = picked.name.trim();
      if (name.isEmpty) name = 'image-search.jpg';
      if (!name.contains('.')) name = '$name.jpg';

      if (!mounted) return;
      Navigator.of(context).pop(
        ImageSearchPayload(bytes: bytes, filename: name),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _activeSource = null;
        _error = _pickerErrorMessage(error, source);
      });
    }
  }

  String _pickerErrorMessage(Object error, ImageSource source) {
    final code = error is PlatformException
        ? (error.code).toLowerCase()
        : '';
    final message = error.toString().toLowerCase();
    final combined = '$code $message';

    final cameraDenied =
        combined.contains('camera_access_denied') ||
        combined.contains('camera_access_restricted') ||
        (combined.contains('camera') && combined.contains('permission'));
    if (cameraDenied) return context.tr('imageSearch.permissionCamera');

    final photoDenied =
        combined.contains('photo_access_denied') ||
        combined.contains('photo_access_restricted') ||
        combined.contains('library_access_denied') ||
        combined.contains('gallery') ||
        combined.contains('photo');
    if (photoDenied) return context.tr('imageSearch.permissionGallery');

    if (combined.contains('no_available_camera') ||
        combined.contains('not available')) {
      return context.tr('imageSearch.pickerFailed');
    }
    return context.tr('imageSearch.pickerFailed');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    Widget buttonIcon(ImageSource source, IconData icon) {
      if (_busy && _activeSource == source) {
        return const SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
        );
      }
      return Icon(icon, size: 21);
    }

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          2,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.tr('imageSearch.title'),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              context.tr('imageSearch.hint'),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 52,
              child: FilledButton.icon(
                onPressed: _busy ? null : () => _pick(ImageSource.camera),
                style: FilledButton.styleFrom(
                  backgroundColor: Palette.gold,
                  foregroundColor: Colors.black,
                  disabledBackgroundColor: Palette.gold.withValues(alpha: 0.55),
                  disabledForegroundColor: Colors.black54,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: buttonIcon(
                  ImageSource.camera,
                  Icons.photo_camera_outlined,
                ),
                label: Text(
                  context.tr('imageSearch.takePhoto'),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 52,
              child: OutlinedButton.icon(
                onPressed: _busy ? null : () => _pick(ImageSource.gallery),
                style: OutlinedButton.styleFrom(
                  backgroundColor: scheme.surfaceContainerHighest,
                  foregroundColor: scheme.onSurface,
                  side: BorderSide(color: scheme.outline),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: buttonIcon(
                  ImageSource.gallery,
                  Icons.image_outlined,
                ),
                label: Text(
                  context.tr('imageSearch.chooseFromGallery'),
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(color: scheme.error),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
