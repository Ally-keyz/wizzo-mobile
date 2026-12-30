import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../currency/currency_controller.dart';
import 'navigator_keys.dart';
import '../../features/account/presentation/about_screen.dart';
import '../../features/account/presentation/account_screen.dart';
import '../../features/account/presentation/addresses_screen.dart';
import '../../features/account/presentation/appearance_screen.dart';
import '../../features/account/presentation/change_email_screen.dart';
import '../../features/account/presentation/change_password_screen.dart';
import '../../features/account/presentation/currency_screen.dart';
import '../../features/account/presentation/edit_profile_screen.dart';
import '../../features/account/presentation/help_screen.dart';
import '../../features/account/presentation/language_screen.dart';
import '../../features/account/presentation/legal_screen.dart';
import '../../features/account/presentation/notification_settings_screen.dart';
import '../../features/account/presentation/order_detail_screen.dart';
import '../../features/account/presentation/orders_screen.dart';
import '../../features/account/presentation/payment_methods_screen.dart';
import '../../features/account/presentation/reviews_screen.dart';
import '../../features/account/presentation/wallet_screen.dart';
import '../../features/account/presentation/wishlist_screen.dart';
import '../../features/auth/presentation/forgot_password_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/onboarding_screen.dart';
import '../../features/auth/presentation/role_choice_screen.dart';
import '../../features/auth/presentation/buyer_signup_screen.dart';
import '../../features/auth/presentation/seller_signup_screen.dart';
import '../../features/kyc/presentation/seller_verification_screen.dart';
import '../../features/auth/providers/auth_provider.dart';
import '../../features/cart/presentation/cart_screen.dart';
import '../../features/catalog/presentation/browse_screen.dart';
import '../../features/catalog/presentation/categories_screen.dart';
import '../../features/catalog/presentation/home_screen.dart';
import '../../features/catalog/presentation/nearby_sellers_screen.dart';
import '../../features/catalog/presentation/product_detail_screen.dart';
import '../../features/catalog/presentation/search_screen.dart';
import '../../features/catalog/presentation/second_hand_screen.dart';
import '../../features/catalog/presentation/shop_screen.dart';
import '../../features/checkout/models/checkout.dart';
import '../../features/checkout/presentation/checkout_screen.dart';
import '../../features/checkout/presentation/deals_screen.dart';
import '../../features/checkout/presentation/order_confirmation_screen.dart';
import '../../features/messages/presentation/conversation_screen.dart';
import '../../features/videos/presentation/shorts_feed_screen.dart';
import '../../features/messages/presentation/messages_screen.dart';
import '../../features/notifications/presentation/notifications_screen.dart';
import '../../features/catalog/models/product.dart';
import '../../features/catalog/models/image_search.dart';
import '../../features/catalog/presentation/image_search_results_screen.dart';
import '../../features/seller/models/supplier.dart';
import '../../features/seller/presentation/create_store_screen.dart';
import '../../features/seller/presentation/dropship_picker_screen.dart';
import '../../features/seller/presentation/my_products_screen.dart';
import '../../features/seller/presentation/payment_accounts_screen.dart';
import '../../features/seller/presentation/product_form_screen.dart';
import '../../features/seller/presentation/seller_home_screen.dart';
import '../../features/seller/presentation/seller_earnings_screen.dart';
import '../../features/seller/presentation/seller_funds_screen.dart';
import '../../features/seller/presentation/seller_order_detail_screen.dart';
import '../../features/seller/presentation/seller_orders_screen.dart';
import '../../features/seller/presentation/store_settings_screen.dart';
import '../widgets/bottom_nav.dart';

/// Shared route observer so screens can react to being covered/uncovered by
/// another route (e.g. the shorts feed pauses its video when a page is pushed
/// on top of it).
final appRouteObserver = RouteObserver<ModalRoute<void>>();

/// Routes that belong to the signed-in experience. Guests who chose
/// "Continue as Guest" can browse every other public marketplace route.
const _signInRequiredExact = <String>{
  '/account',
  '/cart',
  '/checkout',
  '/order-confirmation',
  '/notifications',
  '/wishlist',
  '/addresses',
  '/payment-methods',
  '/wallet',
  '/reviews',
  '/edit-profile',
  '/change-email',
  '/change-password',
  '/notification-settings',
  '/language',
  '/currency',
  '/appearance',
};

/// Whether a guest browser may open [path] without signing in.
bool isGuestAllowedPath(String path) {
  // Seller verification stays public so the intro can lead into sign-up.
  if (path == '/seller/verification') return true;
  if (path == '/seller' || path.startsWith('/seller/')) return false;
  if (path == '/orders' ||
      path == '/order' ||
      path.startsWith('/order/')) {
    return false;
  }
  if (path == '/messages' ||
      path == '/conversation' ||
      path.startsWith('/conversation/')) {
    return false;
  }
  return !_signInRequiredExact.contains(path);
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final goRouter = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/home',
    observers: [appRouteObserver],
    // Rebuild the current route when the display currency (or its rates)
    // changes. Without this, MaterialApp.router rebuilds but the cached route
    // pages keep their old prices until the user navigates away and back.
    refreshListenable: currencyController,
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      final loggedIn = auth.isSignedIn;
      final path = state.matchedLocation;
      final splashish =
          path == '/login' ||
          path == '/onboarding' ||
          path == '/forgot-password' ||
          path == '/role-choice' ||
          path == '/sign-up' ||
          path == '/sign-up-seller';
      if (!loggedIn) {
        // Auth and onboarding screens are always reachable while signed out.
        if (splashish) return null;
        // The seller verification intro is also available to guests so the
        // "Become a Seller" pitch can lead into sign-up; signed-in users resume
        // their draft/status on the same route.
        if (path == '/seller/verification') return null;
        // Account-only areas send guests to sign-in instead of trapping them.
        if (!isGuestAllowedPath(path)) return '/login';
        // Public catalog browsing opens only after choosing "Continue as
        // Guest"; otherwise the first-launch onboarding -> login flow remains.
        if (auth.browsingAsGuest) return null;
        return '/onboarding';
      }
      if (loggedIn && splashish) return '/home';
      return null;
    },
    routes: [
      GoRoute(path: '/onboarding', builder: (_, _) => const OnboardingScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(
        path: '/forgot-password',
        builder: (_, _) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/role-choice',
        builder: (_, _) => const RoleChoiceScreen(),
      ),
      GoRoute(path: '/sign-up', builder: (_, _) => const BuyerSignUpScreen()),
      GoRoute(
        path: '/sign-up-seller',
        builder: (_, state) => SellerSignUpScreen(
          individual: state.uri.queryParameters['type'] == 'individual',
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            WMarketShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
              ..._buildSharedRoutes(),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/categories',
                builder: (_, _) => const CategoriesScreen(),
              ),
              ..._buildSharedRoutes(),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/account',
                builder: (_, _) => const AccountScreen(),
              ),
              ..._buildSharedRoutes(),
            ],
          ),
        ],
      ),
    ],
  );

  ref.onDispose(goRouter.dispose);
  return goRouter;
});

/// Shared absolute routes registered in every shell branch so the bottom
/// navigation stays visible while browsing pushed pages.
List<RouteBase> _buildSharedRoutes() => [
  GoRoute(path: '/messages', builder: (_, _) => const MessagesScreen()),
  GoRoute(path: '/cart', builder: (_, _) => const CartScreen()),
  GoRoute(path: '/checkout', builder: (_, _) => const CheckoutScreen()),
  GoRoute(
    path: '/order-confirmation',
    redirect: (_, state) => state.extra == null ? '/home' : null,
    builder: (_, state) =>
        OrderConfirmationScreen(summary: state.extra as PlacementSummary?),
  ),
  GoRoute(
    path: '/product/:id',
    builder: (_, state) =>
        ProductDetailScreen(productId: state.pathParameters['id']!),
  ),
  GoRoute(
    path: '/browse/:slug',
    builder: (_, state) => BrowseScreen(slug: state.pathParameters['slug']!),
  ),
  GoRoute(path: '/search', builder: (_, _) => const SearchScreen()),
  GoRoute(
    path: '/search/image',
    builder: (_, state) => ImageSearchResultsScreen(
      payload: state.extra is ImageSearchPayload
          ? state.extra! as ImageSearchPayload
          : null,
    ),
  ),
  GoRoute(
    path: '/notifications',
    builder: (_, _) => const NotificationsScreen(),
  ),
  GoRoute(
    path: '/conversation/:id',
    builder: (_, state) =>
        ConversationScreen(conversationId: state.pathParameters['id']!),
  ),
  GoRoute(
    path: '/shop/:slug',
    builder: (_, state) => ShopScreen(storeSlug: state.pathParameters['slug']!),
  ),
  GoRoute(
    path: '/shorts',
    builder: (_, state) {
      final store = state.uri.queryParameters['store'];
      final product = state.uri.queryParameters['product'];
      return ShortsFeedScreen(store: store, startProductId: product);
    },
  ),
  GoRoute(
    path: '/sellers/nearby',
    builder: (_, _) => const NearbySellersScreen(),
  ),
  GoRoute(path: '/deals/all', builder: (_, _) => const DealsAllScreen()),
  GoRoute(path: '/second-hand', builder: (_, _) => const SecondHandScreen()),
  GoRoute(path: '/orders', builder: (_, _) => const OrdersScreen()),
  GoRoute(
    path: '/order/:id',
    builder: (_, state) =>
        OrderDetailScreen(orderId: state.pathParameters['id']!),
  ),
  // Seller verification (KYC) and seller dashboard
  GoRoute(
    path: '/seller/verification',
    builder: (_, _) => const SellerVerificationScreen(),
  ),
  GoRoute(path: '/seller', builder: (_, _) => const SellerGateScreen()),
  GoRoute(
    path: '/seller/create-store',
    builder: (_, state) => CreateStoreScreen(
      individual: state.uri.queryParameters['type'] == 'individual',
    ),
  ),
  GoRoute(
    path: '/seller/products',
    builder: (_, _) => const MyProductsScreen(),
  ),
  GoRoute(
    path: '/seller/product/new',
    builder: (_, state) => ProductFormScreen(
      dropship: state.extra is DropshipSelection
          ? state.extra! as DropshipSelection
          : null,
      secondHand: state.uri.queryParameters['type'] == 'second_hand',
    ),
  ),
  GoRoute(
    path: '/seller/dropship',
    builder: (_, _) => const DropshipPickerScreen(),
  ),
  GoRoute(
    path: '/seller/product/:id/edit',
    builder: (_, state) => ProductFormScreen(
      product: state.extra is Product ? state.extra! as Product : null,
    ),
  ),
  GoRoute(
    path: '/seller/orders',
    builder: (_, _) => const SellerOrdersScreen(),
  ),
  GoRoute(
    path: '/seller/order/:id',
    builder: (_, state) =>
        SellerOrderDetailScreen(orderId: state.pathParameters['id']!),
  ),
  GoRoute(
    path: '/seller/earnings',
    builder: (_, _) => const SellerEarningsScreen(),
  ),
  GoRoute(path: '/seller/funds', builder: (_, _) => const SellerFundsScreen()),
  GoRoute(
    path: '/seller/payment-accounts',
    builder: (_, _) => const PaymentAccountsScreen(),
  ),
  GoRoute(
    path: '/seller/settings',
    builder: (_, _) => const StoreSettingsScreen(),
  ),
  GoRoute(path: '/wishlist', builder: (_, _) => const WishlistScreen()),
  GoRoute(path: '/addresses', builder: (_, _) => const AddressesScreen()),
  GoRoute(
    path: '/payment-methods',
    builder: (_, _) => const PaymentMethodsScreen(),
  ),
  GoRoute(path: '/wallet', builder: (_, _) => const WalletScreen()),
  GoRoute(path: '/reviews', builder: (_, _) => const ReviewsScreen()),
  GoRoute(path: '/help', builder: (_, _) => const HelpScreen()),
  GoRoute(path: '/language', builder: (_, _) => const LanguageScreen()),
  GoRoute(path: '/currency', builder: (_, _) => const CurrencyScreen()),
  GoRoute(path: '/appearance', builder: (_, _) => const AppearanceScreen()),
  GoRoute(path: '/about', builder: (_, _) => const AboutScreen()),
  GoRoute(path: '/privacy', builder: (_, _) => const PrivacyScreen()),
  GoRoute(path: '/terms', builder: (_, _) => const TermsScreen()),
  GoRoute(path: '/edit-profile', builder: (_, _) => const EditProfileScreen()),
  GoRoute(path: '/change-email', builder: (_, _) => const ChangeEmailScreen()),
  GoRoute(
    path: '/change-password',
    builder: (_, _) => const ChangePasswordScreen(),
  ),
  GoRoute(
    path: '/notification-settings',
    builder: (_, _) => const NotificationSettingsScreen(),
  ),
];
