import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/l10n.dart';

import 'package:wizzo_market/core/theme/app_theme.dart';
import 'package:wizzo_market/features/kyc/models/kyc.dart';
import 'package:wizzo_market/features/kyc/presentation/seller_verification_steps.dart';

/// Regression coverage for narrow phones: the wizard footer puts Back and
/// Primary side by side, and the Back label previously overflowed its button
/// by ~12px at 360px screen width.
void main() {
  final application = KycApplication.fromApi({
    'id': 'app-1',
    'status': 'draft',
    'fullName': 'Amina Uwase',
    'email': 'amina@wizzo.test',
    'emailVerified': true,
    'phone': '+250 788 123 456',
    'country': 'Rwanda',
    'address': 'KG 11 Ave, Kigali',
    'shopName': 'Amina Crafts',
    'sellerType': 'individual',
    'canEdit': true,
    'documents': [
      {
        'id': 'doc-1',
        'kind': 'id_front',
        'idType': 'national_id',
        'mimeType': 'image/jpeg',
        'sizeBytes': 1200,
      },
      {
        'id': 'doc-2',
        'kind': 'selfie',
        'mimeType': 'image/jpeg',
        'sizeBytes': 1200,
      },
    ],
  });

  Future<void> pumpNarrow(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        child: localizedApp(
          Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              // Mirrors the wizard card's 16px inner padding (296px content).
              child: Container(padding: const EdgeInsets.all(16), child: child),
            ),
          ),
          theme: buildLightTheme(),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  }

  testWidgets('email verification footer fits at 360px width', (tester) async {
    await pumpNarrow(
      tester,
      KycStepTwo(
        application: application,
        onUpdated: (_) {},
        onNext: () {},
        onBack: () {},
      ),
    );
    expect(find.text('Back'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);
  });

  testWidgets('info + consent step footer with Skip fits at 360px width', (
    tester,
  ) async {
    await pumpNarrow(
      tester,
      KycStepFive(
        application: application,
        consent: const KycConsent(version: '2026-12-17', text: 'Consent text'),
        consentChecked: false,
        onConsentChange: (_) {},
        onDocumentChange: (_) {},
        onDocumentRemoved: (_) {},
        onSubmit: () async {},
        submitting: false,
        onBack: () {},
      ),
    );
    expect(find.text('Back'), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);
    expect(find.text('Submit Application'), findsOneWidget);
  });
}
