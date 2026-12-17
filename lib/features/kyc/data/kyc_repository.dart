import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_providers.dart';
import '../models/kyc.dart';

/// Seller verification (KYC) endpoints against the shared Wizzo backend.
class KycRepository {
  KycRepository(this._api);

  final ApiClient _api;

  Future<KycApplicationResponse> getApplication() async {
    final data = await _api.get('/kyc/application');
    return KycApplicationResponse.fromApi(data);
  }

  Future<KycApplication> createApplication() async {
    final data = await _api.post('/kyc/application', body: const {});
    return KycApplication.fromApi(data);
  }

  Future<KycApplication> updateApplication(
    Map<String, dynamic> fields,
  ) async {
    final data = await _api.patch('/kyc/application', body: fields);
    return KycApplication.fromApi(data);
  }

  Future<KycEmailCodeStatus> sendEmailCode() async {
    final data = await _api.post(
      '/kyc/application/email/send-code',
      body: const {},
    );
    return KycEmailCodeStatus.fromApi(data);
  }

  Future<KycApplication> verifyEmailCode(String code) async {
    final data = await _api.post(
      '/kyc/application/email/verify-code',
      body: {'code': code.trim()},
    );
    return KycApplication.fromApi(data);
  }

  Future<KycDocument> uploadDocument({
    required String kind,
    required KycPickedFile file,
    String? proofType,
    String? idType,
  }) async {
    final data = await _api.postMultipart(
      '/kyc/application/documents',
      fields: {
        'kind': kind,
        if (proofType != null && proofType.isNotEmpty) 'proofType': proofType,
        if (idType != null && idType.isNotEmpty) 'idType': idType,
      },
      fieldName: 'file',
      bytes: file.bytes,
      filename: file.filename,
    );
    return KycDocument.fromApi(data);
  }

  Future<void> deleteDocument(String documentId) async {
    await _api.delete('/kyc/application/documents/$documentId');
  }

  Future<KycApplication> submitApplication() async {
    final data = await _api.post(
      '/kyc/application/submit',
      body: const {'consent': true},
    );
    return KycApplication.fromApi(data);
  }

  Future<void> withdrawApplication() async {
    await _api.delete('/kyc/application');
  }

  /// Authorised document bytes for previews; never a public storage URL.
  Future<Uint8List> getDocumentBytes(String documentId) {
    return _api.getBytes('/kyc/documents/$documentId/content');
  }
}

final kycRepositoryProvider = Provider<KycRepository>((ref) {
  return KycRepository(ref.watch(apiClientProvider));
});

/// Fresh seller-application status for gates, status screens and resume.
final myKycApplicationProvider =
    FutureProvider.autoDispose<KycApplicationResponse>((ref) {
      return ref.watch(kycRepositoryProvider).getApplication();
    });
