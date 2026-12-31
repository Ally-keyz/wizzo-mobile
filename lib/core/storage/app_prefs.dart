import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Lightweight persistence for session + UI preferences.
class AppPrefs {
  AppPrefs._();

  static SharedPreferences? _prefs;

  static const _kAccessToken = 'wizzo_access_token';
  static const _kRefreshToken = 'wizzo_refresh_token';
  static const _kUser = 'wizzo_user';
  static const _kGuestMode = 'wizzo_guest_mode';
  static const _kOnboardingSeen = 'wizzo_onboarding_seen';
  static const _kThemeMode = 'wizzo_theme_mode';
  static const _kLanguage = 'wizzo_language';
  static const _kLastCity = 'wizzo_last_city';
  static const _kLastLat = 'wizzo_last_lat';
  static const _kLastLng = 'wizzo_last_lng';
  static const _kLocationPrompted = 'wizzo_location_prompted';
  static const _kNotifyOrders = 'wizzo_notify_orders';
  static const _kNotifyChat = 'wizzo_notify_chat';
  static const _kNotifyPromo = 'wizzo_notify_promo';
  static const _kNotifySystem = 'wizzo_notify_system';
  static const _kCurrency = 'wizzo_currency';
  static const _kCurrencyChosen = 'wizzo_currency_chosen';
  static const _kCookieConsent = 'wizzo_cookie_consent';
  static const _kKycStepPrefix = 'wizzo_kyc_step_';

  static Future<SharedPreferences> get _instance async {
    return _prefs ??= await SharedPreferences.getInstance();
  }

  // ---- Session ---------------------------------------------------------
  static Future<String?> accessToken() async =>
      (await _instance).getString(_kAccessToken);
  static Future<String?> refreshToken() async =>
      (await _instance).getString(_kRefreshToken);
  static Future<String?> userJson() async =>
      (await _instance).getString(_kUser);

  static Future<void> saveSession(
    String access,
    String refresh,
    Map<String, dynamic> user,
  ) async {
    final p = await _instance;
    await p.setString(_kAccessToken, access);
    await p.setString(_kRefreshToken, refresh);
    if (user.isNotEmpty) {
      await p.setString(_kUser, mapToJson(user));
    }
  }

  static Future<void> saveUser(Map<String, dynamic> user) async {
    final p = await _instance;
    await p.setString(_kUser, mapToJson(user));
  }

  static Future<void> clearSession() async {
    final p = await _instance;
    await p.remove(_kAccessToken);
    await p.remove(_kRefreshToken);
    await p.remove(_kUser);
  }

  /// Whether the user chose "Continue as Guest" so they can browse without
  /// an account (required by App Store review for marketplace apps).
  static Future<bool> guestMode() async =>
      (await _instance).getBool(_kGuestMode) ?? false;

  static Future<void> setGuestMode(bool value) async {
    await (await _instance).setBool(_kGuestMode, value);
  }

  // ---- Seller verification (KYC) step ------------------------------------
  /// Last wizard step opened for [applicationId]; the authoritative draft,
  /// documents and status still live on the server.
  static Future<int?> kycStep(String applicationId) async {
    final value = (await _instance).getInt('$_kKycStepPrefix$applicationId');
    if (value != null && value >= 1 && value <= 5) return value;
    return null;
  }

  static Future<void> setKycStep(String applicationId, int step) async {
    await (await _instance).setInt('$_kKycStepPrefix$applicationId', step);
  }

  static Future<void> clearKycStep(String applicationId) async {
    await (await _instance).remove('$_kKycStepPrefix$applicationId');
  }

  // ---- UI preferences ---------------------------------------------------
  static Future<bool> onboardingSeen() async =>
      (await _instance).getBool(_kOnboardingSeen) ?? false;

  static Future<void> setOnboardingSeen(bool value) async {
    (await _instance).setBool(_kOnboardingSeen, value);
  }

  static Future<String> themeMode() async =>
      (await _instance).getString(_kThemeMode) ?? 'system';

  static Future<void> setThemeMode(String value) async {
    (await _instance).setString(_kThemeMode, value);
  }

  static Future<String> language() async =>
      (await _instance).getString(_kLanguage) ?? 'en';

  static Future<void> setLanguage(String value) async {
    (await _instance).setString(_kLanguage, value);
  }

  static Future<String> lastCity() async =>
      (await _instance).getString(_kLastCity) ?? '';

  static Future<void> setLastCity(String value) async {
    (await _instance).setString(_kLastCity, value);
  }

  /// Last known device coordinates, used to sort nearby sellers. Null until
  /// the user grants location access.
  static Future<(double, double)?> lastCoords() async {
    final p = await _instance;
    final lat = p.getDouble(_kLastLat);
    final lng = p.getDouble(_kLastLng);
    if (lat == null || lng == null) return null;
    return (lat, lng);
  }

  static Future<void> setLastCoords(double lat, double lng) async {
    final p = await _instance;
    await p.setDouble(_kLastLat, lat);
    await p.setDouble(_kLastLng, lng);
  }

  /// Whether we've already shown the OS location prompt once, so we don't nag
  /// the user on every launch.
  static Future<bool> locationPrompted() async =>
      (await _instance).getBool(_kLocationPrompted) ?? false;

  static Future<void> setLocationPrompted(bool value) async {
    (await _instance).setBool(_kLocationPrompted, value);
  }

  // ---- Notification preferences ------------------------------------------
  static Future<bool> notifyOrders() async =>
      (await _instance).getBool(_kNotifyOrders) ?? true;

  static Future<void> setNotifyOrders(bool value) async {
    (await _instance).setBool(_kNotifyOrders, value);
  }

  static Future<bool> notifyChat() async =>
      (await _instance).getBool(_kNotifyChat) ?? true;

  static Future<void> setNotifyChat(bool value) async {
    (await _instance).setBool(_kNotifyChat, value);
  }

  static Future<bool> notifyPromo() async =>
      (await _instance).getBool(_kNotifyPromo) ?? true;

  static Future<void> setNotifyPromo(bool value) async {
    (await _instance).setBool(_kNotifyPromo, value);
  }

  static Future<bool> notifySystem() async =>
      (await _instance).getBool(_kNotifySystem) ?? true;

  static Future<void> setNotifySystem(bool value) async {
    (await _instance).setBool(_kNotifySystem, value);
  }

  // ---- Cookie consent ------------------------------------------------------
  static Future<String?> cookieConsent() async =>
      (await _instance).getString(_kCookieConsent);

  static Future<void> setCookieConsent(String value) async {
    (await _instance).setString(_kCookieConsent, value);
  }

  // ---- Display currency --------------------------------------------------
  /// Whether the user explicitly picked a currency (as opposed to the
  /// country-based default). Missing/false means auto-detection may update it.
  static Future<bool> currencyChosen() async =>
      (await _instance).getBool(_kCurrencyChosen) ?? false;

  static Future<void> setCurrencyChosen(bool value) async {
    await (await _instance).setBool(_kCurrencyChosen, value);
  }

  static Future<Map<String, dynamic>?> currency() async {
    final raw = (await _instance).getString(_kCurrency);
    if (raw == null || raw.isEmpty) return null;
    try {
      final data = jsonDecode(raw);
      return data is Map<String, dynamic> ? data : null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> setCurrency(
    String code,
    Map<String, double>? rates,
    DateTime? updatedAt,
  ) async {
    final prefs = await _instance;
    await prefs.setString(
      _kCurrency,
      jsonEncode({
        'code': code,
        'rates': ?rates,
        'ratesUpdatedAt': ?updatedAt?.millisecondsSinceEpoch,
      }),
    );
  }

  static String mapToJson(Map<String, dynamic> map) => jsonEncode(map);
}
