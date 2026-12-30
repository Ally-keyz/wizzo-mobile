import 'dart:typed_data';

import 'product.dart';

/// Public visual-search flags returned by `/settings/public`.
class VisualSearchAccess {
  const VisualSearchAccess({
    required this.enabled,
    required this.adminTestMode,
  });

  /// Customer-facing feature flag (shows the camera icon for everyone).
  final bool enabled;

  /// Admins may still test visual search while customers are disabled.
  final bool adminTestMode;

  bool get canUse => enabled || adminTestMode;
  bool get adminTestOnly => !enabled && adminTestMode;
}

/// The picked photo sent to `POST /search/image`.
class ImageSearchPayload {
  const ImageSearchPayload({required this.bytes, required this.filename});

  final Uint8List bytes;
  final String filename;
}

class ImageSearchPriceRange {
  const ImageSearchPriceRange({required this.min, required this.max});

  final double min;
  final double max;

  static ImageSearchPriceRange? fromApi(dynamic json) {
    if (json is Map) {
      final min = (json['min'] as num?)?.toDouble();
      final max = (json['max'] as num?)?.toDouble();
      if (min != null && max != null) {
        return ImageSearchPriceRange(min: min, max: max);
      }
    }
    return null;
  }
}

class ImageSearchFacets {
  const ImageSearchFacets({
    this.countries = const [],
    this.priceRange,
  });

  final List<String> countries;
  final ImageSearchPriceRange? priceRange;

  static ImageSearchFacets fromApi(dynamic json) {
    if (json is! Map) return const ImageSearchFacets();
    final rawCountries = json['countries'];
    final countries = rawCountries is List
        ? rawCountries
              .map((e) => e.toString())
              .where((e) => e.isNotEmpty)
              .toList()
        : const <String>[];
    return ImageSearchFacets(
      countries: countries,
      priceRange: ImageSearchPriceRange.fromApi(json['priceRange']),
    );
  }
}

class ImageSearchResult {
  const ImageSearchResult({
    required this.items,
    required this.total,
    required this.page,
    required this.limit,
    required this.totalPages,
    required this.facets,
    required this.testMode,
  });

  final List<Product> items;
  final int total;
  final int page;
  final int limit;
  final int totalPages;
  final ImageSearchFacets facets;
  final bool testMode;

  bool get hasMore => page < totalPages;

  factory ImageSearchResult.fromApi(dynamic data) {
    final map = data is Map<String, dynamic> ? data : const <String, dynamic>{};
    final rawItems = map['items'];
    final items = rawItems is List
        ? rawItems.map(Product.fromApi).toList()
        : <Product>[];
    return ImageSearchResult(
      items: items,
      total: (map['total'] as num?)?.toInt() ?? items.length,
      page: (map['page'] as num?)?.toInt() ?? 1,
      limit: (map['limit'] as num?)?.toInt() ?? 24,
      totalPages: (map['totalPages'] as num?)?.toInt() ?? 0,
      facets: ImageSearchFacets.fromApi(map['facets']),
      testMode: map['testMode'] == true,
    );
  }
}
