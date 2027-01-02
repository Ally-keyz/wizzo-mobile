import '../../../core/utils/formatters.dart';

enum NotificationType { order, chat, promo, system }

/// The kind of screen a notification should open when tapped.
enum NotificationTargetKind {
  conversation,
  order,
  ordersList,
  returns,
  store,
  product,
  sellerVerification,
}

class NotificationTarget {
  const NotificationTarget(this.kind, this.id);

  final NotificationTargetKind kind;
  final String id;
}

/// Resolves the in-app route for a notification payload.
///
/// Shared by the notification list and the push/local-notification handler so
/// tapping the same notice reaches the same screen everywhere. Returns null
/// when the notice has no navigable destination (it is still marked read).
String? notificationRouteForData(
  Map<String, dynamic> data, {
  bool isSeller = false,
  String? rawType,
}) {
  String? value(String key) {
    final raw = data[key]?.toString().trim();
    return raw == null || raw.isEmpty ? null : raw;
  }

  final dataType = value('type');
  if (dataType == 'seller_verification' ||
      value('target') == '/seller/verification') {
    return '/seller/verification';
  }

  final link = value('link') ?? value('url');
  if (link != null && link.startsWith('/') && !link.startsWith('//')) {
    return link;
  }

  final conversationId = value('conversationId');
  if (conversationId != null) {
    return '/conversation/${Uri.encodeComponent(conversationId)}';
  }

  final orderId = value('orderId');
  if (orderId != null) {
    return isSeller
        ? '/seller/order/${Uri.encodeComponent(orderId)}'
        : '/order/${Uri.encodeComponent(orderId)}';
  }

  if (value('orderGroupId') != null) {
    return isSeller ? '/seller/orders' : '/orders';
  }

  if (value('returnRequestId') != null) {
    return isSeller ? '/seller/orders' : '/orders';
  }

  final productId = value('productId');
  if (productId != null) {
    return '/product/${Uri.encodeComponent(productId)}';
  }

  // /shop/:slug accepts the store id as a fallback, same as the seller cards.
  final store = value('storeSlug') ?? value('storeId');
  if (store != null) {
    return '/shop/${Uri.encodeComponent(store)}';
  }

  // Legacy notices saved without routing ids still land somewhere useful.
  final t = (dataType ?? rawType ?? '').toLowerCase();
  if (t.isEmpty) return null;
  if (t.contains('seller_verification') || t.contains('kyc')) {
    return '/seller/verification';
  }
  if (t.contains('message') || t.contains('chat')) {
    return '/messages';
  }
  if (t.contains('return') || t.contains('refund')) {
    return isSeller ? '/seller/orders' : '/orders';
  }
  if (t.contains('order') || t.contains('payment')) {
    return isSeller ? '/seller/orders' : '/orders';
  }
  return null;
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.title,
    this.message,
    this.type = NotificationType.system,
    this.rawType = '',
    this.read = false,
    this.createdAt,
    this.data = const {},
  });

  final String id;
  final String title;
  final String? message;
  final NotificationType type;
  /// Original server type string (e.g. `new_order`, `seller_verification`).
  final String rawType;
  final bool read;
  final DateTime? createdAt;

  /// Free-form payload describing what the notice is about. The server fills
  /// this in per type: `{conversationId}` for chat, `{orderId, orderNumber}`
  /// for orders, `{storeId, storeSlug}` for follows, and so on.
  final Map<String, String> data;

  /// The screen this notification belongs to, or null when the server didn't
  /// say (announcements, system notices) — tapping those just marks them read.
  ///
  /// Order of checks matters: an order notification also carries the store it
  /// came from, and a chat notice carries the sender, so the most specific
  /// identifier has to win.
  NotificationTarget? get target {
    final dataType = _field('type');
    if (dataType == 'seller_verification' ||
        _field('target') == '/seller/verification') {
      return const NotificationTarget(
        NotificationTargetKind.sellerVerification,
        '',
      );
    }
    final conversationId = _field('conversationId');
    if (conversationId != null) {
      return NotificationTarget(
        NotificationTargetKind.conversation,
        conversationId,
      );
    }
    final orderId = _field('orderId');
    if (orderId != null) {
      return NotificationTarget(NotificationTargetKind.order, orderId);
    }
    if (_field('orderGroupId') != null ||
        _field('returnRequestId') != null) {
      return const NotificationTarget(NotificationTargetKind.ordersList, '');
    }
    // /shop/:slug accepts the store id as a fallback, same as the seller cards.
    final store = _field('storeSlug') ?? _field('storeId');
    if (store != null) {
      return NotificationTarget(NotificationTargetKind.store, store);
    }
    final productId = _field('productId');
    if (productId != null) {
      return NotificationTarget(NotificationTargetKind.product, productId);
    }
    if (notificationFallbackRoute(rawType: rawType) != null) {
      return const NotificationTarget(NotificationTargetKind.ordersList, '');
    }
    return null;
  }

  String? _field(String key) {
    final value = data[key];
    if (value == null) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  factory AppNotification.fromApi(dynamic json) {
    if (json is! Map<String, dynamic>) {
      throw const FormatException('Invalid notification');
    }
    final rawType = json['type']?.toString().toLowerCase() ?? '';
    // `payment_*` notices are about an order, they just don't say "order" in
    // the type — without this they fell through to the generic system icon.
    final type = rawType.contains('order') || rawType.contains('payment')
        ? NotificationType.order
        : rawType.contains('chat') || rawType.contains('message')
        ? NotificationType.chat
        : rawType == 'new_product' ||
              rawType.contains('promo') ||
              rawType.contains('deal') ||
              rawType.contains('price')
        ? NotificationType.promo
        : NotificationType.system;
    return AppNotification(
      id: json['id']?.toString() ?? json['_id']?.toString() ?? '',
      title: resolveString(json['title'], fallback: ''),
      message: resolveString(json['message'] ?? json['body']),
      type: type,
      rawType: rawType,
      read: json['read'] == true || json['isRead'] == true,
      createdAt: tryParseDate(json['createdAt'] ?? json['sentAt']),
      data: _parseData(json['data']),
    );
  }

  /// Mongoose types the payload as `Mixed`, so it can arrive as a map of
  /// anything. Only the string ids we route on are useful.
  static Map<String, String> _parseData(Object? raw) {
    if (raw is! Map) return const {};
    final out = <String, String>{};
    raw.forEach((key, value) {
      if (value != null) {
        out[key.toString()] = value.toString();
      }
    });
    return out;
  }

  AppNotification copyWith({bool? read}) => AppNotification(
    id: id,
    title: title,
    message: message,
    type: type,
    rawType: rawType,
    read: read ?? this.read,
    createdAt: createdAt,
    data: data,
  );
}

/// Whether a type string has a sensible list-page fallback when no ids exist.
String? notificationFallbackRoute({required String rawType}) {
  return notificationRouteForData(const {}, rawType: rawType);
}
