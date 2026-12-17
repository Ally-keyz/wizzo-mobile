import 'package:flutter_test/flutter_test.dart';

import 'package:wizzo_market/features/catalog/models/seller.dart';
import 'package:wizzo_market/features/kyc/models/kyc.dart';
import 'package:wizzo_market/features/kyc/utils/kyc_file_utils.dart';
import 'package:wizzo_market/features/notifications/models/notification.dart';

void main() {
  group('KycApplication.fromApi', () {
    final payload = {
      'id': 'app-1',
      'attempt': 2,
      'status': 'info_requested',
      'nextAction': 'update_and_resubmit',
      'fullName': 'Amina Uwase',
      'email': 'amina@wizzo.test',
      'emailVerified': true,
      'phone': '+250 788 123 456',
      'country': 'Rwanda',
      'address': 'KG 11 Ave, Kigali',
      'shopName': 'Amina Crafts',
      'sellerType': 'individual',
      'idType': 'passport',
      'submittedAt': '2026-12-16T10:00:00.000Z',
      'reviewNote': 'Please upload a clearer selfie.',
      'canEdit': true,
      'documents': [
        {
          'id': 'doc-1',
          'kind': 'selfie',
          'mimeType': 'image/jpeg',
          'sizeBytes': 1200,
          'uploadedAt': '2026-12-16T09:00:00.000Z',
        },
        {
          'id': 'doc-2',
          'kind': 'proof_of_address',
          'proofType': 'bank_statement',
          'mimeType': 'application/pdf',
          'sizeBytes': 2048,
        },
      ],
      'history': [
        {
          'status': 'under_review',
          'at': '2026-12-16T10:00:00.000Z',
          'actorRole': 'seller',
          'message': 'Application submitted',
        },
        {
          'status': 'info_requested',
          'at': '2026-12-16T11:00:00.000Z',
          'actorRole': 'admin',
          'message': 'Please upload a clearer selfie.',
        },
      ],
    };

    test('parses status, editable state, documents and history', () {
      final app = KycApplication.fromApi(payload);
      expect(app.id, 'app-1');
      expect(app.attempt, 2);
      expect(app.status, KycStatus.infoRequested);
      expect(app.status.label, 'Information Requested');
      expect(app.isEditable, isTrue);
      expect(app.emailVerified, isTrue);
      expect(app.idType, 'passport');
      expect(app.reviewNote, 'Please upload a clearer selfie.');
      expect(app.documents, hasLength(2));
      expect(app.documentFor('selfie')?.id, 'doc-1');
      expect(app.documentFor('proof_of_address')?.isPdf, isTrue);
      expect(app.documentFor('proof_of_address')?.proofType, 'bank_statement');
      expect(app.history.last.actorRole, 'admin');
      expect(app.history.last.message, contains('clearer selfie'));
    });

    test('copyWith replaces uploaded documents while keeping the same application', () {
      final app = KycApplication.fromApi(payload);
      final updated = app.copyWith(
        documents: [
          ...app.documents.where((d) => d.kind != 'selfie'),
          const KycDocument(
            id: 'doc-3',
            kind: 'selfie',
            mimeType: 'image/png',
            sizeBytes: 900,
          ),
        ],
      );
      expect(updated.id, app.id);
      expect(updated.documents.where((d) => d.kind == 'selfie'), hasLength(1));
      expect(updated.documentFor('selfie')?.id, 'doc-3');
      expect(updated.documentFor('proof_of_address')?.id, 'doc-2');
    });

    test('rejected and verified applications are not editable', () {
      final rejected = KycApplication.fromApi({
        ...payload,
        'status': 'rejected',
        'canEdit': false,
      });
      final verified = KycApplication.fromApi({
        ...payload,
        'status': 'verified',
        'canEdit': false,
      });
      expect(rejected.status, KycStatus.rejected);
      expect(rejected.isEditable, isFalse);
      expect(verified.status, KycStatus.verified);
      expect(verified.isEditable, isFalse);
    });

    test('consent falls back to safe copy when the server omits fields', () {
      final response = KycApplicationResponse.fromApi({});
      expect(response.application, isNull);
      expect(response.consent.text, contains('identity documents'));
    });
  });

  group('KYC validation helpers', () {
    test('requires an international phone format with country code', () {
      expect(isValidKycPhone('+250 788 123 456'), isTrue);
      expect(isValidKycPhone('+250788123456'), isTrue);
      expect(isValidKycPhone('0788123456'), isFalse);
      expect(isValidKycPhone('+250 788'), isFalse);
      expect(isValidKycEmail('amina@wizzo.test'), isTrue);
      expect(isValidKycEmail('not-an-email'), isFalse);
    });

    test('validates extensions and the 10 MB limit', () {
      final jpeg = KycPickedFile(bytes: [1, 2, 3], filename: 'front.jpg');
      final pdf = KycPickedFile(bytes: [1, 2, 3], filename: 'bill.pdf');
      final heic = KycPickedFile(bytes: [1, 2, 3], filename: 'selfie.heic');
      final huge = KycPickedFile(
        bytes: List<int>.filled(kKycMaxFileBytes + 1, 0),
        filename: 'huge.jpg',
      );

      expect(validateKycFile(jpeg, allowPdf: false), isNull);
      expect(validateKycFile(pdf, allowPdf: false), isNotNull);
      expect(validateKycFile(pdf, allowPdf: true), isNull);
      expect(validateKycFile(heic, allowPdf: false), isNotNull);
      expect(validateKycFile(huge, allowPdf: true), contains('10 MB'));
    });
  });

  group('public shop + seller verification notification', () {
    test('shop shows verified badge, city/country and member since', () {
      final seller = Seller.fromApi({
        '_id': 'seller-1',
        'userId': {'_id': 'user-1', 'fullName': 'Amina Uwase'},
        'storeName': 'Amina Crafts',
        'storeSlug': 'amina-crafts',
        'city': 'Kigali',
        'district': 'Gasabo',
        'country': 'Rwanda',
        'verified': true,
        'verifiedBadge': true,
        'memberSince': '2025-04-12T00:00:00.000Z',
        'ratingAvg': 4.5,
        'ratingCount': 12,
        'productsCount': 8,
        'followersCount': 34,
        'isFollowing': false,
        'paymentMethodsAccepted': ['momo', 'cash_on_delivery', 'momo'],
      });
      expect(seller.verified, isTrue);
      expect(seller.cityCountryLabel, 'Kigali, Rwanda');
      expect(seller.cityCountryLabel, isNot(contains('Gasabo')));
      expect(seller.memberSince?.year, 2025);
      expect(seller.ratingCount, 12);
      expect(seller.followersCount, 34);
      expect(seller.paymentMethodsAccepted, ['momo', 'cash_on_delivery']);
    });

    test('seller_verification notification routes to the KYC screen', () {
      final n = AppNotification.fromApi({
        'id': 'n-1',
        'type': 'seller_verification',
        'title': 'Seller application update',
        'body': 'Your seller application was not approved.',
        'data': {
          'type': 'seller_verification',
          'status': 'rejected',
          'applicationId': 'app-1',
          'target': '/seller/verification',
        },
      });
      expect(n.target?.kind, NotificationTargetKind.sellerVerification);
      expect(n.type, NotificationType.system);
    });
  });
}
