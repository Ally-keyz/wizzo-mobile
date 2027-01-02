import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/i18n/localization_helpers.dart';
import '../../../core/theme/app_colors.dart';
import '../data/account_repository.dart';
import '../models/profile.dart';
import '../providers/account_pay_providers.dart';

/// Payment methods the buyer can pick from. Tapping a method selects it as the
/// preferred method used at checkout; tapping the selected one again deselects
/// it so checkout asks fresh next time. The choice is saved on the profile.
class PaymentMethodsScreen extends ConsumerStatefulWidget {
  const PaymentMethodsScreen({super.key});

  @override
  ConsumerState<PaymentMethodsScreen> createState() =>
      _PaymentMethodsScreenState();
}

class _PaymentMethodsScreenState extends ConsumerState<PaymentMethodsScreen> {
  List<PaymentMethod>? _methods;
  String? _selected;
  bool _loading = true;
  String? _loadError;
  String? _savingId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _loadError = null;
      });
    }
    try {
      final repo = ref.read(accountRepositoryProvider);
      final results = await Future.wait<dynamic>([
        repo.paymentMethods(),
        repo.me(),
      ]);
      final methods = results[0] as List<PaymentMethod>;
      final profile = results[1] as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _methods = methods;
        final preferred = profile['preferredPaymentMethod']?.toString();
        _selected = (preferred == null || preferred.isEmpty) ? null : preferred;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = localizeException(context, error);
      });
    }
  }

  Future<void> _toggle(PaymentMethod method) async {
    if (_savingId != null) return;
    final previous = _selected;
    final next = previous == method.id ? null : method.id;
    setState(() {
      _selected = next;
      _savingId = method.id;
    });
    try {
      await ref
          .read(accountRepositoryProvider)
          .updateProfile({'preferredPaymentMethod': next});
      ref.invalidate(myProfileProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              next == null
                  ? 'Preferred payment method cleared.'
                  : '${method.name} selected as your preferred payment method.',
            ),
          ),
        );
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _selected = previous);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            localizeException(context, error),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _savingId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final methods = _methods ?? const <PaymentMethod>[];

    return Scaffold(
      appBar: AppBar(
        title: Text(
          context.tr('account.paymentMethodsTitle'),
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            tooltip: context.tr('common.retry'),
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _loadError!,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 14),
                    OutlinedButton.icon(
                      onPressed: _load,
                      icon: const Icon(Icons.refresh),
                      label: Text(context.tr('common.retry')),
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    context.tr('account.paymentMethodsHint'),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _selected == null
                        ? 'No preferred method selected — you will choose at checkout each time.'
                        : 'Selected method will be pre-filled at checkout. Tap it again to deselect.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  for (final method in methods)
                    _MethodTile(
                      method: method,
                      selected: _selected == method.id,
                      saving: _savingId == method.id,
                      enabled: _savingId == null,
                      onTap: () => _toggle(method),
                    ),
                  const SizedBox(height: 8),
                  Text(
                    'Your choice is saved to your account and can be changed at any time.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _MethodTile extends StatelessWidget {
  const _MethodTile({
    required this.method,
    required this.selected,
    required this.saving,
    required this.enabled,
    required this.onTap,
  });

  final PaymentMethod method;
  final bool selected;
  final bool saving;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: selected
            ? Palette.gold.withValues(alpha: 0.12)
            : scheme.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? Palette.gold : scheme.outlineVariant,
                width: selected ? 1.6 : 1,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  method.mobileMoney
                      ? Icons.phone_android_outlined
                      : Icons.account_balance_outlined,
                  color: selected ? Palette.gold : scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        method.name,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                        ),
                      ),
                      if (method.description != null)
                        Text(
                          method.description!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (saving)
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  Icon(
                    selected
                        ? Icons.check_circle
                        : Icons.radio_button_unchecked,
                    size: 22,
                    color: selected
                        ? Palette.gold
                        : scheme.onSurfaceVariant.withValues(alpha: 0.6),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
