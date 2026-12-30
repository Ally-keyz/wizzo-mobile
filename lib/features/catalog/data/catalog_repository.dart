import '../../../core/network/api_client.dart';
import '../models/deal.dart';
import '../models/image_search.dart';
import '../models/product.dart';
import '../models/seller.dart';

/// Products, categories, deals, sellers and search against the live API.
class CatalogRepository {
  CatalogRepository(this._api);

  final ApiClient _api;

  // -- Products -----------------------------------------------------------
  Future<Paged<Product>> feed({int limit = 20, String? cursor}) async {
    final data = await _api.get(
      '/products/feed',
      query: {'limit': limit, if (cursor != null) 'cursor': cursor},
    );
    final List items = data is Map
        ? ((data['items'] ?? const []) as List)
        : (data is List ? data : const []);
    return Paged(
      items: items.map(Product.fromApi).toList(),
      page: 1,
      hasNext: data is Map ? (data['hasMore'] as bool? ?? false) : false,
      nextCursor: data is Map ? data['nextCursor'] as String? : null,
    );
  }

  Future<List<Product>> products({
    int limit = 24,
    int page = 1,
    String? sort,
    String? categorySlug,
    String? search,
  }) async {
    final data = await _api.get(
      '/products',
      query: {
        'limit': limit,
        'page': page,
        if (sort != null) 'sort': sort,
        if (categorySlug != null) 'category': categorySlug,
        if (search != null) 'search': search,
      },
    );
    return _productList(data);
  }

  Future<Product> product(String id) async {
    final data = await _api.get('/products/$id');
    return Product.fromApi(data);
  }

  /// Every product that is currently discounted (`discountPrice > 0` with an
  /// unexpired `discountEndsAt`), regardless of whether a deal banner wraps
  /// it. This is the same endpoint the web storefront uses for its deals page
  /// and is the fallback that keeps the home deals rail populated when no
  /// active deal banner exists.
  Future<List<Product>> discountedProducts({int limit = 50}) async {
    final data = await _api.get(
      '/products',
      query: {'limit': limit, 'page': 1, 'discount': 'true'},
    );
    return _productList(data);
  }

  /// Pre-owned marketplace listings (`listingType=second_hand`) in the used
  /// condition, newest first. Backs the home rail and the full listing page.
  Future<List<Product>> secondHandProducts({
    int limit = 24,
    int page = 1,
  }) async {
    final data = await _api.get(
      '/products',
      query: {
        'limit': limit,
        'page': page,
        'listingType': 'second_hand',
        'condition': 'used',
        'sort': 'newest',
      },
    );
    return _productList(data);
  }

  Future<List<Product>> related(String id, {int limit = 10}) async {
    final data = await _api.get(
      '/products/$id/related',
      query: {'limit': limit},
    );
    return _productList(data);
  }

  Future<List<Product>> categoryProducts(
    String slug, {
    int limit = 24,
    int page = 1,
    String? sort,
    Map<String, dynamic>? filters,
  }) async {
    final data = await _api.get(
      '/categories/$slug/products',
      query: {
        'limit': limit,
        'page': page,
        if (sort != null) 'sort': sort,
        ...?filters,
      },
    );
    return _productList(data);
  }

  // -- Search ---------------------------------------------------------------
  Future<List<Product>> searchProducts(String q, {int limit = 24}) async {
    final data = await _api.get(
      '/search',
      query: {'q': q, 'type': 'products', 'limit': limit},
    );
    return _productList(data);
  }

  // -- Visual (image) search -------------------------------------------------
  /// Reads the public visual-search flags. When the endpoint doesn't expose
  /// them (older backend) the camera entry point stays hidden.
  Future<VisualSearchAccess> visualSearchAccess() async {
    final data = await _api.get('/settings/public');
    final visual = data is Map ? data['visualSearch'] : null;
    if (visual is! Map) {
      return const VisualSearchAccess(enabled: false, adminTestMode: false);
    }
    return VisualSearchAccess(
      enabled: visual['enabled'] == true,
      adminTestMode: visual['adminTestMode'] == true,
    );
  }

  /// Uploads a photo to `POST /search/image` and returns visually similar
  /// products ranked by the backend.
  Future<ImageSearchResult> searchProductsByImage({
    required List<int> bytes,
    String filename = 'image-search.jpg',
    String? country,
    double? minPrice,
    double? maxPrice,
    double? lat,
    double? lng,
    double? radiusKm,
    int page = 1,
    int limit = 24,
  }) async {
    final fields = <String, String>{
      if (country != null && country.trim().isNotEmpty)
        'country': country.trim(),
      if (minPrice != null) 'minPrice': '${minPrice.round()}',
      if (maxPrice != null) 'maxPrice': '${maxPrice.round()}',
      if (lat != null) 'lat': '$lat',
      if (lng != null) 'lng': '$lng',
      if (radiusKm != null) 'radiusKm': '$radiusKm',
      'page': '$page',
      'limit': '$limit',
    };
    final safeName = filename.contains('.') ? filename : '$filename.jpg';
    final data = await _api.postMultipart(
      '/search/image',
      fields: fields,
      fieldName: 'image',
      bytes: bytes,
      filename: safeName,
    );
    return ImageSearchResult.fromApi(data);
  }

  // -- Categories ----------------------------------------------------------
  Future<List<CategoryNode>> categoryTree() async {
    final data = await _api.get('/categories/tree');
    return CategoryNode.parseTree(data);
  }

  // -- Sellers ---------------------------------------------------------------
  Future<List<Seller>> sellers({int limit = 24, String? city}) async {
    final data = await _api.get(
      '/sellers',
      query: {
        'limit': limit,
        if (city != null && city.isNotEmpty) 'city': city,
      },
    );
    return _sellerList(data);
  }

  Future<List<Seller>> nearbySellers({
    double? lat,
    double? lng,
    double radiusKm = 50,
    int limit = 50,
  }) async {
    final data = await _api.get(
      '/sellers/nearby',
      query: {
        if (lat != null) 'lat': lat,
        if (lng != null) 'lng': lng,
        'radius': radiusKm,
        'limit': limit,
      },
    );
    return _sellerList(data);
  }

  Future<Seller> seller(String storeSlug) async {
    final data = await _api.get('/sellers/$storeSlug');
    return Seller.fromApi(data);
  }

  Future<List<Product>> sellerProducts(
    String storeSlug, {
    int limit = 24,
    int page = 1,
  }) async {
    final data = await _api.get(
      '/products',
      query: {'store': storeSlug, 'limit': limit, 'page': page},
    );
    return _productList(data);
  }

  Future<({bool following, int followersCount})> followSeller(
    String sellerId,
  ) async {
    final data = await _api.post('/sellers/$sellerId/follow');
    return _followState(data);
  }

  Future<({bool following, int followersCount})> unfollowSeller(
    String sellerId,
  ) async {
    final data = await _api.delete('/sellers/$sellerId/follow');
    return _followState(data);
  }

  ({bool following, int followersCount}) _followState(dynamic data) {
    final map = data is Map ? data : const {};
    return (
      following: map['following'] == true,
      followersCount: (map['followersCount'] as num?)?.toInt() ?? 0,
    );
  }

  // -- Deals -----------------------------------------------------------------
  /// Active flash deals (public endpoint, used for the home "Exclusive Deals"
  /// rail). The plain `/deals` route is admin-only and 401s for app users.
  Future<List<Deal>> deals() async {
    final data = await _api.get('/deals/flash');
    return _dealList(data);
  }

  /// Today's deals (public endpoint, used by the "All Deals" page).
  Future<List<Deal>> todayDeals() async {
    final data = await _api.get('/deals/today');
    return _dealList(data);
  }

  /// Every public deal type, merged. Each endpoint is fetched independently and
  /// a failure (or maintenance 503) in one of them degrades to an empty list
  /// instead of failing the whole rail — the previous `Future.wait` made the
  /// section vanish whenever a single endpoint errored.
  Future<List<Deal>> allActiveDeals() async {
    final batches = await Future.wait([
      _safeDeals('/deals/flash'),
      _safeDeals('/deals/today'),
      _safeDeals('/deals/type/limited'),
      _safeDeals('/deals/type/clearance'),
    ]);

    final seen = <String>{};
    final merged = <Deal>[];
    for (final batch in batches) {
      for (final deal in batch) {
        if (seen.add(deal.id)) merged.add(deal);
      }
    }
    return merged;
  }

  Future<List<Deal>> _safeDeals(String path) async {
    try {
      final data = await _api.get(path);
      return _dealList(data);
    } catch (_) {
      return const [];
    }
  }

  // -- Helpers ---------------------------------------------------------------
  List<Deal> _dealList(dynamic data) {
    final List list = data is Map
        ? (data['deals'] ?? const []) as List
        : (data as List);
    return list.map(Deal.fromApi).toList();
  }

  List<Product> _productList(dynamic data) {
    if (data is List) return data.map(Product.fromApi).toList();
    if (data is Map) {
      final items = data['products'] ?? data['items'] ?? data['data'];
      if (items is List) {
        return items.map(Product.fromApi).toList();
      }
      if (data['results'] is List) {
        return (data['results'] as List).map(Product.fromApi).toList();
      }
    }
    return const [];
  }

  List<Seller> _sellerList(dynamic data) {
    if (data is List) return data.map(Seller.fromApi).toList();
    if (data is Map) {
      final items =
          data['sellers'] ?? data['items'] ?? data['data'] ?? data['results'];
      if (items is List) return items.map(Seller.fromApi).toList();
    }
    return const [];
  }
}

// Paged{...} helper for infinite lists.
class Paged<T> {
  const Paged({
    required this.items,
    required this.page,
    this.hasNext = false,
    this.nextCursor,
  });

  final List<T> items;
  final int page;
  final bool hasNext;
  final String? nextCursor;

  factory Paged.empty() => const Paged(items: [], page: 1);
}
