import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../location/ip_location.dart';
import '../storage/app_prefs.dart';
import 'currencies.dart';
import 'currency_service.dart';

/// Snapshot of the active display currency and its RWF exchange rates.
@immutable
class CurrencyState {
  const CurrencyState({required this.code, this.rates, this.ratesUpdatedAt});

  /// ISO 4217 display currency code.
  final String code;

  /// RWF → X rates snapshot (null until first fetch).
  final Map<String, double>? rates;

  final DateTime? ratesUpdatedAt;
}

/// Global, app-wide display-currency store.
///
/// Mirrors the web frontend's Zustand `wizzo-currency` store: defaults to the
/// currency of the user's country (profile country → device IP → saved
/// preference), while an explicit choice from the currency picker wins from
/// then on. Every price rendered through [formatFromBase] updates instantly.
class CurrencyController extends ValueNotifier<CurrencyState> {
  CurrencyController() : super(const CurrencyState(code: 'USD'));

  static const _maxAge = Duration(hours: 12);

  bool _hydrated = false;
  bool _chosen = false;

  /// Whether the user explicitly picked a currency (never auto-overridden).
  bool get isUserChosen => _chosen;

  /// Loads the persisted currency, refreshes rates once, and (unless the user
  /// already picked one) resolves the default currency from their country.
  /// Network work is always non-blocking so app startup stays instant.
  Future<void> init() async {
    if (_hydrated) return;
    _hydrated = true;
    _chosen = await AppPrefs.currencyChosen();
    final saved = await AppPrefs.currency();
    if (saved != null) {
      final savedCode = saved['code'];
      final rates = saved['rates'];
      final updatedAt = saved['ratesUpdatedAt'];
      value = CurrencyState(
        code: isSupportedCurrency(savedCode) ? savedCode as String : 'USD',
        rates: rates is Map
            ? rates.map((k, v) => MapEntry('$k', v is num ? v.toDouble() : 0))
            : null,
        ratesUpdatedAt: updatedAt is num
            ? DateTime.fromMillisecondsSinceEpoch(updatedAt.toInt())
            : null,
      );
    }
    unawaited(refreshRatesIfStale());
    if (!_chosen) unawaited(syncFromLocation());
  }

  /// Explicit user selection from the currency picker. Persisted and protected
  /// from future location-based overrides.
  Future<void> setCurrency(String code) async {
    final c = isSupportedCurrency(code) ? code : 'USD';
    _chosen = true;
    final state = value;
    value = CurrencyState(
      code: c,
      rates: state.rates,
      ratesUpdatedAt: state.ratesUpdatedAt,
    );
    await AppPrefs.setCurrency(c, state.rates, state.ratesUpdatedAt);
    await AppPrefs.setCurrencyChosen(true);
  }

  /// Applies the currency of [country] (ISO code or English name) as the
  /// default unless the user has explicitly chosen a currency.
  Future<void> applyCountryDefault(String? country) async {
    if (_chosen) return;
    final code = currencyForCountry(country);
    if (code == null || code == value.code) return;

    final state = value;
    value = CurrencyState(
      code: code,
      rates: state.rates,
      ratesUpdatedAt: state.ratesUpdatedAt,
    );
    await AppPrefs.setCurrency(code, state.rates, state.ratesUpdatedAt);
    await AppPrefs.setCurrencyChosen(false);
  }

  /// Resolves the visitor's country without prompting for permissions:
  /// 1) the signed-in profile's country (stored with the session), then
  /// 2) coarse IP geolocation. Never overrides an explicit currency choice.
  Future<void> syncFromLocation() async {
    if (_chosen) return;

    final rawUser = await AppPrefs.userJson();
    if (rawUser != null && rawUser.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawUser);
        if (decoded is Map) {
          final codeCountry = decoded['countryCode']?.toString();
          if (currencyForCountry(codeCountry) != null) {
            await applyCountryDefault(codeCountry);
            return;
          }
          final nameCountry = decoded['country']?.toString();
          if (currencyForCountry(nameCountry) != null) {
            await applyCountryDefault(nameCountry);
            return;
          }
        }
      } catch (_) {
        // Corrupt cached profile — fall back to IP geolocation below.
      }
    }

    final detected = await detectCountryFromIp();
    if (detected == null) return;
    await applyCountryDefault(detected.countryCode ?? detected.country);
  }

  /// Refetches rates only when the cached snapshot is older than 12h.
  /// Never throws; falls back to the static snapshot when offline.
  Future<void> refreshRatesIfStale() async {
    final state = value;
    final stale =
        state.ratesUpdatedAt == null ||
        DateTime.now().difference(state.ratesUpdatedAt!) > _maxAge;
    if (!stale) return;
    final rates = await fetchLatestRates();
    // Re-read the current code: a country default may have been applied while
    // the rates request was in flight.
    final current = value;
    if (rates != null) {
      final updatedAt = DateTime.now();
      value = CurrencyState(
        code: current.code,
        rates: rates,
        ratesUpdatedAt: updatedAt,
      );
      await AppPrefs.setCurrency(current.code, rates, updatedAt);
    } else if (current.rates == null) {
      value = CurrencyState(code: current.code);
      await AppPrefs.setCurrency(current.code, null, null);
    }
  }
}

/// Singleton used across the app (mirrors the Zustand store singleton).
final CurrencyController currencyController = CurrencyController();
