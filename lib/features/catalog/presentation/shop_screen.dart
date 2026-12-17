import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/auth_prompt.dart';
import '../../../core/widgets/w_image.dart';
import '../../../core/widgets/w_widgets.dart';
import '../../auth/providers/auth_provider.dart';
import '../../messages/providers/chat_providers.dart';
import '../models/seller.dart';
import '../presentation/product_shelf.dart';
import '../providers/catalog_providers.dart';

class ShopScreen extends ConsumerStatefulWidget {
  const ShopScreen({super.key, required this.storeSlug});

  final String storeSlug;

  @override
  ConsumerState<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends ConsumerState<ShopScreen> {
  bool? _followingOverride;
  int? _followersOverride;
  bool _followBusy = false;
  bool _chatBusy = false;

  @override
  void didUpdateWidget(covariant ShopScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.storeSlug != widget.storeSlug) {
      _followingOverride = null;
      _followersOverride = null;
    }
  }

  Future<void> _toggleFollow(Seller seller) async {
    if (_followBusy) return;
    final auth = ref.read(authControllerProvider);
    if (!auth.isSignedIn) {
      showSignInRequired(context, 'Sign in to follow this shop.');
      return;
    }
    final currentlyFollowing = _followingOverride ?? seller.isFollowing;
    setState(() => _followBusy = true);
    try {
      final repo = ref.read(catalogRepositoryProvider);
      final result = currentlyFollowing
          ? await repo.unfollowSeller(seller.id)
          : await repo.followSeller(seller.id);
      if (!mounted) return;
      setState(() {
        _followingOverride = result.following;
        _followersOverride = result.followersCount;
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not update follow. Check your connection and try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _followBusy = false);
    }
  }

  Future<void> _openChat(Seller seller) async {
    if (_chatBusy) return;
    if (!ref.read(authControllerProvider).isSignedIn) {
      showSignInRequired(context, 'Sign in to chat with sellers.');
      return;
    }
    setState(() => _chatBusy = true);
    try {
      final conv = await ref
          .read(chatRepositoryProvider)
          .start(seller.userId ?? seller.id);
      if (mounted && conv.id.isNotEmpty) {
        context.push('/conversation/${conv.id}');
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not start chat. Check your connection and try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _chatBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sellerAsync = ref.watch(sellerProvider(widget.storeSlug));
    final productsAsync = ref.watch(sellerProductsProvider(widget.storeSlug));

    return Scaffold(
      body: sellerAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => _shopScaffold(
          context,
          title:
              (sellerAsync.value?.storeName ??
              context.tr('shop.fallbackTitle')),
          child: WEmptyState(
            icon: Icons.cloud_off,
            title: context.tr('shop.openFailed'),
            subtitle: '${e}',
            actionLabel: context.tr('common.retry'),
            onAction: () => ref.invalidate(sellerProvider(widget.storeSlug)),
          ),
        ),
        data: (seller) {
          final following = _followingOverride ?? seller.isFollowing;
          final followersCount =
              _followersOverride ?? seller.followersCount ?? 0;
          return _shopScaffold(
            context,
            title: seller.storeName,
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _ShopHeader(
                        seller: seller,
                        following: following,
                        followBusy: _followBusy,
                        chatBusy: _chatBusy,
                        onToggleFollow: () => _toggleFollow(seller),
                        onChat: () => _openChat(seller),
                      ),
                      _ShopStats(
                        seller: seller,
                        followersCount: followersCount,
                      ),
                      if (seller.paymentMethodsAccepted.isNotEmpty)
                        _ShopPayments(methods: seller.paymentMethodsAccepted),
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Material(
                          color: Colors.black,
                          borderRadius: BorderRadius.circular(12),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => context.push(
                              '/shorts?store=${widget.storeSlug}',
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.play_circle_fill,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    context.tr('common.viewShorts'),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15,
                                    ),
                                  ),
                                  const Spacer(),
                                  const Icon(
                                    Icons.navigate_next,
                                    color: Colors.white70,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          children: [
                            Text(
                              context.tr('shop.products'),
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const Spacer(),
                            if (seller.productsCount != null)
                              Text(
                                context.tr(
                                  'shop.productCount',
                                  namedArgs: {
                                    'count': '${seller.productsCount ?? 0}',
                                  },
                                ),
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                          ],
                        ),
                      ),
                      productsAsync.when(
                        loading: () => const Padding(
                          padding: EdgeInsets.all(40),
                          child: Center(child: CircularProgressIndicator()),
                        ),
                        error: (e, _) => Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            context.tr(
                              'shop.productsLoadFailed',
                              namedArgs: {'error': '$e'},
                            ),
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                        data: (products) => products.isEmpty
                            ? Padding(
                                padding: const EdgeInsets.all(24),
                                child: WEmptyState(
                                  icon: Icons.inventory_2_outlined,
                                  title: context.tr('shop.noProducts'),
                                  subtitle: context.tr('shop.noProductsHint'),
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                ),
                if (productsAsync.value case final products?
                    when products.isNotEmpty)
                  SliverPadding(
                    padding: const EdgeInsets.only(top: 4, bottom: 24),
                    sliver: SliverProductGrid(products: products),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _shopScaffold(
    BuildContext context, {
    required String title,
    required Widget child,
  }) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          title,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: child,
    );
  }
}

class _ShopHeader extends StatelessWidget {
  const _ShopHeader({
    required this.seller,
    required this.following,
    required this.followBusy,
    required this.chatBusy,
    required this.onToggleFollow,
    required this.onChat,
  });

  final Seller seller;
  final bool following;
  final bool followBusy;
  final bool chatBusy;
  final VoidCallback onToggleFollow;
  final VoidCallback onChat;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final memberYear = seller.memberSince?.year;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 150,
          width: double.infinity,
          child: seller.coverUrl != null
              ? WImage(url: seller.coverUrl, fit: BoxFit.cover)
              : Container(
                  color: scheme.surfaceContainerHighest,
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.storefront_outlined,
                    size: 46,
                    color: scheme.onSurfaceVariant.withValues(alpha: 0.5),
                  ),
                ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipOval(
                    child: SizedBox(
                      width: 68,
                      height: 68,
                      child: seller.logoUrl != null
                          ? WImage(url: seller.logoUrl, fit: BoxFit.cover)
                          : ColoredBox(
                              color: scheme.surfaceContainerHighest,
                              child: Center(
                                child: Text(
                                  seller.storeName.characters.first.toUpperCase(),
                                  style: theme.textTheme.headlineSmall?.copyWith(
                                    color: Palette.gold,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            Text(
                              seller.storeName,
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            if (seller.verified)
                              const VerifiedBadge(label: 'Verified Seller'),
                          ],
                        ),
                        if (seller.cityCountryLabel.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(
                                Icons.location_on_outlined,
                                size: 14,
                                color: scheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  seller.cityCountryLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (memberYear != null) ...[
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Icon(
                                Icons.calendar_month_outlined,
                                size: 14,
                                color: scheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Member since $memberYear',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: followBusy ? null : onToggleFollow,
                      icon: followBusy
                          ? const SizedBox(
                              width: 17,
                              height: 17,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Icon(
                              following
                                  ? Icons.check
                                  : Icons.person_add_alt_1_outlined,
                              size: 18,
                            ),
                      label: Text(
                        following ? 'Following' : 'Follow Shop',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: chatBusy ? null : onChat,
                      icon: chatBusy
                          ? const SizedBox(
                              width: 17,
                              height: 17,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.chat_bubble_outline, size: 18),
                      label: const Text(
                        'Chat with Seller',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Accepted payment methods configured by the store. Only the public method
/// keys are shown — never account names, numbers or payout details.
class _ShopPayments extends StatelessWidget {
  const _ShopPayments({required this.methods});

  final List<String> methods;

  static const _chips = <String, (String, Color)>{
    'momo': ('MoMo', Color(0xFFFACC15)),
    'bank': ('Bank', Color(0xFF1E3A8A)),
    'cash_on_delivery': ('COD', Color(0xFF15803D)),
    'card': ('Card', Color(0xFF475569)),
    'google_pay': ('GPay', Color(0xFF171717)),
    'apple_pay': ('Apple Pay', Color(0xFF000000)),
    'paypal': ('PayPal', Color(0xFF003087)),
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Payments accepted',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final method in methods)
                if (_chips[method] case final chip?)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: chip.$2,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      chip.$1,
                      style: TextStyle(
                        color: method == 'momo' ? Colors.black : Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ShopStats extends StatelessWidget {
  const _ShopStats({required this.seller, required this.followersCount});

  final Seller seller;
  final int followersCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reviewCount = seller.ratingCount ?? 0;
    final memberYear = seller.memberSince?.year;
    final items = <(IconData, String, String)>[
      (
        Icons.star_rounded,
        seller.ratingAvg != null ? seller.ratingAvg!.toStringAsFixed(1) : '—',
        reviewCount == 1 ? '1 review' : '$reviewCount reviews',
      ),
      (
        Icons.inventory_2_outlined,
        '${seller.productsCount ?? 0}',
        context.tr('shop.statProducts'),
      ),
      (
        Icons.group_outlined,
        '$followersCount',
        context.tr('shop.statFollowers'),
      ),
      (
        Icons.calendar_month_outlined,
        memberYear != null ? '$memberYear' : '—',
        'Member since',
      ),
    ];

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          for (final item in items)
            Expanded(
              child: Column(
                children: [
                  Icon(item.$1, color: Palette.gold, size: 18),
                  const SizedBox(height: 4),
                  Text(
                    item.$2,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    item.$3,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontSize: 10.5,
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
