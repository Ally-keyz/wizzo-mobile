/// Seller verification (KYC) models mirroring `/api/v1/kyc`.
library;

enum KycStatus { draft, underReview, infoRequested, verified, rejected }

KycStatus kycStatusFrom(String? raw) {
  switch (raw) {
    case 'draft':
      return KycStatus.draft;
    case 'under_review':
      return KycStatus.underReview;
    case 'info_requested':
      return KycStatus.infoRequested;
    case 'verified':
      return KycStatus.verified;
    case 'rejected':
      return KycStatus.rejected;
    default:
      return KycStatus.draft;
  }
}

extension KycStatusX on KycStatus {
  String get apiValue => switch (this) {
    KycStatus.draft => 'draft',
    KycStatus.underReview => 'under_review',
    KycStatus.infoRequested => 'info_requested',
    KycStatus.verified => 'verified',
    KycStatus.rejected => 'rejected',
  };

  String get label => switch (this) {
    KycStatus.draft => 'Draft',
    KycStatus.underReview => 'Pending',
    KycStatus.infoRequested => 'Request Additional Documents',
    KycStatus.verified => 'Approved',
    KycStatus.rejected => 'Rejected',
  };

  /// Kinyarwanda label shown beside the status on seller and admin screens.
  String get kinyarwanda => switch (this) {
    KycStatus.draft => 'Iracyandikwa',
    KycStatus.underReview => 'Bitegereje kugenzurwa',
    KycStatus.infoRequested => 'Gusaba ibindi byangombwa',
    KycStatus.verified => 'Byemewe',
    KycStatus.rejected => 'Byanzwe',
  };

  String get emoji => switch (this) {
    KycStatus.draft => '⚪',
    KycStatus.underReview => '🟡',
    KycStatus.infoRequested => '🔵',
    KycStatus.verified => '🟢',
    KycStatus.rejected => '🔴',
  };

  /// e.g. "🟡 Pending — Bitegereje kugenzurwa"
  String get monitorLabel => '$emoji $label — $kinyarwanda';

  bool get isEditable =>
      this == KycStatus.draft || this == KycStatus.infoRequested;
}

class KycDocument {
  const KycDocument({
    required this.id,
    required this.kind,
    this.idType,
    this.proofType,
    required this.mimeType,
    required this.sizeBytes,
    this.uploadedAt,
  });

  final String id;
  final String kind;
  final String? idType;
  final String? proofType;
  final String mimeType;
  final int sizeBytes;
  final DateTime? uploadedAt;

  bool get isPdf => mimeType == 'application/pdf';

  factory KycDocument.fromApi(dynamic json) {
    final map = json is Map<String, dynamic> ? json : <String, dynamic>{};
    return KycDocument(
      id: (map['id'] ?? map['_id'] ?? '').toString(),
      kind: (map['kind'] ?? '').toString(),
      idType: map['idType']?.toString(),
      proofType: map['proofType']?.toString(),
      mimeType: (map['mimeType'] ?? '').toString(),
      sizeBytes: (map['sizeBytes'] as num?)?.toInt() ?? 0,
      uploadedAt: DateTime.tryParse((map['uploadedAt'] ?? '').toString()),
    );
  }
}

class KycHistoryEntry {
  const KycHistoryEntry({
    required this.status,
    this.at,
    this.actorRole,
    this.message,
  });

  final KycStatus status;
  final DateTime? at;
  final String? actorRole;
  final String? message;

  factory KycHistoryEntry.fromApi(dynamic json) {
    final map = json is Map<String, dynamic> ? json : <String, dynamic>{};
    return KycHistoryEntry(
      status: kycStatusFrom(map['status']?.toString()),
      at: DateTime.tryParse((map['at'] ?? '').toString()),
      actorRole: map['actorRole']?.toString(),
      message: map['message']?.toString(),
    );
  }
}

class KycApplication {
  const KycApplication({
    required this.id,
    required this.attempt,
    required this.status,
    required this.nextAction,
    required this.fullName,
    required this.email,
    required this.emailVerified,
    this.emailVerifiedAt,
    required this.phone,
    required this.country,
    required this.address,
    required this.city,
    required this.state,
    required this.postalCode,
    required this.shopName,
    required this.sellerType,
    this.idType,
    this.submittedAt,
    this.reviewedAt,
    this.reviewNote,
    this.consentAcceptedAt,
    this.consentVersion,
    required this.canEdit,
    this.documents = const [],
    this.history = const [],
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final int attempt;
  final KycStatus status;
  final String nextAction;
  final String fullName;
  final String email;
  final bool emailVerified;
  final DateTime? emailVerifiedAt;
  final String phone;
  final String country;
  final String address;
  final String city;
  final String state;
  final String postalCode;
  final String shopName;
  final String sellerType;
  final String? idType;
  final DateTime? submittedAt;
  final DateTime? reviewedAt;
  final String? reviewNote;
  final DateTime? consentAcceptedAt;
  final String? consentVersion;
  final bool canEdit;
  final List<KycDocument> documents;
  final List<KycHistoryEntry> history;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isEditable => status.isEditable;

  KycDocument? documentFor(String kind) {
    for (final doc in documents) {
      if (doc.kind == kind) return doc;
    }
    return null;
  }

  KycApplication copyWith({
    List<KycDocument>? documents,
    List<KycHistoryEntry>? history,
  }) {
    return KycApplication(
      id: id,
      attempt: attempt,
      status: status,
      nextAction: nextAction,
      fullName: fullName,
      email: email,
      emailVerified: emailVerified,
      emailVerifiedAt: emailVerifiedAt,
      phone: phone,
      country: country,
      address: address,
      city: city,
      state: state,
      postalCode: postalCode,
      shopName: shopName,
      sellerType: sellerType,
      idType: idType,
      submittedAt: submittedAt,
      reviewedAt: reviewedAt,
      reviewNote: reviewNote,
      consentAcceptedAt: consentAcceptedAt,
      consentVersion: consentVersion,
      canEdit: canEdit,
      documents: documents ?? this.documents,
      history: history ?? this.history,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  factory KycApplication.fromApi(dynamic json) {
    if (json is! Map<String, dynamic>) {
      throw const FormatException('Invalid seller application');
    }
    final docsRaw = json['documents'];
    final historyRaw = json['history'];
    return KycApplication(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      attempt: (json['attempt'] as num?)?.toInt() ?? 1,
      status: kycStatusFrom(json['status']?.toString()),
      nextAction: (json['nextAction'] ?? '').toString(),
      fullName: (json['fullName'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      emailVerified: json['emailVerified'] == true,
      emailVerifiedAt: DateTime.tryParse(
        (json['emailVerifiedAt'] ?? '').toString(),
      ),
      phone: (json['phone'] ?? '').toString(),
      country: (json['country'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      city: (json['city'] ?? '').toString(),
      state: (json['state'] ?? '').toString(),
      postalCode: (json['postalCode'] ?? json['zipCode'] ?? '').toString(),
      shopName: (json['shopName'] ?? '').toString(),
      sellerType: (json['sellerType'] ?? 'individual').toString(),
      idType: json['idType']?.toString(),
      submittedAt: DateTime.tryParse((json['submittedAt'] ?? '').toString()),
      reviewedAt: DateTime.tryParse((json['reviewedAt'] ?? '').toString()),
      reviewNote: json['reviewNote']?.toString(),
      consentAcceptedAt: DateTime.tryParse(
        (json['consentAcceptedAt'] ?? '').toString(),
      ),
      consentVersion: json['consentVersion']?.toString(),
      canEdit: json['canEdit'] == true,
      documents: docsRaw is List
          ? docsRaw.map(KycDocument.fromApi).toList()
          : const [],
      history: historyRaw is List
          ? historyRaw.map(KycHistoryEntry.fromApi).toList()
          : const [],
      createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()),
      updatedAt: DateTime.tryParse((json['updatedAt'] ?? '').toString()),
    );
  }
}

class KycConsent {
  const KycConsent({
    required this.version,
    required this.text,
  });

  final String version;
  final String text;

  static const fallback = KycConsent(
    version: '',
    text:
        'I confirm that the information and identity documents I have provided are accurate, belong to me, and may be used by WIZZO Marketplace to verify my identity.',
  );

  factory KycConsent.fromApi(dynamic json) {
    final map = json is Map<String, dynamic> ? json : <String, dynamic>{};
    return KycConsent(
      version: (map['version'] ?? '').toString(),
      text: (map['text'] ?? fallback.text).toString(),
    );
  }
}

class KycApplicationResponse {
  const KycApplicationResponse({this.application, required this.consent});

  final KycApplication? application;
  final KycConsent consent;

  factory KycApplicationResponse.fromApi(dynamic data) {
    final map = data is Map<String, dynamic> ? data : <String, dynamic>{};
    final appRaw = map['application'];
    return KycApplicationResponse(
      application: appRaw is Map<String, dynamic>
          ? KycApplication.fromApi(appRaw)
          : null,
      consent: KycConsent.fromApi(map['consent']),
    );
  }
}

class KycEmailCodeStatus {
  const KycEmailCodeStatus({
    required this.alreadyVerified,
    required this.email,
    this.expiresAt,
    required this.resendAfterSeconds,
    this.sendsRemaining,
  });

  final bool alreadyVerified;
  final String email;
  final DateTime? expiresAt;
  final int resendAfterSeconds;
  final int? sendsRemaining;

  factory KycEmailCodeStatus.fromApi(dynamic data) {
    final map = data is Map<String, dynamic> ? data : <String, dynamic>{};
    return KycEmailCodeStatus(
      alreadyVerified: map['alreadyVerified'] == true,
      email: (map['email'] ?? '').toString(),
      expiresAt: DateTime.tryParse((map['expiresAt'] ?? '').toString()),
      resendAfterSeconds: (map['resendAfterSeconds'] as num?)?.toInt() ?? 60,
      sendsRemaining: (map['sendsRemaining'] as num?)?.toInt(),
    );
  }
}

class KycOption {
  const KycOption({
    required this.value,
    required this.label,
    required this.description,
  });

  final String value;
  final String label;
  final String description;
}

const kKycIdTypes = <KycOption>[
  KycOption(
    value: 'passport',
    label: 'Passport',
    description: 'Photo page of your passport',
  ),
  KycOption(
    value: 'national_id',
    label: 'National ID card',
    description: 'Front and back of your ID card',
  ),
  KycOption(
    value: 'residence_permit',
    label: 'Residence permit',
    description: 'Front and back of your permit',
  ),
  KycOption(
    value: 'driving_licence',
    label: 'Driving licence',
    description: 'Front and back of your licence',
  ),
];

const kKycProofTypes = <KycOption>[
  KycOption(
    value: 'bank_statement',
    label: 'Bank statement',
    description: 'Recent statement showing your name and address',
  ),
  KycOption(
    value: 'utility_bill',
    label: 'Electricity or water bill',
    description: 'Recent utility bill in your name',
  ),
  KycOption(
    value: 'internet_or_phone_bill',
    label: 'Internet or phone bill',
    description: 'Recent internet or phone bill in your name',
  ),
  KycOption(
    value: 'residence_confirmation',
    label: 'Residence confirmation',
    description: 'Meldebescheinigung or local residence certificate',
  ),
];

String kycOptionLabel(List<KycOption> options, String? value) {
  for (final option in options) {
    if (option.value == value) return option.label;
  }
  return '—';
}

class KycPickedFile {
  const KycPickedFile({
    required this.bytes,
    required this.filename,
    this.mimeType,
  });

  final List<int> bytes;
  final String filename;
  final String? mimeType;

  int get sizeBytes => bytes.length;

  String get extension {
    final dot = filename.lastIndexOf('.');
    if (dot < 0 || dot == filename.length - 1) return '';
    return filename.substring(dot + 1).toLowerCase();
  }
}
