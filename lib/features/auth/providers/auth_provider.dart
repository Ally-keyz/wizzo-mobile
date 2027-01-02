import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/currency/currency_controller.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/api_providers.dart';
import '../../../core/storage/app_prefs.dart';
import '../../account/providers/account_providers.dart';
import '../../cart/providers/cart_provider.dart';
import '../../seller/data/seller_repository.dart';
import '../../seller/models/store_payout.dart';
import '../../seller/providers/seller_providers.dart';
import '../../notifications/data/notification_repository.dart';
import '../../notifications/data/push_notification_service.dart';
import '../data/auth_repository.dart';
import '../models/user.dart';

class AuthState {
  const AuthState({
    this.user,
    this.initializing = true,
    this.browsingAsGuest = false,
  });

  final User? user;
  final bool initializing;

  /// True after the user explicitly chose "Continue as Guest". Guests can
  /// browse the public marketplace but are sent to sign-in for account,
  /// cart, chat and selling actions.
  final bool browsingAsGuest;

  bool get isSignedIn => !initializing && user != null && user!.id.isNotEmpty;
  bool get isGuest => !initializing && user == null;
}

class AuthController extends Notifier<AuthState> {
  bool _upgradingRole = false;

  @override
  AuthState build() {
    _init();
    return const AuthState();
  }

  Future<void> _init() async {
    final api = ref.read(apiClientProvider);
    final repo = ref.read(authRepositoryProvider);

    api.onAccessToken = AppPrefs.accessToken;
    api.onRefresh = repo.refresh;
    api.onSessionExpired = () {
      // Guest-mode screens can make public/unauthorised requests that come
      // back 401 (e.g. cart or wishlist); those must never clear guest mode.
      if (state.user == null) return;
      _signOutSilently();
    };

    final access = await AppPrefs.accessToken();
    final userJson = await AppPrefs.userJson();
    if (access != null && access.isNotEmpty && userJson != null) {
      final user = User.fromApi(_decodeUser(userJson));
      state = AuthState(user: user, initializing: false);
      unawaited(
        currencyController.applyCountryDefault(user.countryCode ?? user.country),
      );
    } else {
      final guest = await AppPrefs.guestMode();
      state = AuthState(
        user: null,
        initializing: false,
        browsingAsGuest: guest,
      );
    }
  }

  /// Lets the user browse the marketplace without an account. Required by
  /// App Store review for apps that offer account creation.
  Future<void> continueAsGuest() async {
    await AppPrefs.setGuestMode(true);
    state = const AuthState(
      user: null,
      initializing: false,
      browsingAsGuest: true,
    );
  }

  Map<String, dynamic> _decodeUser(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return const {};
  }

  Future<void> login({required String email, required String password}) async {
    final result = await ref
        .read(authRepositoryProvider)
        .login(email.trim(), password);
    await _accept(result);
  }

  Future<void> register({
    required String fullName,
    required String email,
    required String password,
  }) async {
    final result = await ref
        .read(authRepositoryProvider)
        .register(fullName: fullName, email: email, password: password);
    await _accept(result);
  }

  Future<void> registerSeller({
    required String fullName,
    required String email,
    required String password,
    String? sellerType,
    String? storeName,
    String? aboutStore,
    String? country,
    String? district,
    String? city,
  }) async {
    final result = await ref
        .read(authRepositoryProvider)
        .registerSeller(
          fullName: fullName,
          email: email,
          password: password,
          sellerType: sellerType,
          storeName: storeName,
          aboutStore: aboutStore,
          country: country,
          district: district,
          city: city,
        );
    await _accept(result);
  }

  /// Creates a store for an existing (buyer) account, then force-refreshes the
  /// token so the JWT carries the new `seller` role and reloads the user.
  Future<User> registerStore({
    required String storeName,
    String? sellerType,
    String? aboutStore,
    String? logoUrl,
    String? country,
    String? district,
    String? city,
    double? longitude,
    double? latitude,
    StorePayout? payout,
  }) async {
    await ref
        .read(sellerRepositoryProvider)
        .registerStore(
          storeName: storeName,
          sellerType: sellerType,
          aboutStore: aboutStore,
          logoUrl: logoUrl,
          country: country,
          district: district,
          city: city,
          longitude: longitude,
          latitude: latitude,
          payout: payout,
        );

    return _refreshRoleAndUser();
  }

  /// Refreshes the JWT and reloads the user so the session's stored role
  /// matches reality. Used after store creation and, via [syncRoleWithStore],
  /// for accounts that already had a store when they signed in (their login
  /// token still carries the old `buyer` role, which makes role-protected
  /// seller endpoints return 403).
  Future<User> _refreshRoleAndUser() async {
    final repo = ref.read(authRepositoryProvider);
    final refreshed = await repo.refresh();
    if (refreshed == null) {
      throw const ApiException(
        status: 0,
        code: 'auth',
        message: 'Your session could not be upgraded. Sign in again.',
      );
    }

    final currentRefresh = await AppPrefs.refreshToken();
    final data = await ref.read(apiClientProvider).get('/users/me');
    final rawUser =
        data is Map<String, dynamic> && data['user'] is Map<String, dynamic>
        ? data['user']
        : data;
    final user = User.fromApi(rawUser);
    await repo.persistSession(
      AuthResult(
        accessToken: refreshed,
        refreshToken: currentRefresh,
        user: user,
      ),
    );
    state = AuthState(user: user, initializing: false);
    return user;
  }

  /// Best-effort role upgrade: never throws. Signature is idempotent, so the
  /// seller gate can call it safely on every rebuild until the role flips.
  Future<void> syncRoleWithStore() async {
    if (_upgradingRole) return;
    _upgradingRole = true;
    try {
      await _refreshRoleAndUser();
      ref.invalidate(myStoreProvider);
      ref.invalidate(sellerStatsProvider);
      ref.invalidate(sellerOrdersProvider);
      ref.invalidate(myProductsProvider);
    } catch (_) {
      // Offline or transient failure: buyer endpoints still work and the
      // seller screens surface their own per-request errors with retry.
    } finally {
      _upgradingRole = false;
    }
  }

  Future<void> sendEmailOtp(String email) {
    return ref.read(authRepositoryProvider).sendEmailOtp(email);
  }

  Future<void> verifyEmailOtp(String email, String code) async {
    await ref.read(authRepositoryProvider).verifyEmailOtp(email, code);
    await markEmailVerified();
  }

  Future<void> markEmailVerified() async {
    final current = state.user;
    if (current == null) return;
    final updated = current.copyWith(emailVerified: true);
    await AppPrefs.saveUser(updated.toJson());
    state = AuthState(user: updated, initializing: false);
  }

  Future<void> google() async {
    final result = await ref.read(authRepositoryProvider).google();
    await _accept(result);
  }

  Future<void> _accept(AuthResult result) async {
    if (result.accessToken == null) {
      throw const ApiException(
        status: 0,
        code: 'auth',
        message: 'Sign-in failed. Please try again.',
      );
    }
    final repo = ref.read(authRepositoryProvider);
    await repo.persistSession(result);
    await AppPrefs.setGuestMode(false);
    state = AuthState(user: result.user, initializing: false);
    _resetUserScopedProviders();
    unawaited(
      currencyController.applyCountryDefault(
        result.user?.countryCode ?? result.user?.country,
      ),
    );
  }

  /// Clears cached cart/wishlist/notification data so a guest who just signed
  /// in does not keep guest-time errors, and a signed-out account never leaks
  /// its previous data into guest browsing.
  void _resetUserScopedProviders() {
    ref.invalidate(cartProvider);
    ref.invalidate(wishlistProvider);
    ref.invalidate(notificationsProvider);
  }

  /// Signs out instantly and reliably.
  ///
  /// Local auth state is flipped synchronously so every logout button reacts
  /// immediately — even offline or on a slow network. Remote cleanup (revoking
  /// the session + removing this device's push token) runs best-effort in the
  /// background with the captured credentials and never blocks or fails logout.
  Future<void> logout() async {
    state = const AuthState(user: null, initializing: false);
    _resetUserScopedProviders();

    final access = await AppPrefs.accessToken();
    final refresh = await AppPrefs.refreshToken();
    final push = ref.read(pushNotificationServiceProvider);
    final repo = ref.read(authRepositoryProvider);

    unawaited(
      push.unregisterForUser(accessToken: access).catchError((Object _) {}),
    );
    unawaited(
      repo
          .logout(accessToken: access, refreshToken: refresh)
          .catchError((Object _) {}),
    );

    await AppPrefs.clearSession();
    await AppPrefs.setGuestMode(false);
  }

  Future<void> _signOutSilently() async {
    state = const AuthState(user: null, initializing: false);
    _resetUserScopedProviders();
    await AppPrefs.clearSession();
    await AppPrefs.setGuestMode(false);
  }

  Future<void> updateUser(User user) async {
    await AppPrefs.saveUser(user.toJson());
    state = AuthState(user: user, initializing: false);
    unawaited(
      currencyController.applyCountryDefault(user.countryCode ?? user.country),
    );
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(
  AuthController.new,
);

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(ref.watch(apiClientProvider));
});
