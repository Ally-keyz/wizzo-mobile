import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/app_colors.dart';
import '../data/kyc_repository.dart';
import '../models/kyc.dart';
import '../utils/kyc_countries.dart';
import '../utils/kyc_file_utils.dart';
import 'kyc_document_preview.dart';
import 'selfie_camera_screen.dart';

/* ------------------------------------------------------------------ */
/*  Shared widgets                                                     */
/* ------------------------------------------------------------------ */

class KycErrorBanner extends StatelessWidget {
  const KycErrorBanner({super.key, required this.message, this.actionLabel, this.onAction});
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.errorContainer.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.error.withValues(alpha: 0.28)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, size: 19, color: scheme.error),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: scheme.onErrorContainer,
                height: 1.35,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(width: 8),
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}

class KycInfoBanner extends StatelessWidget {
  const KycInfoBanner({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.tone = KycInfoTone.neutral,
  });

  final IconData icon;
  final String title;
  final String message;
  final KycInfoTone tone;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = context.appColors;
    final (Color bg, Color border, Color fg) = switch (tone) {
      KycInfoTone.neutral => (
        scheme.surfaceContainerHighest.withValues(alpha: 0.55),
        scheme.outlineVariant,
        scheme.onSurface,
      ),
      KycInfoTone.warning => (
        colors.warningContainer.withValues(alpha: 0.6),
        colors.warning.withValues(alpha: 0.4),
        colors.onWarningContainer,
      ),
      KycInfoTone.success => (
        colors.successContainer.withValues(alpha: 0.65),
        colors.success.withValues(alpha: 0.35),
        colors.onSuccessContainer,
      ),
      KycInfoTone.info => (
        colors.infoContainer.withValues(alpha: 0.55),
        colors.info.withValues(alpha: 0.4),
        colors.info,
      ),
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: fg.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 20, color: fg),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  message,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: fg.withValues(alpha: 0.86),
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

enum KycInfoTone { neutral, warning, success, info }

class _FooterButton extends StatelessWidget {
  const _FooterButton({
    required this.label,
    required this.onPressed,
    this.busy = false,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final child = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (busy)
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        else if (icon != null)
          Icon(icon, size: 18),
        if (busy || icon != null) const SizedBox(width: 8),
        Flexible(
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ],
    );
    return FilledButton(
      onPressed: busy ? null : onPressed,
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        minimumSize: const Size(0, 52),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: child,
    );
  }
}

class _StepFooter extends StatelessWidget {
  const _StepFooter({
    required this.onBack,
    this.backDisabled = false,
    required this.primaryLabel,
    required this.onPrimary,
    this.primaryBusy = false,
    this.primaryEnabled = true,
    this.primaryIcon,
    this.secondaryLabel,
    this.onSecondary,
    this.secondaryEnabled = true,
  });

  final VoidCallback onBack;
  final bool backDisabled;
  final String primaryLabel;
  final VoidCallback onPrimary;
  final bool primaryBusy;
  final bool primaryEnabled;
  final IconData? primaryIcon;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final bool secondaryEnabled;

  @override
  Widget build(BuildContext context) {
    // Compact padding + an ellipsis-safe label keep the Back button inside its
    // 1/3 share of the footer on narrow phones (the default 24px button padding
    // made it overflow by ~12px at 360px width).
    final compactButtonStyle = OutlinedButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      minimumSize: const Size(0, 52),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
    final back = OutlinedButton(
      onPressed: backDisabled ? null : onBack,
      style: compactButtonStyle,
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.arrow_back, size: 18),
          SizedBox(width: 4),
          Flexible(
            child: Text('Back', maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    );
    final primary = _FooterButton(
      label: primaryLabel,
      onPressed: primaryEnabled ? onPrimary : null,
      busy: primaryBusy,
      icon: primaryIcon,
    );

    if (secondaryLabel != null) {
      return Padding(
        padding: const EdgeInsets.only(top: 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: 52, child: primary),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: SizedBox(height: 52, child: back)),
                const SizedBox(width: 10),
                Expanded(
                  child: SizedBox(
                    height: 52,
                    child: OutlinedButton(
                      onPressed: secondaryEnabled && !primaryBusy
                          ? onSecondary
                          : null,
                      style: compactButtonStyle,
                      child: Text(
                        secondaryLabel!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Row(
        children: [
          Expanded(child: SizedBox(height: 52, child: back)),
          const SizedBox(width: 12),
          Expanded(flex: 2, child: SizedBox(height: 52, child: primary)),
        ],
      ),
    );
  }
}

class _SelectableCard extends StatelessWidget {
  const _SelectableCard({
    required this.title,
    required this.description,
    required this.selected,
    required this.onTap,
    this.icon,
    this.enabled = true,
  });

  final String title;
  final String description;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Opacity(
      opacity: enabled ? 1 : 0.65,
      child: Material(
        color: selected
            ? Palette.gold.withValues(alpha: 0.14)
            : scheme.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? Palette.gold : scheme.outlineVariant,
                width: selected ? 1.6 : 1,
              ),
            ),
            child: Row(
              children: [
                if (icon != null) ...[
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: selected ? Palette.gold : scheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      icon,
                      size: 20,
                      color: selected ? Colors.black : scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        description,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
                if (selected) ...[
                  const SizedBox(width: 8),
                  const Icon(Icons.check_circle, color: Palette.gold, size: 22),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _UploadChoiceButtons extends StatelessWidget {
  const _UploadChoiceButtons({
    required this.onCamera,
    required this.onGallery,
    this.onFile,
    this.fileLabel = 'Choose file',
    this.busy = false,
  });

  final VoidCallback onCamera;
  final VoidCallback onGallery;
  final VoidCallback? onFile;
  final String fileLabel;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: busy ? null : onCamera,
                icon: const Icon(Icons.photo_camera_outlined, size: 19),
                label: const Text('Take photo', maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: busy ? null : onGallery,
                icon: const Icon(Icons.photo_library_outlined, size: 19),
                label: const Text('Gallery', maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ),
          ],
        ),
        if (onFile != null) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: busy ? null : onFile,
            icon: const Icon(Icons.upload_file_outlined, size: 19),
            label: Text(fileLabel),
          ),
        ],
      ],
    );
  }
}

class _UploadProgress extends StatelessWidget {
  const _UploadProgress({this.label = 'Uploading…'});
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2.4),
          ),
          const SizedBox(width: 10),
          Text(label, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    );
  }
}

/* ------------------------------------------------------------------ */
/*  Step 1 — Seller information                                        */
/* ------------------------------------------------------------------ */

class KycStepOne extends ConsumerStatefulWidget {
  const KycStepOne({
    super.key,
    required this.application,
    required this.onSaved,
    required this.onNext,
    required this.onBack,
  });

  final KycApplication application;
  final ValueChanged<KycApplication> onSaved;
  final ValueChanged<KycApplication> onNext;
  final VoidCallback onBack;

  @override
  ConsumerState<KycStepOne> createState() => _KycStepOneState();
}

class _KycStepOneState extends ConsumerState<KycStepOne> {
  late final TextEditingController _fullName;
  late final TextEditingController _email;
  late final TextEditingController _phone;
  late final TextEditingController _address;
  late final TextEditingController _city;
  late final TextEditingController _state;
  late final TextEditingController _postalCode;
  late final TextEditingController _shopName;
  late String _country;
  late String _sellerType;

  final Map<String, String?> _errors = {};
  String? _serverError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final app = widget.application;
    _fullName = TextEditingController(text: app.fullName);
    _email = TextEditingController(text: app.email);
    _phone = TextEditingController(text: app.phone);
    _address = TextEditingController(text: app.address);
    _city = TextEditingController(text: app.city);
    _state = TextEditingController(text: app.state);
    _postalCode = TextEditingController(text: app.postalCode);
    _shopName = TextEditingController(text: app.shopName);
    _country = app.country.trim();
    _sellerType = app.sellerType;
  }

  @override
  void dispose() {
    _fullName.dispose();
    _email.dispose();
    _phone.dispose();
    _address.dispose();
    _city.dispose();
    _state.dispose();
    _postalCode.dispose();
    _shopName.dispose();
    super.dispose();
  }

  void _clearError(String key) {
    if (_errors[key] != null) {
      setState(() => _errors[key] = null);
    }
    if (_serverError != null) setState(() => _serverError = null);
  }

  bool _validate() {
    final errors = <String, String?>{};
    if (_fullName.text.trim().length < 2) {
      errors['fullName'] = 'Enter your full name.';
    }
    if (!isValidKycEmail(_email.text)) {
      errors['email'] = 'Enter a valid email address.';
    }
    final phone = _phone.text.trim();
    if (phone.isEmpty) {
      errors['phone'] = 'Enter your phone number with country code.';
    } else if (!isValidKycPhone(phone)) {
      errors['phone'] =
          'Include the country code, for example +250 788 123 456.';
    }
    if (_country.trim().isEmpty) errors['country'] = 'Select your country.';
    if (_address.text.trim().length < 3) {
      errors['address'] = 'Enter your street address.';
    }
    if (_city.text.trim().isEmpty) {
      errors['city'] = 'Enter your city.';
    }
    if (_state.text.trim().isEmpty) {
      errors['state'] = 'Enter your state.';
    }
    if (_postalCode.text.trim().isEmpty) {
      errors['postalCode'] = 'Enter your ZIP code.';
    }
    if (_shopName.text.trim().length < 2) {
      errors['shopName'] = 'Enter your shop name.';
    }
    setState(() {
      _errors
        ..clear()
        ..addAll(errors);
    });
    return errors.isEmpty;
  }

  Future<void> _pickCountry() async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (_) => _CountryPickerSheet(current: _country),
    );
    if (picked != null && mounted) {
      setState(() {
        _country = picked;
        _errors['country'] = null;
      });
      _clearError('country');
    }
  }

  Future<void> _next() async {
    if (_saving) return;
    setState(() => _serverError = null);
    if (!_validate()) return;
    setState(() => _saving = true);
    try {
      final updated = await ref.read(kycRepositoryProvider).updateApplication({
        'fullName': _fullName.text.trim(),
        'email': _email.text.trim(),
        'phone': _phone.text.trim(),
        'country': _country.trim(),
        'address': _address.text.trim(),
        'city': _city.text.trim(),
        'state': _state.text.trim(),
        'postalCode': _postalCode.text.trim(),
        'shopName': _shopName.text.trim(),
        'sellerType': _sellerType,
      });
      widget.onSaved(updated);
      widget.onNext(updated);
    } catch (error) {
      if (mounted) {
        setState(
          () => _serverError = kycErrorMessage(
            error,
            'Could not save your details. Please try again.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WrappedField(
          label: 'Full name',
          child: TextField(
            controller: _fullName,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            onChanged: (_) => _clearError('fullName'),
            decoration: InputDecoration(
              hintText: 'Your full legal name',
              errorText: _errors['fullName'],
              prefixIcon: const Icon(Icons.person_outline, size: 20),
            ),
          ),
        ),
        const SizedBox(height: 14),
        WrappedField(
          label: 'Email address',
          helper: "We'll send updates about your application to this email.",
          child: TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autocorrect: false,
            onChanged: (_) => _clearError('email'),
            decoration: InputDecoration(
              hintText: 'you@example.com',
              errorText: _errors['email'],
              prefixIcon: const Icon(Icons.mail_outline, size: 20),
            ),
          ),
        ),
        const SizedBox(height: 14),
        WrappedField(
          label: 'Phone number with country code',
          helper: 'Include your country code. We only check the format for now.',
          child: TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            onChanged: (_) => _clearError('phone'),
            decoration: InputDecoration(
              hintText: '+250 788 123 456',
              errorText: _errors['phone'],
              prefixIcon: const Icon(Icons.phone_outlined, size: 20),
            ),
          ),
        ),
        const SizedBox(height: 14),
        WrappedField(
          label: 'Country',
          child: InkWell(
            onTap: _pickCountry,
            borderRadius: BorderRadius.circular(14),
            child: InputDecorator(
              decoration: InputDecoration(
                errorText: _errors['country'],
                prefixIcon: const Icon(Icons.public, size: 20),
                suffixIcon: const Icon(Icons.keyboard_arrow_down),
              ),
              child: Text(
                _country.isEmpty ? 'Select a country' : _country,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: _country.isEmpty ? scheme.onSurfaceVariant : scheme.onSurface,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        WrappedField(
          label: 'Shop name',
          child: TextField(
            controller: _shopName,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            onChanged: (_) => _clearError('shopName'),
            decoration: InputDecoration(
              hintText: 'Your shop or store name',
              errorText: _errors['shopName'],
              prefixIcon: const Icon(Icons.storefront_outlined, size: 20),
            ),
          ),
        ),
        const SizedBox(height: 14),
        WrappedField(
          label: 'Street address',
          child: TextField(
            controller: _address,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.next,
            minLines: 2,
            maxLines: 3,
            onChanged: (_) => _clearError('address'),
            decoration: InputDecoration(
              hintText: 'Street, building, house number',
              errorText: _errors['address'],
              prefixIcon: const Padding(
                padding: EdgeInsets.only(bottom: 22),
                child: Icon(Icons.location_on_outlined, size: 20),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        WrappedField(
          label: 'City',
          child: TextField(
            controller: _city,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            onChanged: (_) => _clearError('city'),
            decoration: InputDecoration(
              hintText: 'Kigali',
              errorText: _errors['city'],
              prefixIcon: const Icon(Icons.location_city_outlined, size: 20),
            ),
          ),
        ),
        const SizedBox(height: 14),
        WrappedField(
          label: 'State',
          child: TextField(
            controller: _state,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            onChanged: (_) => _clearError('state'),
            decoration: InputDecoration(
              hintText: 'Kigali City',
              errorText: _errors['state'],
              prefixIcon: const Icon(Icons.map_outlined, size: 20),
            ),
          ),
        ),
        const SizedBox(height: 14),
        WrappedField(
          label: 'ZIP code',
          child: TextField(
            controller: _postalCode,
            keyboardType: TextInputType.streetAddress,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.next,
            onChanged: (_) => _clearError('postalCode'),
            decoration: InputDecoration(
              hintText: '00000',
              errorText: _errors['postalCode'],
              prefixIcon: const Icon(Icons.markunread_mailbox_outlined, size: 20),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'Seller type',
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        _SelectableCard(
          title: 'Individual',
          description: 'Personal seller selling under your own name.',
          icon: Icons.person_outline,
          selected: _sellerType == 'individual',
          onTap: () => setState(() => _sellerType = 'individual'),
        ),
        const SizedBox(height: 10),
        _SelectableCard(
          title: 'Business',
          description: 'Registered company or established shop.',
          icon: Icons.storefront_outlined,
          selected: _sellerType == 'business',
          onTap: () => setState(() => _sellerType = 'business'),
        ),
        if (_serverError != null) ...[
          const SizedBox(height: 14),
          KycErrorBanner(message: _serverError!),
        ],
        _StepFooter(
          onBack: widget.onBack,
          backDisabled: _saving,
          primaryLabel: 'Next',
          primaryIcon: Icons.arrow_forward,
          primaryBusy: _saving,
          onPrimary: _next,
        ),
      ],
    );
  }
}

/// Label + optional helper text wrapper used with Material [TextField]s.
class WrappedField extends StatelessWidget {
  const WrappedField({
    super.key,
    required this.label,
    required this.child,
    this.helper,
  });

  final String label;
  final String? helper;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 6),
        child,
        if (helper != null) ...[
          const SizedBox(height: 5),
          Text(
            helper!,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontSize: 11.5,
            ),
          ),
        ],
      ],
    );
  }
}

class _CountryPickerSheet extends StatefulWidget {
  const _CountryPickerSheet({required this.current});
  final String current;

  @override
  State<_CountryPickerSheet> createState() => _CountryPickerSheetState();
}

class _CountryPickerSheetState extends State<_CountryPickerSheet> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final source = <String>[
      if (widget.current.isNotEmpty && !kKycCountries.contains(widget.current))
        widget.current,
      ...kKycCountries,
    ];
    final query = _query.trim().toLowerCase();
    final countries = query.isEmpty
        ? source
        : source.where((c) => c.toLowerCase().contains(query)).toList();

    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.8,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Select your country',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: TextField(
                controller: _search,
                autofocus: false,
                textInputAction: TextInputAction.search,
                onChanged: (value) => setState(() => _query = value),
                decoration: InputDecoration(
                  hintText: 'Search countries',
                  prefixIcon: const Icon(Icons.search, size: 20),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          onPressed: () {
                            _search.clear();
                            setState(() => _query = '');
                          },
                          icon: const Icon(Icons.close, size: 18),
                        ),
                ),
              ),
            ),
            Expanded(
              child: countries.isEmpty
                  ? Center(
                      child: Text(
                        'No countries found',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    )
                  : ListView.separated(
                      itemCount: countries.length,
                      separatorBuilder: (_, _) => Divider(
                        height: 1,
                        color: scheme.outlineVariant.withValues(alpha: 0.6),
                      ),
                      itemBuilder: (context, index) {
                        final country = countries[index];
                        final selected = country == widget.current;
                        return ListTile(
                          title: Text(
                            country,
                            style: TextStyle(
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w400,
                            ),
                          ),
                          trailing: selected
                              ? const Icon(Icons.check, color: Palette.gold)
                              : null,
                          onTap: () => Navigator.of(context).pop(country),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/* ------------------------------------------------------------------ */
/*  Step 2 — Verify email                                              */
/* ------------------------------------------------------------------ */

class KycStepTwo extends ConsumerStatefulWidget {
  const KycStepTwo({
    super.key,
    required this.application,
    required this.onUpdated,
    required this.onNext,
    required this.onBack,
  });

  final KycApplication application;
  final ValueChanged<KycApplication> onUpdated;
  final VoidCallback onNext;
  final VoidCallback onBack;

  @override
  ConsumerState<KycStepTwo> createState() => _KycStepTwoState();
}

class _KycStepTwoState extends ConsumerState<KycStepTwo> {
  final _code = TextEditingController();
  Timer? _timer;
  bool _sent = false;
  int _cooldown = 0;
  int? _sendsRemaining;
  bool _sending = false;
  bool _verifying = false;
  String? _error;
  String? _info;

  @override
  void didUpdateWidget(covariant KycStepTwo oldWidget) {
    super.didUpdateWidget(oldWidget);
    // If the seller changed their email on step 1, any code sent to the old
    // address is no longer valid; reset step 2 back to its initial state.
    if (oldWidget.application.email != widget.application.email) {
      _timer?.cancel();
      _cooldown = 0;
      _sending = false;
      _verifying = false;
      _sent = false;
      _sendsRemaining = null;
      _error = null;
      _info = null;
      _code.clear();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    super.dispose();
  }

  void _startCooldown(int seconds) {
    _timer?.cancel();
    if (!mounted) return;
    setState(() => _cooldown = math.max(0, seconds));
    if (seconds <= 0) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() => _cooldown = math.max(0, _cooldown - 1));
      if (_cooldown <= 0) timer.cancel();
    });
  }

  Future<void> _refreshApplication() async {
    final data = await ref.read(kycRepositoryProvider).getApplication();
    if (data.application != null) widget.onUpdated(data.application!);
  }

  Future<void> _sendCode() async {
    if (_sending || _cooldown > 0) return;
    setState(() {
      _sending = true;
      _error = null;
      _info = null;
    });
    try {
      final status = await ref.read(kycRepositoryProvider).sendEmailCode();
      if (!mounted) return;
      if (status.alreadyVerified) {
        await _refreshApplication();
        if (mounted) {
          setState(() => _info = 'This email is already verified on your account.');
        }
        return;
      }
      setState(() {
        _sent = true;
        _sendsRemaining = status.sendsRemaining;
        _info =
            'We sent a 6-digit code to ${status.email}. It expires in 10 minutes.';
      });
      _startCooldown(status.resendAfterSeconds);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = kycErrorMessage(
            error,
            'Could not send the verification code. Please try again.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _verify() async {
    if (_verifying) return;
    final code = _code.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      setState(() => _error = 'Enter the 6-digit code from your email.');
      return;
    }
    setState(() {
      _verifying = true;
      _error = null;
    });
    try {
      final updated = await ref
          .read(kycRepositoryProvider)
          .verifyEmailCode(code);
      if (!mounted) return;
      widget.onUpdated(updated);
      setState(() => _info = 'Email verified successfully.');
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = kycErrorMessage(
            error,
            'Invalid or expired verification code.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = context.appColors;
    final verified = widget.application.emailVerified;
    final email = widget.application.email;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: scheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Icon(Icons.mail_outline, size: 20, color: scheme.onSurfaceVariant),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Verification email',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      email.isEmpty ? 'No email entered' : email,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (verified)
          KycInfoBanner(
            icon: Icons.mark_email_read_outlined,
            title: 'Email verified',
            message: '$email is confirmed. You can continue to the next step.',
            tone: KycInfoTone.success,
          )
        else ...[
          if (_info != null) ...[
            KycInfoBanner(
              icon: Icons.info_outline,
              title: 'Verification code sent',
              message: _info!,
            ),
            const SizedBox(height: 14),
          ],
          if (_error != null) ...[
            KycErrorBanner(message: _error!),
            const SizedBox(height: 14),
          ],
          if (!_sent)
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Column(
                children: [
                  Text(
                    "We'll send a one-time 6-digit code to $email.",
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: _sending || email.isEmpty ? null : _sendCode,
                    icon: _sending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.mail_outline, size: 18),
                    label: Text(_sending ? 'Sending…' : 'Send verification code'),
                  ),
                ],
              ),
            )
          else ...[
            Text(
              '6-digit verification code',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _code,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              maxLength: 6,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: 8,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              onChanged: (_) {
                // Rebuild so the Verify button enables as soon as the sixth
                // digit is entered, and clear any stale error.
                setState(() => _error = null);
              },
              decoration: const InputDecoration(
                hintText: '123456',
                counterText: '',
                contentPadding: EdgeInsets.symmetric(vertical: 16, horizontal: 12),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _verifying || _code.text.trim().length != 6
                    ? null
                    : _verify,
                icon: _verifying
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.verified_outlined, size: 18),
                label: Text(_verifying ? 'Verifying…' : 'Verify email'),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              children: [
                TextButton.icon(
                  onPressed: _sending || _cooldown > 0 ? null : _sendCode,
                  icon: _sending
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh, size: 16),
                  label: Text(
                    _cooldown > 0 ? 'Resend code in ${_cooldown}s' : 'Resend code',
                  ),
                ),
                if (_sendsRemaining != null && _cooldown > 0)
                  Text(
                    '· $_sendsRemaining send${_sendsRemaining == 1 ? '' : 's'} left this hour',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              "Check your spam folder if you don't see the email. You can change your email address by going back.",
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.35,
              ),
            ),
          ],
        ],
        _StepFooter(
          onBack: widget.onBack,
          backDisabled: _verifying,
          primaryLabel: 'Next',
          primaryIcon: Icons.arrow_forward,
          primaryEnabled: verified,
          onPrimary: widget.onNext,
        ),
        if (!verified)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: colors.infoContainer.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'Confirm your email to unlock the next step.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onInfoContainer,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/* ------------------------------------------------------------------ */
/*  Step 3 — Identity document                                         */
/* ------------------------------------------------------------------ */

const _idTypeIcons = <String, IconData>{
  'passport': Icons.menu_book_outlined,
  'national_id': Icons.badge_outlined,
  'residence_permit': Icons.article_outlined,
  'driving_licence': Icons.directions_car_outlined,
};

class KycStepThree extends ConsumerStatefulWidget {
  const KycStepThree({
    super.key,
    required this.application,
    required this.onUpdated,
    required this.onDocumentChange,
    required this.onDocumentRemoved,
    required this.onNext,
    required this.onBack,
  });

  final KycApplication application;
  final ValueChanged<KycApplication> onUpdated;
  final ValueChanged<KycDocument> onDocumentChange;
  final ValueChanged<String> onDocumentRemoved;
  final VoidCallback onNext;
  final VoidCallback onBack;

  @override
  ConsumerState<KycStepThree> createState() => _KycStepThreeState();
}

class _KycStepThreeState extends ConsumerState<KycStepThree> {
  bool _updatingType = false;
  String? _uploadingKind;
  String? _removingId;
  String? _serverError;
  final Map<String, String?> _uploadErrors = {};
  final Map<String, KycPickedFile> _failedUploads = {};
  final Map<String, Uint8List> _localBytes = {};

  bool get _busy =>
      _updatingType || _uploadingKind != null || _removingId != null;

  Future<void> _changeType(String value) async {
    if (_updatingType || _uploadingKind != null) return;
    if (value == widget.application.idType) return;
    setState(() {
      _updatingType = true;
      _serverError = null;
    });
    try {
      final updated = await ref
          .read(kycRepositoryProvider)
          .updateApplication({'idType': value});
      if (!mounted) return;
      setState(() {
        _localBytes.remove('id_front');
        _localBytes.remove('id_back');
        _uploadErrors.clear();
        _failedUploads.clear();
      });
      widget.onUpdated(updated);
      ref.invalidate(myKycApplicationProvider);
    } catch (error) {
      if (mounted) {
        setState(
          () => _serverError = kycErrorMessage(
            error,
            'Could not update the document type. Please try again.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _updatingType = false);
    }
  }

  Future<void> _pickAndUpload(
    String kind, {
    required ImageSource source,
  }) async {
    if (_updatingType || _uploadingKind != null) return;
    setState(() {
      _uploadErrors[kind] = null;
      _serverError = null;
    });
    try {
      final picked = await pickKycImage(source: source);
      if (picked == null || !mounted) return;
      final validation = validateKycFile(picked, allowPdf: false);
      if (validation != null) {
        setState(() {
          _uploadErrors[kind] = validation;
          _failedUploads.remove(kind);
        });
        return;
      }
      await _upload(kind, picked);
    } on KycPickException catch (error) {
      if (mounted) setState(() => _uploadErrors[kind] = error.message);
    }
  }

  Future<void> _upload(String kind, KycPickedFile file) async {
    if (_updatingType || _uploadingKind != null) return;
    setState(() {
      _uploadingKind = kind;
      _uploadErrors[kind] = null;
      _serverError = null;
    });
    try {
      final document = await ref
          .read(kycRepositoryProvider)
          .uploadDocument(
            kind: kind,
            file: file,
            idType: widget.application.idType,
          );
      if (!mounted) return;
      setState(() {
        _localBytes[kind] = Uint8List.fromList(file.bytes);
        _failedUploads.remove(kind);
        _uploadErrors[kind] = null;
      });
      widget.onDocumentChange(document);
      ref.invalidate(myKycApplicationProvider);
    } catch (error) {
      if (mounted) {
        setState(() {
          _uploadErrors[kind] = kycErrorMessage(
            error,
            'Upload failed. Check your connection and try again.',
          );
          _failedUploads[kind] = file;
        });
      }
    } finally {
      if (mounted) setState(() => _uploadingKind = null);
    }
  }

  Future<void> _remove(String kind, String docId) async {
    if (_removingId != null || _uploadingKind != null) return;
    setState(() {
      _removingId = docId;
      _uploadErrors[kind] = null;
      _serverError = null;
    });
    try {
      await ref.read(kycRepositoryProvider).deleteDocument(docId);
      if (!mounted) return;
      setState(() {
        _localBytes.remove(kind);
        _failedUploads.remove(kind);
      });
      widget.onDocumentRemoved(docId);
      ref.invalidate(myKycApplicationProvider);
    } catch (error) {
      if (mounted) {
        setState(
          () => _uploadErrors[kind] = kycErrorMessage(
            error,
            'Could not remove the document. Please try again.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _removingId = null);
    }
  }

  void _next() {
    final app = widget.application;
    final type = app.idType;
    final front = app.documentFor('id_front');
    final back = app.documentFor('id_back');
    if (type == null) {
      setState(() => _serverError = 'Choose an identity document type to continue.');
      return;
    }
    if (front == null || front.idType != type) {
      setState(() => _serverError = 'Please upload the front of your ID before continuing.');
      return;
    }
    if (type != 'passport' && (back == null || back.idType != type)) {
      setState(() => _serverError = 'Please upload the back of your ID before continuing.');
      return;
    }
    widget.onNext();
  }

  Widget _slot({
    required String kind,
    required String label,
    required String description,
    required bool requiredDoc,
    required bool allowCamera,
  }) {
    final app = widget.application;
    final doc = app.documentFor(kind);
    final uploading = _uploadingKind == kind;
    final error = _uploadErrors[kind];
    final failed = _failedUploads[kind];
    final isBack = kind == 'id_back';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (doc != null || _localBytes[kind] != null)
          KycDocumentPreview(
            label: label,
            description: description,
            document: doc,
            localBytes: _localBytes[kind],
            removing: doc != null && _removingId == doc.id,
            onRemove: doc == null ? null : () => _remove(kind, doc.id),
          )
        else ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (!requiredDoc)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    'Optional',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            description,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 10),
          if (uploading)
            const _UploadProgress(label: 'Uploading document…')
          else
            _UploadChoiceButtons(
              onCamera: () => _pickAndUpload(kind, source: ImageSource.camera),
              onGallery: () => _pickAndUpload(kind, source: ImageSource.gallery),
              busy: _busy,
            ),
        ],
        if (uploading && (doc != null || _localBytes[kind] != null)) ...[
          const SizedBox(height: 10),
          const _UploadProgress(label: 'Replacing document…'),
        ],
        if (error != null) ...[
          const SizedBox(height: 10),
          KycErrorBanner(
            message: error,
            actionLabel: failed != null && !uploading ? 'Retry' : null,
            onAction: failed != null && !uploading
                ? () => _upload(kind, failed)
                : null,
          ),
        ],
        if (isBack && !requiredDoc && doc == null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Passport back is optional. Continue to the next step if you only have the photo page.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                height: 1.3,
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final app = widget.application;
    final selectedType = app.idType;
    final selectedLabel = selectedType == null
        ? null
        : kycOptionLabel(kKycIdTypes, selectedType);
    final backRequired = selectedType != 'passport';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Choose your identity document',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (_updatingType)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Updating…',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
          ],
        ),
        const SizedBox(height: 10),
        for (final option in kKycIdTypes) ...[
          _SelectableCard(
            title: option.label,
            description: option.description,
            icon: _idTypeIcons[option.value] ?? Icons.badge_outlined,
            selected: selectedType == option.value,
            enabled: !_updatingType && _uploadingKind == null,
            onTap: () => _changeType(option.value),
          ),
          const SizedBox(height: 10),
        ],
        if (selectedType != null) ...[
          const SizedBox(height: 2),
          KycInfoBanner(
            icon: Icons.info_outline,
            title: selectedType == 'passport'
                ? 'Passport photo page'
                : '${selectedLabel ?? 'Document'} — front and back',
            message: selectedType == 'passport'
                ? 'Upload the photo page of your passport. The back is optional for passports.'
                : 'Upload clear photos of both sides of your document. JPG or PNG, up to 10 MB each.',
          ),
          const SizedBox(height: 18),
          _slot(
            kind: 'id_front',
            label: 'ID front',
            description: selectedType == 'passport'
                ? 'Photo page of your passport'
                : 'Front of your document',
            requiredDoc: true,
            allowCamera: true,
          ),
          const SizedBox(height: 20),
          _slot(
            kind: 'id_back',
            label: 'ID back',
            description: backRequired
                ? 'Back of your document'
                : 'Optional for passports',
            requiredDoc: backRequired,
            allowCamera: true,
          ),
          const SizedBox(height: 12),
          Text(
            'Make sure all corners, text and photos are clear and readable.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ] else
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Choose a document type above to see which photos you need.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        if (_serverError != null) ...[
          const SizedBox(height: 14),
          KycErrorBanner(message: _serverError!),
        ],
        _StepFooter(
          onBack: widget.onBack,
          backDisabled: _busy,
          primaryLabel: 'Next',
          primaryIcon: Icons.arrow_forward,
          primaryEnabled: !_busy,
          onPrimary: _next,
        ),
      ],
    );
  }
}

/* ------------------------------------------------------------------ */
/*  Step 4 — Selfie                                                    */
/* ------------------------------------------------------------------ */

class KycStepFour extends ConsumerStatefulWidget {
  const KycStepFour({
    super.key,
    required this.application,
    required this.onDocumentChange,
    required this.onDocumentRemoved,
    required this.onNext,
    required this.onBack,
  });

  final KycApplication application;
  final ValueChanged<KycDocument> onDocumentChange;
  final ValueChanged<String> onDocumentRemoved;
  final VoidCallback onNext;
  final VoidCallback onBack;

  @override
  ConsumerState<KycStepFour> createState() => _KycStepFourState();
}

class _KycStepFourState extends ConsumerState<KycStepFour> {
  Uint8List? _localBytes;
  KycPickedFile? _failedFile;
  String? _uploadError;
  String? _pickError;
  bool _uploading = false;
  bool _removing = false;

  Future<void> _openCamera() async {
    if (_uploading) return;
    setState(() {
      _pickError = null;
      _uploadError = null;
    });
    final result = await Navigator.of(context).push<KycPickedFile>(
      MaterialPageRoute(
        builder: (_) => const SelfieCameraScreen(),
        fullscreenDialog: true,
      ),
    );
    if (result == null || !mounted) return;
    await _upload(result);
  }

  Future<void> _pickGallery() async {
    if (_uploading) return;
    setState(() {
      _pickError = null;
      _uploadError = null;
    });
    try {
      final picked = await pickKycImage(
        source: ImageSource.gallery,
        selfie: true,
      );
      if (picked == null || !mounted) return;
      await _upload(picked);
    } on KycPickException catch (error) {
      if (mounted) setState(() => _pickError = error.message);
    }
  }

  Future<void> _upload(KycPickedFile file) async {
    if (_uploading) return;
    final validation = validateKycFile(file, allowPdf: false);
    if (validation != null) {
      if (mounted) setState(() => _uploadError = validation);
      return;
    }
    setState(() {
      _uploading = true;
      _uploadError = null;
      _pickError = null;
    });
    try {
      final document = await ref
          .read(kycRepositoryProvider)
          .uploadDocument(kind: 'selfie', file: file);
      if (!mounted) return;
      setState(() {
        _localBytes = Uint8List.fromList(file.bytes);
        _failedFile = null;
      });
      widget.onDocumentChange(document);
      ref.invalidate(myKycApplicationProvider);
    } catch (error) {
      if (mounted) {
        setState(() {
          _uploadError = kycErrorMessage(
            error,
            'Could not upload your selfie. Check your connection and try again.',
          );
          _failedFile = file;
        });
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _remove(String docId) async {
    if (_removing || _uploading) return;
    setState(() {
      _removing = true;
      _uploadError = null;
    });
    try {
      await ref.read(kycRepositoryProvider).deleteDocument(docId);
      if (!mounted) return;
      setState(() {
        _localBytes = null;
        _failedFile = null;
      });
      widget.onDocumentRemoved(docId);
      ref.invalidate(myKycApplicationProvider);
    } catch (error) {
      if (mounted) {
        setState(
          () => _uploadError = kycErrorMessage(
            error,
            'Could not remove your selfie. Please try again.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _removing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final selfie = widget.application.documentFor('selfie');
    final hasSelfie = selfie != null || _localBytes != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasSelfie)
          KycDocumentPreview(
            label: 'Selfie holding your ID',
            description: _localBytes != null
                ? 'New selfie captured — tap to zoom or retake.'
                : 'Saved selfie — tap to zoom or retake.',
            document: selfie,
            localBytes: _localBytes,
          )
        else
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 96,
                      height: 126,
                      decoration: BoxDecoration(
                        color: scheme.surface,
                        borderRadius: BorderRadius.circular(70),
                        border: Border.all(color: Palette.gold, width: 2),
                      ),
                      child: Icon(
                        Icons.face_retouching_natural,
                        size: 54,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      width: 82,
                      height: 108,
                      decoration: BoxDecoration(
                        color: Palette.gold.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Palette.gold, width: 2),
                      ),
                      child: const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.badge_outlined,
                            size: 30,
                            color: Palette.gold,
                          ),
                          SizedBox(height: 4),
                          Text(
                            'ID / Passport',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  'Hold your ID beside your face',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Keep your face and document visible together in good lighting.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Selfie with your ID — tips',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              const _TipRow(icon: Icons.visibility_outlined, text: 'Keep your face and document visible.'),
              const SizedBox(height: 8),
              const _TipRow(icon: Icons.badge_outlined, text: 'Hold your passport or ID next to your face.'),
              const SizedBox(height: 8),
              const _TipRow(icon: Icons.wb_sunny_outlined, text: 'Use good lighting and look at the camera.'),
              const SizedBox(height: 8),
              const _TipRow(icon: Icons.face_outlined, text: 'No hat or sunglasses; keep ID details readable.'),
              const SizedBox(height: 10),
              Text(
                'Your selfie with your ID is stored privately and is only used by our verification team to compare your face with your identity document.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
        if (_uploading) ...[
          const SizedBox(height: 14),
          const _UploadProgress(label: 'Uploading selfie…'),
        ],
        if (_pickError != null) ...[
          const SizedBox(height: 14),
          KycErrorBanner(message: _pickError!),
        ],
        if (_uploadError != null) ...[
          const SizedBox(height: 14),
          KycErrorBanner(
            message: _uploadError!,
            actionLabel: _failedFile != null && !_uploading ? 'Retry' : null,
            onAction: _failedFile != null && !_uploading
                ? () => _upload(_failedFile!)
                : null,
          ),
        ],
        const SizedBox(height: 16),
        if (hasSelfie) ...[
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _uploading ? null : _openCamera,
                  icon: const Icon(Icons.refresh, size: 19),
                  label: const Text('Retake'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _uploading ? null : _pickGallery,
                  icon: const Icon(Icons.photo_library_outlined, size: 19),
                  label: const Text('Gallery'),
                ),
              ),
            ],
          ),
          if (selfie != null) ...[
            const SizedBox(height: 8),
            Center(
              child: TextButton.icon(
                onPressed: _uploading || _removing ? null : () => _remove(selfie.id),
                icon: _removing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.delete_outline, size: 18),
                label: const Text('Remove selfie with ID'),
              ),
            ),
          ],
        ] else ...[
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _uploading ? null : _openCamera,
              icon: const Icon(Icons.camera_front_outlined, size: 20),
              label: const Text('Take selfie with ID'),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _uploading ? null : _pickGallery,
            icon: const Icon(Icons.photo_library_outlined, size: 19),
            label: const Text('Choose from gallery'),
          ),
        ],
        _StepFooter(
          onBack: widget.onBack,
          backDisabled: _uploading,
          primaryLabel: 'Next',
          primaryIcon: Icons.arrow_forward,
          primaryEnabled: selfie != null && !_uploading,
          onPrimary: widget.onNext,
        ),
      ],
    );
  }
}

class _TipRow extends StatelessWidget {
  const _TipRow({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: Palette.gold),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.35),
          ),
        ),
      ],
    );
  }
}

/* ------------------------------------------------------------------ */
/*  Step 5 — Proof of address                                          */
/* ------------------------------------------------------------------ */

class KycStepFive extends ConsumerStatefulWidget {
  const KycStepFive({
    super.key,
    required this.application,
    required this.consent,
    required this.consentChecked,
    required this.onConsentChange,
    required this.onDocumentChange,
    required this.onDocumentRemoved,
    required this.onSubmit,
    required this.submitting,
    required this.onBack,
  });

  final KycApplication application;
  final KycConsent consent;
  final bool consentChecked;
  final ValueChanged<bool> onConsentChange;
  final ValueChanged<KycDocument> onDocumentChange;
  final ValueChanged<String> onDocumentRemoved;
  final Future<void> Function() onSubmit;
  final bool submitting;
  final VoidCallback onBack;

  @override
  ConsumerState<KycStepFive> createState() => _KycStepFiveState();
}

class _KycStepFiveState extends ConsumerState<KycStepFive> {
  late String _proofType;
  Uint8List? _localBytes;
  KycPickedFile? _failedFile;
  String? _error;
  bool _uploading = false;
  bool _deleting = false;

  @override
  void initState() {
    super.initState();
    _proofType = widget.application.documentFor('proof_of_address')?.proofType ?? '';
  }

  bool get _busy => _uploading || _deleting || widget.submitting;

  Future<void> _selectProofType(String value) async {
    if (_busy || value == _proofType) return;
    final existing = widget.application.documentFor('proof_of_address');
    setState(() => _error = null);
    if (existing == null) {
      setState(() => _proofType = value);
      return;
    }
    setState(() => _deleting = true);
    try {
      await ref.read(kycRepositoryProvider).deleteDocument(existing.id);
      if (!mounted) return;
      setState(() {
        _proofType = value;
        _localBytes = null;
        _failedFile = null;
      });
      widget.onDocumentRemoved(existing.id);
      ref.invalidate(myKycApplicationProvider);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = kycErrorMessage(
            error,
            'Could not change the proof type. Please try again.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  Future<void> _removeProof(String docId) async {
    if (_busy) return;
    setState(() {
      _deleting = true;
      _error = null;
    });
    try {
      await ref.read(kycRepositoryProvider).deleteDocument(docId);
      if (!mounted) return;
      setState(() {
        _proofType = '';
        _localBytes = null;
        _failedFile = null;
      });
      widget.onDocumentRemoved(docId);
      ref.invalidate(myKycApplicationProvider);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = kycErrorMessage(
            error,
            'Could not remove the proof of address. Please try again.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  Future<void> _chooseFile() async {
    if (_busy) return;
    if (_proofType.isEmpty) {
      setState(() => _error = 'Choose the type of proof of address first.');
      return;
    }
    setState(() => _error = null);
    try {
      final picked = await pickKycProofFile();
      if (picked == null || !mounted) return;
      final validation = validateKycFile(picked, allowPdf: true);
      if (validation != null) {
        setState(() {
          _error = validation;
          _failedFile = null;
        });
        return;
      }
      await _upload(picked);
    } on KycPickException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    if (_busy) return;
    if (_proofType.isEmpty) {
      setState(() => _error = 'Choose the type of proof of address first.');
      return;
    }
    setState(() => _error = null);
    try {
      final picked = await pickKycImage(source: source);
      if (picked == null || !mounted) return;
      final validation = validateKycFile(picked, allowPdf: true);
      if (validation != null) {
        setState(() {
          _error = validation;
          _failedFile = null;
        });
        return;
      }
      await _upload(picked);
    } on KycPickException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  Future<void> _upload(KycPickedFile file) async {
    if (_busy) return;
    setState(() {
      _uploading = true;
      _error = null;
    });
    try {
      final document = await ref
          .read(kycRepositoryProvider)
          .uploadDocument(
            kind: 'proof_of_address',
            file: file,
            proofType: _proofType,
          );
      if (!mounted) return;
      setState(() {
        _localBytes = !document.isPdf ? Uint8List.fromList(file.bytes) : null;
        _failedFile = null;
      });
      widget.onDocumentChange(document);
      ref.invalidate(myKycApplicationProvider);
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = kycErrorMessage(
            error,
            'Could not upload the proof of address. Check your connection and try again.',
          );
          _failedFile = file;
        });
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _submit({required bool skipping}) async {
    setState(() => _error = null);
    if (!widget.consentChecked) {
      setState(() => _error = 'Please confirm the consent statement before submitting.');
      return;
    }
    if (!skipping && widget.application.documentFor('proof_of_address') == null) {
      setState(() => _error = 'Upload a proof of address, or choose Skip to submit without one.');
      return;
    }
    try {
      await widget.onSubmit();
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = kycErrorMessage(
            error,
            'Could not submit your application. Please try again.',
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final proofDoc = widget.application.documentFor('proof_of_address');
    final proofLabel = proofDoc == null
        ? 'Proof of address'
        : kycOptionLabel(kKycProofTypes, proofDoc.proofType);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KycInfoBanner(
          icon: Icons.info_outline,
          title: 'Optional — recommended for business and high-volume sellers.',
          message:
              "A recent document showing your name and address can help our team verify you faster. You can skip this step if you don't have one.",
        ),
        const SizedBox(height: 16),
        Text(
          'Type of proof',
          style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        for (final option in kKycProofTypes) ...[
          _SelectableCard(
            title: option.label,
            description: option.description,
            selected: _proofType == option.value,
            enabled: !_busy,
            onTap: () => _selectProofType(option.value),
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 4),
        if (proofDoc != null)
          KycDocumentPreview(
            label: proofLabel,
            description: 'Proof of address · saved privately',
            document: proofDoc,
            localBytes: _localBytes,
            removing: _deleting,
            onRemove: () => _removeProof(proofDoc.id),
          )
        else if (_uploading)
          const _UploadProgress(label: 'Uploading proof of address…')
        else if (_proofType.isNotEmpty)
          _UploadChoiceButtons(
            onCamera: () => _pickImage(ImageSource.camera),
            onGallery: () => _pickImage(ImageSource.gallery),
            onFile: _chooseFile,
            fileLabel: 'Choose PDF or image file',
            busy: _busy,
          )
        else
          Text(
            'Choose a proof type above to upload a file, or skip this step.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          KycErrorBanner(
            message: _error!,
            actionLabel:
                _failedFile != null && !_busy && proofDoc == null ? 'Retry' : null,
            onAction: _failedFile != null && !_busy && proofDoc == null
                ? () => _upload(_failedFile!)
                : null,
          ),
        ],
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: scheme.outlineVariant),
            color: scheme.surfaceContainerHighest.withValues(alpha: 0.3),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Checkbox(
                value: widget.consentChecked,
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                onChanged: _busy
                    ? null
                    : (value) {
                        widget.onConsentChange(value == true);
                        if (_error != null) setState(() => _error = null);
                      },
              ),
              const SizedBox(width: 6),
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _busy
                      ? null
                      : () {
                          widget.onConsentChange(!widget.consentChecked);
                          if (_error != null) setState(() => _error = null);
                        },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Consent',
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (widget.consent.version.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: scheme.surface,
                                borderRadius: BorderRadius.circular(99),
                                border: Border.all(color: scheme.outlineVariant),
                              ),
                              child: Text(
                                'v${widget.consent.version}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontSize: 10,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.consent.text,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        _StepFooter(
          onBack: widget.onBack,
          backDisabled: _busy,
          primaryLabel: widget.submitting ? 'Submitting…' : 'Submit Application',
          primaryIcon: Icons.verified_user_outlined,
          primaryBusy: widget.submitting,
          primaryEnabled: !_uploading && !_deleting,
          onPrimary: () => _submit(skipping: false),
          secondaryLabel: proofDoc == null ? 'Skip' : null,
          secondaryEnabled: !_uploading && !_deleting,
          onSecondary: () => _submit(skipping: true),
        ),
      ],
    );
  }
}

/* ------------------------------------------------------------------ */
/*  Step 6 — Submitted                                                 */
/* ------------------------------------------------------------------ */

class KycStepSix extends StatelessWidget {
  const KycStepSix({super.key, required this.onDashboard});
  final VoidCallback onDashboard;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.appColors;
    final scheme = theme.colorScheme;
    final steps = const [
      'We review your documents — usually within 1–3 business days.',
      'You receive an email with the result of your application.',
      'Once approved, you can add products and sell on WIZZO Marketplace.',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              color: colors.successContainer,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Icon(
              Icons.check_circle_outline,
              size: 40,
              color: colors.success,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Verification Submitted!',
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Your seller application is now under review by our team.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 22),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'WHAT HAPPENS NEXT',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.1,
                ),
              ),
              const SizedBox(height: 12),
              for (var i = 0; i < steps.length; i++) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: Palette.gold,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '${i + 1}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: Colors.black,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          steps[i],
                          style: theme.textTheme.bodyMedium?.copyWith(height: 1.4),
                        ),
                      ),
                    ),
                  ],
                ),
                if (i < steps.length - 1) const SizedBox(height: 12),
              ],
            ],
          ),
        ),
        const SizedBox(height: 22),
        SizedBox(
          height: 52,
          child: FilledButton(
            onPressed: onDashboard,
            child: const Text('Back to Dashboard'),
          ),
        ),
      ],
    );
  }
}
