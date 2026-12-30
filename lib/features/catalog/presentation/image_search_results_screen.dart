import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/location/location_providers.dart';
import '../../../core/location/location_service.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/w_widgets.dart';
import '../models/image_search.dart';
import '../models/product.dart';
import '../providers/catalog_providers.dart';
import 'image_search_sheet.dart';
import 'product_shelf.dart';

const int _pageSize = 24;
const double _nearbyRadiusKm = 50;

class _FilterOption {
  const _FilterOption(this.value, this.label);

  final String value;
  final String label;
}

/// "Similar Products" results for an image picked via [showImageSearchSheet].
class ImageSearchResultsScreen extends ConsumerStatefulWidget {
  const ImageSearchResultsScreen({super.key, this.payload});

  final ImageSearchPayload? payload;

  @override
  ConsumerState<ImageSearchResultsScreen> createState() =>
      _ImageSearchResultsScreenState();
}

class _ImageSearchResultsScreenState
    extends ConsumerState<ImageSearchResultsScreen> {
  ImageSearchPayload? _payload;
  List<Product> _items = [];
  int _total = 0;
  int _page = 1;
  int _totalPages = 0;
  ImageSearchFacets _facets = const ImageSearchFacets();
  bool _loading = false;
  bool _loadingMore = false;
  bool _testMode = false;
  String _country = '';
  String _priceKey = 'any';
  bool _nearby = false;
  bool _locating = false;
  double? _lat;
  double? _lng;
  String? _errorCode;
  String? _errorMessage;
  int _requestToken = 0;

  @override
  void initState() {
    super.initState();
    _payload = widget.payload;
    if (_payload != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_runSearch(reset: true));
      });
    }
  }

  ({double? min, double? max}) _priceBounds(String key) {
    switch (key) {
      case 'under-25k':
        return (min: null, max: 25000);
      case '25k-100k':
        return (min: 25000, max: 100000);
      case '100k-500k':
        return (min: 100000, max: 500000);
      case 'over-500k':
        return (min: 500000, max: null);
      default:
        return (min: null, max: null);
    }
  }

  List<_FilterOption> _priceOptions(BuildContext context) => [
    _FilterOption('any', context.tr('imageSearch.filters.anyPrice')),
    _FilterOption(
      'under-25k',
      context.tr(
        'imageSearch.filters.underAmount',
        namedArgs: {'amount': formatMoney(25000)},
      ),
    ),
    _FilterOption(
      '25k-100k',
      '${formatMoney(25000)} – ${formatMoney(100000)}',
    ),
    _FilterOption(
      '100k-500k',
      '${formatMoney(100000)} – ${formatMoney(500000)}',
    ),
    _FilterOption(
      'over-500k',
      context.tr(
        'imageSearch.filters.overAmount',
        namedArgs: {'amount': formatMoney(500000)},
      ),
    ),
  ];

  Future<void> _runSearch({required bool reset}) async {
    final payload = _payload;
    if (payload == null) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
      return;
    }
    if (!reset && _loadingMore) return;

    final token = ++_requestToken;
    final nextPage = reset ? 1 : _page + 1;
    final bounds = _priceBounds(_priceKey);

    setState(() {
      if (reset) {
        _loading = true;
        _loadingMore = false;
        _errorCode = null;
        _errorMessage = null;
      } else {
        _loadingMore = true;
      }
    });

    try {
      final result = await ref
          .read(catalogRepositoryProvider)
          .searchProductsByImage(
            bytes: payload.bytes,
            filename: payload.filename,
            country: _country.isEmpty ? null : _country,
            minPrice: bounds.min,
            maxPrice: bounds.max,
            lat: _nearby ? _lat : null,
            lng: _nearby ? _lng : null,
            radiusKm: _nearby ? _nearbyRadiusKm : null,
            page: nextPage,
            limit: _pageSize,
          );
      if (!mounted || token != _requestToken) return;

      final merged = reset
          ? result.items
          : () {
              final seen = _items.map((p) => p.id).toSet();
              final list = [..._items];
              for (final product in result.items) {
                if (seen.add(product.id)) list.add(product);
              }
              return list;
            }();

      setState(() {
        _items = merged;
        _total = result.total;
        _page = result.page;
        _totalPages = result.totalPages;
        _facets = result.facets;
        _testMode = result.testMode;
        _loading = false;
        _loadingMore = false;
        _errorCode = null;
        _errorMessage = null;
      });
    } on ApiException catch (error) {
      if (!mounted || token != _requestToken) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        if (reset) {
          _items = [];
          _total = 0;
          _page = 1;
          _totalPages = 0;
          _errorCode = error.code;
          _errorMessage = error.message;
        }
      });
      if (!reset) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              behavior: SnackBarBehavior.floating,
              content: Text(error.message),
            ),
          );
      }
    } catch (_) {
      if (!mounted || token != _requestToken) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        if (reset) {
          _items = [];
          _total = 0;
          _page = 1;
          _totalPages = 0;
          _errorCode = '';
          _errorMessage = '';
        }
      });
    }
  }

  Future<void> _pickAnotherImage() async {
    final next = await showImageSearchSheet(context);
    if (next == null || !mounted) return;
    setState(() {
      _payload = next;
      _items = [];
      _total = 0;
      _page = 1;
      _totalPages = 0;
      _facets = const ImageSearchFacets();
      _country = '';
      _priceKey = 'any';
      _nearby = false;
      _lat = null;
      _lng = null;
      _errorCode = null;
      _errorMessage = null;
    });
    await _runSearch(reset: true);
  }

  Future<void> _showOptionsSheet({
    required String title,
    required List<_FilterOption> options,
    required String selected,
    required ValueChanged<String> onSelected,
  }) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext);
        return SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.65,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final option in options)
                        ListTile(
                          title: Text(
                            option.label,
                            style: TextStyle(
                              fontWeight: option.value == selected
                                  ? FontWeight.w700
                                  : FontWeight.w400,
                            ),
                          ),
                          trailing: option.value == selected
                              ? const Icon(Icons.check, color: Palette.gold)
                              : null,
                          onTap: () => Navigator.of(sheetContext).pop(option.value),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (choice == null || !mounted) return;
    if (choice != selected) onSelected(choice);
  }

  Future<void> _pickCountry() async {
    final options = <_FilterOption>[
      _FilterOption('', context.tr('imageSearch.filters.allCountries')),
      ..._facets.countries.map((country) => _FilterOption(country, country)),
    ];
    await _showOptionsSheet(
      title: context.tr('imageSearch.chooseCountry'),
      options: options,
      selected: _country,
      onSelected: (value) {
        setState(() => _country = value);
        unawaited(_runSearch(reset: true));
      },
    );
  }

  Future<void> _pickPrice() async {
    await _showOptionsSheet(
      title: context.tr('imageSearch.choosePrice'),
      options: _priceOptions(context),
      selected: _priceKey,
      onSelected: (value) {
        setState(() => _priceKey = value);
        unawaited(_runSearch(reset: true));
      },
    );
  }

  Future<void> _toggleNearby() async {
    if (_nearby) {
      setState(() => _nearby = false);
      unawaited(_runSearch(reset: true));
      return;
    }
    if (_locating) return;
    setState(() => _locating = true);

    final result = await ref.read(locationServiceProvider).detect();
    if (!mounted) return;
    final loc = result.location;
    if (loc == null) {
      setState(() => _locating = false);
      final failure = result.failure;
      final key =
          (failure == LocationFailure.denied ||
              failure == LocationFailure.deniedForever)
          ? 'city.locationDenied'
          : failure == LocationFailure.serviceDisabled
          ? 'city.locationServiceOff'
          : 'imageSearch.locationFailed';
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(context.tr(key)),
          ),
        );
      return;
    }
    setState(() {
      _locating = false;
      _lat = loc.latitude;
      _lng = loc.longitude;
      _nearby = true;
    });
    unawaited(_runSearch(reset: true));
  }

  ({String title, String subtitle}) _errorCopy(BuildContext context) {
    final code = _errorCode ?? '';
    if (code == 'VISUAL_SEARCH_DISABLED') {
      return (
        title: context.tr('imageSearch.disabledTitle'),
        subtitle: context.tr('imageSearch.disabledHint'),
      );
    }
    if (code == 'TOO_MANY_REQUESTS') {
      return (
        title: context.tr('imageSearch.failedTitle'),
        subtitle: context.tr('imageSearch.rateLimited'),
      );
    }
    final message = _errorMessage?.trim() ?? '';
    return (
      title: context.tr('imageSearch.failedTitle'),
      subtitle: message.isNotEmpty
          ? message
          : context.tr('imageSearch.failedHint'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          context.tr('imageSearch.resultsTitle'),
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            tooltip: context.tr('imageSearch.searchAnother'),
            onPressed: _pickAnotherImage,
            icon: const Icon(Icons.photo_camera_outlined),
          ),
        ],
      ),
      body: _payload == null
          ? _emptyNoImage(context)
          : RefreshIndicator(
              onRefresh: () => _runSearch(reset: true),
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(child: _summary(context)),
                  SliverToBoxAdapter(child: _filters(context)),
                  ..._resultsSlivers(context),
                ],
              ),
            ),
    );
  }

  Widget _emptyNoImage(BuildContext context) {
    return WEmptyState(
      icon: Icons.photo_camera_outlined,
      title: context.tr('imageSearch.noImageTitle'),
      subtitle: context.tr('imageSearch.noImageHint'),
      actionLabel: context.tr('imageSearch.title'),
      onAction: _pickAnotherImage,
    );
  }

  Widget _summary(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final payload = _payload;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: payload != null
                ? Image.memory(
                    payload.bytes,
                    width: 76,
                    height: 76,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                  )
                : Container(
                    width: 76,
                    height: 76,
                    color: scheme.secondaryContainer,
                    child: Icon(
                      Icons.image_outlined,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr('imageSearch.searchedWithImage'),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                if (_loading)
                  Text(
                    context.tr('imageSearch.searching'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  )
                else if (_errorCode == null)
                  Text(
                    context.tr(
                      'imageSearch.resultsCount',
                      namedArgs: {'count': '$_total'},
                    ),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                if (_testMode) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: context.appColors.goldSoft,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      context.tr('imageSearch.adminTestOnly'),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: context.appColors.onGoldSoft,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _filters(BuildContext context) {
    final theme = Theme.of(context);
    final priceOptions = _priceOptions(context);
    final selectedPriceLabel = priceOptions
        .firstWhere(
          (option) => option.value == _priceKey,
          orElse: () =>
              _FilterOption('any', context.tr('imageSearch.filters.price')),
        )
        .label;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 2),
      child: Row(
        children: [
          _FilterChipButton(
            label: _country.isEmpty
                ? context.tr('imageSearch.filters.country')
                : _country,
            trailingIcon: Icons.keyboard_arrow_down,
            onTap: _loading ? null : _pickCountry,
            textStyle: theme.textTheme.bodySmall,
          ),
          const SizedBox(width: 8),
          _FilterChipButton(
            label: _priceKey == 'any'
                ? context.tr('imageSearch.filters.price')
                : selectedPriceLabel,
            trailingIcon: Icons.keyboard_arrow_down,
            onTap: _loading ? null : _pickPrice,
          ),
          const SizedBox(width: 8),
          _FilterChipButton(
            label: context.tr('imageSearch.filters.nearbySellers'),
            leadingIcon: Icons.location_on_outlined,
            selected: _nearby,
            loading: _locating,
            onTap: _locating ? null : _toggleNearby,
          ),
        ],
      ),
    );
  }

  List<Widget> _resultsSlivers(BuildContext context) {
    if (_loading) {
      return const [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.only(top: 10, bottom: 24),
            child: ProductGridSkeleton(),
          ),
        ),
      ];
    }

    if (_errorCode != null) {
      final copy = _errorCopy(context);
      final disabled = _errorCode == 'VISUAL_SEARCH_DISABLED';
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: WEmptyState(
            icon: disabled
                ? Icons.photo_camera_back_outlined
                : Icons.cloud_off_outlined,
            title: copy.title,
            subtitle: copy.subtitle,
            actionLabel: disabled ? null : context.tr('common.retry'),
            onAction: disabled ? null : () => unawaited(_runSearch(reset: true)),
          ),
        ),
      ];
    }

    if (_items.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: WEmptyState(
            icon: Icons.search_off,
            title: context.tr('imageSearch.emptyTitle'),
            subtitle: context.tr('imageSearch.emptyHint'),
            actionLabel: context.tr('imageSearch.searchAnother'),
            onAction: _pickAnotherImage,
          ),
        ),
      ];
    }

    return [
      SliverProductGrid(
        products: _items,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      ),
      if (_page < _totalPages)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: SizedBox(
              height: 46,
              child: OutlinedButton(
                onPressed: _loadingMore
                    ? null
                    : () => unawaited(_runSearch(reset: false)),
                style: OutlinedButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  side: BorderSide(color: Theme.of(context).colorScheme.outline),
                ),
                child: _loadingMore
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        context.tr('imageSearch.loadMore'),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
              ),
            ),
          ),
        ),
      const SliverToBoxAdapter(child: SizedBox(height: 24)),
    ];
  }
}

class _FilterChipButton extends StatelessWidget {
  const _FilterChipButton({
    required this.label,
    this.leadingIcon,
    this.trailingIcon,
    this.selected = false,
    this.loading = false,
    this.onTap,
    this.textStyle,
  });

  final String label;
  final IconData? leadingIcon;
  final IconData? trailingIcon;
  final bool selected;
  final bool loading;
  final VoidCallback? onTap;
  final TextStyle? textStyle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final foreground = selected ? Colors.black : scheme.onSurface;

    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          constraints: const BoxConstraints(maxWidth: 210),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? Palette.gold : scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(
              color: selected ? Palette.gold : scheme.outlineVariant,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (loading) ...[
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: foreground,
                  ),
                ),
                const SizedBox(width: 6),
              ] else if (leadingIcon != null) ...[
                Icon(leadingIcon, size: 16, color: foreground),
                const SizedBox(width: 4),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: (textStyle ?? theme.textTheme.bodySmall)?.copyWith(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: foreground,
                  ),
                ),
              ),
              if (trailingIcon != null) ...[
                const SizedBox(width: 2),
                Icon(trailingIcon, size: 16, color: foreground),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
