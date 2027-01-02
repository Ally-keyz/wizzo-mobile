import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/storage/app_prefs.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/w_widgets.dart';
import '../../auth/providers/auth_provider.dart';
import '../../seller/providers/seller_providers.dart';
import '../data/kyc_repository.dart';
import '../models/kyc.dart';
import '../utils/kyc_file_utils.dart';
import 'seller_verification_steps.dart';

const _stepMeta = <int, ({String title, String subtitle})>{
  1: (
    title: 'Seller information',
    subtitle: 'Tell us about you and the shop you want to open.',
  ),
  2: (
    title: 'Verify email',
    subtitle: "We'll send a 6-digit code to confirm your email address.",
  ),
  3: (
    title: 'Identity document',
    subtitle:
        'Upload clear photos of your government-issued identity document.',
  ),
  4: (
    title: 'Selfie with your ID',
    subtitle:
        'Take a selfie holding your passport or ID document next to your face.',
  ),
  5: (
    title: 'Business document (optional)',
    subtitle:
        'Proof of address or business document — recommended for business sellers.',
  ),
  6: (
    title: 'Application submitted',
    subtitle: 'Your seller application is now with our review team.',
  ),
};

int _deriveStep(KycApplication app) {
  final stepOneComplete =
      app.fullName.trim().length >= 2 &&
      isValidKycEmail(app.email) &&
      isValidKycPhone(app.phone) &&
      app.country.trim().isNotEmpty &&
      app.address.trim().length >= 3 &&
      app.city.trim().isNotEmpty &&
      app.state.trim().isNotEmpty &&
      app.postalCode.trim().isNotEmpty &&
      app.shopName.trim().length >= 2 &&
      app.sellerType.isNotEmpty;
  if (!stepOneComplete) return 1;
  if (!app.emailVerified) return 2;
  final idType = app.idType;
  final front = app.documentFor('id_front');
  final back = app.documentFor('id_back');
  final hasFront = idType != null && front != null && front.idType == idType;
  final hasBack = idType != null && back != null && back.idType == idType;
  if (idType == null || !hasFront || (idType != 'passport' && !hasBack)) {
    return 3;
  }
  if (app.documentFor('selfie') == null) return 4;
  return 5;
}

class SellerVerificationScreen extends ConsumerStatefulWidget {
  const SellerVerificationScreen({super.key});

  @override
  ConsumerState<SellerVerificationScreen> createState() =>
      _SellerVerificationScreenState();
}

class _SellerVerificationScreenState
    extends ConsumerState<SellerVerificationScreen> {
  static const _unloaded = '__unloaded__';

  bool _loading = true;
  String? _loadError;
  String _loadedUserId = _unloaded;
  KycApplication? _app;
  KycConsent _consent = KycConsent.fallback;
  int _step = 1;
  bool _starting = false;
  bool _submitting = false;
  bool _consentChecked = false;
  bool _showSubmitted = false;
  bool _roleSyncStarted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final auth = ref.read(authControllerProvider);
    _loadedUserId = auth.user?.id ?? '';
    if (!auth.isSignedIn) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadError = null;
          _app = null;
          _showSubmitted = false;
        });
      }
      return;
    }

    if (mounted) {
      setState(() {
        _loading = true;
        _loadError = null;
        _showSubmitted = false;
      });
    }
    try {
      final data = await ref.read(kycRepositoryProvider).getApplication();
      if (!mounted) return;
      final app = data.application;
      var step = 1;
      if (app != null && app.isEditable) {
        final saved = await AppPrefs.kycStep(app.id);
        step =
            saved ?? (app.status == KycStatus.infoRequested ? 1 : _deriveStep(app));
      }
      if (!mounted) return;
      setState(() {
        _app = app;
        _consent = data.consent;
        _step = step;
        _consentChecked = false;
        _loading = false;
      });
      if (app?.status == KycStatus.verified) {
        _syncVerifiedRole();
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = kycErrorMessage(
          error,
          'Could not load your seller application. Please try again.',
        );
      });
    }
  }

  /// After approval, refresh the token/user so the app knows the account now
  /// has the seller role. Best-effort; never blocks viewing the status.
  Future<void> _syncVerifiedRole() async {
    final auth = ref.read(authControllerProvider);
    if (!auth.isSignedIn) return;
    // A storefront fetched before approval is cached with pending flags; drop
    // it so the seller gate immediately sees the verified store.
    ref.invalidate(myStoreProvider);
    ref.invalidate(myKycApplicationProvider);
    if (auth.user?.isSeller == true || _roleSyncStarted) return;
    _roleSyncStarted = true;
    await ref.read(authControllerProvider.notifier).syncRoleWithStore();
    if (!mounted) return;
    // Allow a later refresh/manual retry if the network dropped mid-upgrade.
    if (ref.read(authControllerProvider).user?.isSeller != true) {
      _roleSyncStarted = false;
    }
    ref.invalidate(myStoreProvider);
    ref.invalidate(myKycApplicationProvider);
  }

  Future<void> _handleRegister() async {
    final auth = ref.read(authControllerProvider);
    if (!auth.isSignedIn) {
      context.push('/role-choice');
      return;
    }
    if (auth.user?.role == 'admin') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Admin accounts cannot apply as sellers.'),
        ),
      );
      return;
    }
    if (_starting) return;
    setState(() {
      _starting = true;
      _loadError = null;
    });
    try {
      final created = await ref.read(kycRepositoryProvider).createApplication();
      await AppPrefs.setKycStep(created.id, 1);
      if (!mounted) return;
      setState(() {
        _app = created;
        _step = 1;
        _consentChecked = false;
        _showSubmitted = false;
      });
      ref.invalidate(myKycApplicationProvider);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              kycErrorMessage(
                error,
                'Could not start your seller application. Please try again.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  Future<void> _goToStep(int step) async {
    if (step < 1 || step > 6) return;
    setState(() => _step = step);
    final app = _app;
    if (app != null && step >= 1 && step <= 5) {
      await AppPrefs.setKycStep(app.id, step);
    }
  }

  void _handleBack() {
    // Once submitted, the application is locked for review; Back leaves the
    // wizard instead of reopening the editable step 5 form.
    if (_showSubmitted || _step >= 6) {
      _goDashboard();
      return;
    }
    if (_step > 1) {
      _goToStep(_step - 1);
      return;
    }
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      context.go('/home');
    }
  }

  void _handleUpdated(KycApplication updated) {
    if (!mounted) return;
    setState(() => _app = updated);
    ref.invalidate(myKycApplicationProvider);
  }

  void _handleStepOneNext(KycApplication updated) {
    _handleUpdated(updated);
    if (updated.emailVerified) {
      final derived = _deriveStep(updated);
      _goToStep(derived < 3 ? 3 : derived);
    } else {
      _goToStep(2);
    }
  }

  void _handleDocumentChange(KycDocument document) {
    final app = _app;
    if (app == null) return;
    setState(() {
      _app = app.copyWith(
        documents: [
          ...app.documents.where((item) => item.kind != document.kind),
          document,
        ],
      );
    });
    ref.invalidate(myKycApplicationProvider);
  }

  void _handleDocumentRemoved(String documentId) {
    final app = _app;
    if (app == null) return;
    setState(() {
      _app = app.copyWith(
        documents: app.documents
            .where((item) => item.id != documentId)
            .toList(),
      );
    });
    ref.invalidate(myKycApplicationProvider);
  }

  Future<void> _submit() async {
    setState(() => _submitting = true);
    try {
      final updated = await ref
          .read(kycRepositoryProvider)
          .submitApplication();
      await AppPrefs.clearKycStep(updated.id);
      if (!mounted) return;
      setState(() {
        _app = updated;
        _showSubmitted = true;
        _step = 6;
      });
      ref.invalidate(myKycApplicationProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Application submitted for review')),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _goDashboard() async {
    final app = _app;
    final auth = ref.read(authControllerProvider);
    final verified = app?.status == KycStatus.verified;
    if (verified) {
      ref.invalidate(myStoreProvider);
      if (auth.user?.isSeller != true) {
        await ref.read(authControllerProvider.notifier).syncRoleWithStore();
      }
      ref.invalidate(myStoreProvider);
      ref.invalidate(myKycApplicationProvider);
    }
    if (!mounted) return;
    context.go(verified ? '/seller' : '/account');
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final userId = auth.isSignedIn ? auth.user!.id : '';
    if (!_loading && userId != _loadedUserId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _load();
      });
    }

    if (auth.initializing || _loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_loadError != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Seller Verification')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.cloud_off,
                  size: 46,
                  color: Theme.of(context).colorScheme.error,
                ),
                const SizedBox(height: 14),
                Text(
                  "Couldn't load your application",
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _loadError!,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: _load,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Try again'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final app = _app;
    if (!auth.isSignedIn || app == null) {
      return _KycIntroView(
        isSignedIn: auth.isSignedIn,
        isAdmin: auth.user?.role == 'admin',
        starting: _starting,
        onRegister: _handleRegister,
        onSignIn: () => context.push('/login'),
      );
    }

    if (!_showSubmitted && !app.isEditable) {
      return _KycStatusView(
        application: app,
        starting: _starting,
        isSeller: auth.user?.isSeller == true,
        onReapply: _handleRegister,
        onDashboard: _goDashboard,
        onRefresh: _load,
      );
    }

    return _buildWizard(context, app);
  }

  Widget _buildWizard(BuildContext context, KycApplication app) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final meta = _stepMeta[_step] ?? _stepMeta[1]!;
    final infoRequested = app.status == KycStatus.infoRequested;

    return PopScope(
      canPop: _step <= 1,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _step > 1) _handleBack();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Back',
            icon: const Icon(Icons.arrow_back),
            onPressed: _handleBack,
          ),
          title: const Text('Seller Verification'),
        ),
        body: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'SELLER VERIFICATION',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.1,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            meta.title,
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            meta.subtitle,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.secondaryContainer,
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                      child: Text(
                        'Step $_step of 6',
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                WStepBars(count: 6, index: _step - 1),
                const SizedBox(height: 16),
                if (infoRequested) ...[
                  KycInfoBanner(
                    icon: Icons.info_outline,
                    title: '🔵 Request Additional Documents — Gusaba ibindi byangombwa',
                    message:
                        app.reviewNote ??
                        'Please review your details and documents, update anything that needs changing, and resubmit your application.',
                    tone: KycInfoTone.info,
                  ),
                  const SizedBox(height: 14),
                ],
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: scheme.outlineVariant),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.04),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: _buildStep(app),
                ),
                if (_step < 6)
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Text(
                      'Your progress is saved at each step. You can leave and resume this application at any time.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontSize: 11.5,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStep(KycApplication app) {
    switch (_step) {
      case 1:
        return KycStepOne(
          key: ValueKey('kyc-step1-${app.id}'),
          application: app,
          onSaved: _handleUpdated,
          onNext: _handleStepOneNext,
          onBack: _handleBack,
        );
      case 2:
        return KycStepTwo(
          key: ValueKey('kyc-step2-${app.id}'),
          application: app,
          onUpdated: _handleUpdated,
          onNext: () => _goToStep(3),
          onBack: _handleBack,
        );
      case 3:
        return KycStepThree(
          key: ValueKey('kyc-step3-${app.id}'),
          application: app,
          onUpdated: _handleUpdated,
          onDocumentChange: _handleDocumentChange,
          onDocumentRemoved: _handleDocumentRemoved,
          onNext: () => _goToStep(4),
          onBack: _handleBack,
        );
      case 4:
        return KycStepFour(
          key: ValueKey('kyc-step4-${app.id}'),
          application: app,
          onDocumentChange: _handleDocumentChange,
          onDocumentRemoved: _handleDocumentRemoved,
          onNext: () => _goToStep(5),
          onBack: _handleBack,
        );
      case 5:
        return KycStepFive(
          key: ValueKey('kyc-step5-${app.id}'),
          application: app,
          consent: _consent,
          consentChecked: _consentChecked,
          onConsentChange: (value) => setState(() => _consentChecked = value),
          onDocumentChange: _handleDocumentChange,
          onDocumentRemoved: _handleDocumentRemoved,
          onSubmit: _submit,
          submitting: _submitting,
          onBack: _handleBack,
        );
      case 6:
      default:
        return KycStepSix(onDashboard: _goDashboard);
    }
  }
}

/* ------------------------------------------------------------------ */
/*  Intro                                                              */
/* ------------------------------------------------------------------ */

class _IntroPoint {
  const _IntroPoint({
    required this.icon,
    required this.title,
    required this.description,
  });
  final IconData icon;
  final String title;
  final String description;
}

const _introPoints = <_IntroPoint>[
  _IntroPoint(
    icon: Icons.person_add_alt_1_outlined,
    title: 'Create a seller account',
    description: 'Tell us about you and the shop you want to open.',
  ),
  _IntroPoint(
    icon: Icons.verified_user_outlined,
    title: 'Verify your identity',
    description: 'Confirm your email and upload a few clear photos.',
  ),
  _IntroPoint(
    icon: Icons.fact_check_outlined,
    title: 'Get approved by our team',
    description:
        'Our review team checks your application within 1–3 business days.',
  ),
  _IntroPoint(
    icon: Icons.storefront_outlined,
    title: 'Start selling your products',
    description:
        'Once approved, add products and start selling across Africa & Europe.',
  ),
];

class _KycIntroView extends StatefulWidget {
  const _KycIntroView({
    required this.isSignedIn,
    required this.isAdmin,
    required this.starting,
    required this.onRegister,
    required this.onSignIn,
  });

  final bool isSignedIn;
  final bool isAdmin;
  final bool starting;
  final VoidCallback onRegister;
  final VoidCallback onSignIn;

  @override
  State<_KycIntroView> createState() => _KycIntroViewState();
}

class _KycIntroViewState extends State<_KycIntroView> {
  final _learnKey = GlobalKey();

  Future<void> _scrollToLearnMore() async {
    final ctx = _learnKey.currentContext;
    if (ctx == null) return;
    await Scrollable.ensureVisible(
      ctx,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOut,
      alignment: 0.05,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = context.appColors;
    return Scaffold(
      appBar: AppBar(title: const Text('Seller Verification')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: const LinearGradient(
                  colors: [Color(0xFF0B0E1A), Color(0xFF22243A)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.verified_user_outlined,
                          size: 15,
                          color: Palette.gold,
                        ),
                        SizedBox(width: 6),
                        Text(
                          'SELLER VERIFICATION',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Become a Seller',
                    style: theme.textTheme.headlineMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Start selling to thousands of customers across Africa & Europe.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: Colors.white.withValues(alpha: 0.82),
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (widget.isAdmin)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: colors.warningContainer.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: colors.warning.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Text(
                        'Admin accounts cannot apply as sellers. Sign in with a buyer account to apply.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: const Color(0xFFFFE9A8),
                          height: 1.35,
                        ),
                      ),
                    )
                  else ...[
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: widget.starting ? null : widget.onRegister,
                        icon: widget.starting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.person_add_alt_1_outlined, size: 20),
                        label: Text(
                          widget.starting
                              ? 'Preparing your application…'
                              : widget.isSignedIn
                              ? 'Start verification'
                              : 'Register as a Seller',
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: _scrollToLearnMore,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white38),
                        ),
                        child: const Text('Learn More'),
                      ),
                    ),
                  ],
                  if (!widget.isSignedIn) ...[
                    const SizedBox(height: 14),
                    Center(
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'Already have an account?',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: Colors.white70,
                            ),
                          ),
                          TextButton(
                            onPressed: widget.onSignIn,
                            style: TextButton.styleFrom(
                              foregroundColor: Palette.gold,
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              minimumSize: const Size(0, 32),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: const Text('Sign in'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                const Icon(Icons.lock_outline, size: 16, color: Palette.gold),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Your documents are stored privately and reviewed only by our verification team.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Text(
              'Required information',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            for (final item in const [
              (
                Icons.badge_outlined,
                'Identity document',
                "A valid government-issued ID (e.g. national ID, passport, or driver's licence).",
              ),
              (
                Icons.camera_alt_outlined,
                'Selfie holding your ID',
                'A clear selfie of you holding the same ID next to your face for identity verification.',
              ),
              (
                Icons.business_outlined,
                'Business document (if applicable)',
                'A business registration or relevant document (e.g. business licence or certificate).',
              ),
            ]) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: scheme.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(item.$1, size: 20, color: Palette.gold),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.$2,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            item.$3,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
            const SizedBox(height: 20),
            Container(key: _learnKey),
            Text(
              'How it works',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Four simple steps from creating your account to opening your shop.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < _introPoints.length; i++) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: scheme.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: Palette.gold.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        _introPoints[i].icon,
                        color: const Color(0xFF9A7B00),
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
                                  _introPoints[i].title,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Text(
                                '0${i + 1}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            _introPoints[i].description,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (i < _introPoints.length - 1) const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }
}

/* ------------------------------------------------------------------ */
/*  Status view                                                        */
/* ------------------------------------------------------------------ */

class _KycStatusView extends StatelessWidget {
  const _KycStatusView({
    required this.application,
    required this.starting,
    required this.isSeller,
    required this.onReapply,
    required this.onDashboard,
    required this.onRefresh,
  });

  final KycApplication application;
  final bool starting;
  final bool isSeller;
  final VoidCallback onReapply;
  final VoidCallback onDashboard;
  final VoidCallback onRefresh;

  String _date(DateTime? value) {
    if (value == null) return '—';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final local = value.toLocal();
    return '${months[local.month - 1]} ${local.day}, ${local.year}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = context.appColors;
    final status = application.status;
    final verified = status == KycStatus.verified;
    final rejected = status == KycStatus.rejected;
    final pending = status == KycStatus.underReview;

    final Color accent = verified
        ? colors.success
        : rejected
        ? scheme.error
        : const Color(0xFFD97706);
    final Color accentBg = verified
        ? colors.successContainer
        : rejected
        ? scheme.errorContainer
        : colors.warningContainer;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Seller Verification'),
        actions: [
          IconButton(
            tooltip: 'Refresh status',
            onPressed: onRefresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      color: accentBg,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Icon(
                      verified
                          ? Icons.verified_user_outlined
                          : rejected
                          ? Icons.cancel_outlined
                          : Icons.hourglass_top_outlined,
                      size: 38,
                      color: accent,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: accentBg,
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: accent.withValues(alpha: 0.35)),
                  ),
                  child: Text(
                    status.monitorLabel,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  verified
                      ? "You're a verified seller"
                      : rejected
                      ? 'Application not approved'
                      : 'Application under review',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  verified
                      ? '${application.shopName} is verified. You can now add products and start selling on WIZZO Marketplace.'
                      : pending
                      ? 'We received your application for ${application.shopName} on ${_date(application.submittedAt)}. Our team reviews identity documents within 1–3 business days and will email you as soon as there is an update.'
                      : 'We could not approve the seller application for ${application.shopName}. You can update your details and submit a new application.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.45,
                  ),
                ),
                if (pending || verified) ...[
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest.withValues(
                        alpha: 0.35,
                      ),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: scheme.outlineVariant),
                    ),
                    child: Column(
                      children: [
                        _StatusRow(
                          label: 'Verification status',
                          value: status.monitorLabel,
                        ),
                        const SizedBox(height: 8),
                        _StatusRow(
                          label: 'Submitted',
                          value: _date(application.submittedAt),
                        ),
                        const SizedBox(height: 8),
                        _StatusRow(
                          label: 'Attempt',
                          value: '#${application.attempt}',
                        ),
                      ],
                    ),
                  ),
                ],
                if (rejected) ...[
                  if (application.reviewNote != null &&
                      application.reviewNote!.trim().isNotEmpty) ...[
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: scheme.errorContainer.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: scheme.error.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.error_outline,
                                size: 18,
                                color: scheme.error,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Reason from our review team',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.error,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            application.reviewNote!,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 52,
                    child: FilledButton.icon(
                      onPressed: starting ? null : onReapply,
                      icon: starting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.refresh, size: 19),
                      label: Text(starting ? 'Preparing…' : 'Reapply'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 52,
                    child: OutlinedButton(
                      onPressed: onDashboard,
                      child: const Text('Back to Dashboard'),
                    ),
                  ),
                ] else ...[
                  const SizedBox(height: 22),
                  SizedBox(
                    height: 52,
                    child: FilledButton(
                      onPressed: onDashboard,
                      child: Text(
                        verified && isSeller
                            ? 'Go to Seller Dashboard'
                            : 'Back to Dashboard',
                      ),
                    ),
                  ),
                  if (pending) ...[
                    const SizedBox(height: 10),
                    TextButton.icon(
                      onPressed: onRefresh,
                      icon: const Icon(Icons.refresh, size: 17),
                      label: const Text('Refresh status'),
                    ),
                  ],
                ],
                if (application.history.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  Text(
                    'Application history',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final entry in application.history.reversed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            margin: const EdgeInsets.only(top: 5),
                            decoration: const BoxDecoration(
                              color: Palette.gold,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  entry.status.label,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (entry.message != null &&
                                    entry.message!.trim().isNotEmpty)
                                  Text(
                                    entry.message!,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                      height: 1.35,
                                    ),
                                  ),
                                Text(
                                  _date(entry.at),
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: scheme.outline,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        Text(
          value,
          style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}
