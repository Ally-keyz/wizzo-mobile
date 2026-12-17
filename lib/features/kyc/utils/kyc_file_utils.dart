import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/network/api_exception.dart';
import '../models/kyc.dart';

const int kKycMaxFileBytes = 10 * 1024 * 1024;

String kycErrorMessage(Object error, String fallback) {
  if (error is ApiException && error.message.trim().isNotEmpty) {
    return error.message;
  }
  if (error is KycPickException) return error.message;
  final text = error.toString().replaceFirst('Exception: ', '').trim();
  return text.isEmpty ? fallback : text;
}

class KycPickException implements Exception {
  const KycPickException(this.message);
  final String message;
  @override
  String toString() => message;
}

bool isValidKycPhone(String value) {
  final compact = value.trim().replaceAll(RegExp(r'[\s()\-]'), '');
  return RegExp(r'^\+\d{8,15}$').hasMatch(compact);
}

bool isValidKycEmail(String value) {
  return RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value.trim());
}

String? validateKycFile(KycPickedFile file, {required bool allowPdf}) {
  final allowed = allowPdf
      ? const ['pdf', 'jpg', 'jpeg', 'png']
      : const ['jpg', 'jpeg', 'png'];
  if (!allowed.contains(file.extension)) {
    return allowPdf
        ? 'Upload a PDF, JPG or PNG file.'
        : 'Upload a JPG or PNG image.';
  }
  if (file.sizeBytes <= 0) return 'The selected file is empty.';
  if (file.sizeBytes > kKycMaxFileBytes) {
    return 'File must be 10 MB or smaller.';
  }
  return null;
}

String _pickerErrorMessage(Object error) {
  if (error is KycPickException) return error.message;
  if (error is PlatformException) {
    final code = (error.code).toLowerCase();
    final message = (error.message ?? '').toLowerCase();
    if (code.contains('camera') || message.contains('camera')) {
      if (code.contains('denied') ||
          code.contains('permission') ||
          message.contains('permission') ||
          message.contains('denied')) {
        return 'Camera access was denied. Allow camera access in your device settings, or choose a photo from your gallery instead.';
      }
      return 'Camera is not available right now. Try again, or choose a photo from your gallery instead.';
    }
    if (code.contains('photo') ||
        code.contains('gallery') ||
        message.contains('photo') ||
        message.contains('gallery')) {
      return 'Photo access was denied. Allow photo access in your device settings, or use the camera instead.';
    }
  }
  return 'Could not open the picker. Please try again.';
}

/// Picks an image using the native camera or the gallery. Throws
/// [KycPickException] with a user-facing message when permission/access fails.
Future<KycPickedFile?> pickKycImage({
  required ImageSource source,
  bool selfie = false,
}) async {
  try {
    final picker = ImagePicker();
    final XFile? picked = await picker.pickImage(
      source: source,
      preferredCameraDevice: selfie ? CameraDevice.front : CameraDevice.rear,
      maxWidth: 2000,
      maxHeight: 2000,
      imageQuality: 88,
    );
    if (picked == null) return null;
    final bytes = await picked.readAsBytes();
    var name = picked.name;
    final dot = name.lastIndexOf('.');
    if (dot < 0) name = '$name.jpg';
    return KycPickedFile(bytes: bytes, filename: name, mimeType: picked.mimeType);
  } catch (error) {
    throw KycPickException(_pickerErrorMessage(error));
  }
}

/// Opens the system file picker for proof of address (PDF, JPG or PNG).
Future<KycPickedFile?> pickKycProofFile() async {
  try {
    final files = await FilePicker.pickFiles(
      dialogTitle: 'Choose proof of address',
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png'],
    );
    if (files.isEmpty) return null;
    final file = files.first;
    final bytes = await file.readAsBytes();
    return KycPickedFile(bytes: bytes, filename: file.name);
  } catch (error) {
    throw KycPickException(_pickerErrorMessage(error));
  }
}
