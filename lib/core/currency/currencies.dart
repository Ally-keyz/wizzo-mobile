/// Currency definitions mirroring the web frontend's `currencies.ts`.
///
/// The app's base unit is RWF — every numeric price from the API is treated
/// as Rwandan Francs and converted to the display currency client-side.
class CurrencyDef {
  const CurrencyDef({
    required this.code,
    required this.name,
    required this.symbol,
    required this.decimals,
    required this.flagCode,
  });

  /// ISO 4217 code, e.g. `USD`.
  final String code;

  /// English display name, e.g. `US Dollar`.
  final String name;

  /// Fallback symbol, e.g. `$`.
  final String symbol;

  /// Number of decimals used when formatting (0 for most African currencies).
  final int decimals;

  /// ISO 3166-1 alpha-2 country code whose flag represents this currency
  /// (used with [FlagIcon] to show flags instead of code text).
  final String flagCode;
}

const String kBaseCurrency = 'RWF';

const List<CurrencyDef> kCurrencies = [
  CurrencyDef(code: 'RWF', name: 'Rwandan Franc', symbol: 'FRw', decimals: 2, flagCode: 'rw'),
  CurrencyDef(code: 'USD', name: 'US Dollar', symbol: r'$', decimals: 2, flagCode: 'us'),
  CurrencyDef(code: 'EUR', name: 'Euro', symbol: '€', decimals: 2, flagCode: 'eu'),
  CurrencyDef(code: 'GBP', name: 'British Pound', symbol: '£', decimals: 2, flagCode: 'gb'),
  CurrencyDef(code: 'KES', name: 'Kenyan Shilling', symbol: 'KSh', decimals: 0, flagCode: 'ke'),
  CurrencyDef(code: 'UGX', name: 'Ugandan Shilling', symbol: 'USh', decimals: 0, flagCode: 'ug'),
  CurrencyDef(code: 'TZS', name: 'Tanzanian Shilling', symbol: 'TSh', decimals: 0, flagCode: 'tz'),
  CurrencyDef(code: 'BIF', name: 'Burundian Franc', symbol: 'FBu', decimals: 0, flagCode: 'bi'),
  CurrencyDef(code: 'NGN', name: 'Nigerian Naira', symbol: '₦', decimals: 0, flagCode: 'ng'),
  CurrencyDef(code: 'ZAR', name: 'South African Rand', symbol: 'R', decimals: 2, flagCode: 'za'),
  CurrencyDef(code: 'GHS', name: 'Ghanaian Cedi', symbol: 'GH₵', decimals: 2, flagCode: 'gh'),
  CurrencyDef(code: 'XOF', name: 'West African CFA Franc', symbol: 'CFA', decimals: 0, flagCode: 'ci'),
  CurrencyDef(code: 'XAF', name: 'Central African CFA Franc', symbol: 'FCFA', decimals: 0, flagCode: 'cm'),
  CurrencyDef(code: 'ETB', name: 'Ethiopian Birr', symbol: 'Br', decimals: 2, flagCode: 'et'),
  CurrencyDef(code: 'CAD', name: 'Canadian Dollar', symbol: r'CA$', decimals: 2, flagCode: 'ca'),
  CurrencyDef(code: 'AUD', name: 'Australian Dollar', symbol: r'A$', decimals: 2, flagCode: 'au'),
  CurrencyDef(code: 'JPY', name: 'Japanese Yen', symbol: '¥', decimals: 0, flagCode: 'jp'),
  CurrencyDef(code: 'CNY', name: 'Chinese Yuan', symbol: 'CN¥', decimals: 2, flagCode: 'cn'),
  CurrencyDef(code: 'INR', name: 'Indian Rupee', symbol: '₹', decimals: 2, flagCode: 'in'),
  CurrencyDef(code: 'AED', name: 'UAE Dirham', symbol: 'AED', decimals: 2, flagCode: 'ae'),
  CurrencyDef(code: 'SAR', name: 'Saudi Riyal', symbol: 'SR', decimals: 2, flagCode: 'sa'),
  CurrencyDef(code: 'QAR', name: 'Qatari Riyal', symbol: 'QR', decimals: 2, flagCode: 'qa'),
  CurrencyDef(code: 'CHF', name: 'Swiss Franc', symbol: 'CHF', decimals: 2, flagCode: 'ch'),
  CurrencyDef(code: 'SEK', name: 'Swedish Krona', symbol: 'kr', decimals: 2, flagCode: 'se'),
  CurrencyDef(code: 'NOK', name: 'Norwegian Krone', symbol: 'kr', decimals: 2, flagCode: 'no'),
  CurrencyDef(code: 'DKK', name: 'Danish Krone', symbol: 'kr', decimals: 2, flagCode: 'dk'),
  CurrencyDef(code: 'PLN', name: 'Polish Zloty', symbol: 'zł', decimals: 2, flagCode: 'pl'),
  CurrencyDef(code: 'TRY', name: 'Turkish Lira', symbol: '₺', decimals: 2, flagCode: 'tr'),
  CurrencyDef(code: 'BRL', name: 'Brazilian Real', symbol: r'R$', decimals: 2, flagCode: 'br'),
  CurrencyDef(code: 'MXN', name: 'Mexican Peso', symbol: r'MX$', decimals: 2, flagCode: 'mx'),
  CurrencyDef(code: 'EGP', name: 'Egyptian Pound', symbol: 'E£', decimals: 2, flagCode: 'eg'),
  CurrencyDef(code: 'MAD', name: 'Moroccan Dirham', symbol: 'DH', decimals: 2, flagCode: 'ma'),
];

/// Returns the [CurrencyDef] for a code, defaulting to USD when unknown.
CurrencyDef currencyDef(String code) {
  for (final c in kCurrencies) {
    if (c.code == code) return c;
  }
  return kCurrencies[1];
}

/// Whether [code] is one of the supported currencies.
bool isSupportedCurrency(Object? code) {
  if (code is! String) return false;
  return kCurrencies.any((c) => c.code == code);
}

/// ISO 3166-1 alpha-2 country code -> ISO 4217 currency code.
const Map<String, String> kCurrencyByCountry = {
  // East Africa
  'RW': 'RWF',
  'BI': 'BIF',
  'KE': 'KES',
  'TZ': 'TZS',
  'UG': 'UGX',
  'ET': 'ETB',
  // West Africa (CFA franc zone)
  'CI': 'XOF',
  'SN': 'XOF',
  'BF': 'XOF',
  'ML': 'XOF',
  'NE': 'XOF',
  'TG': 'XOF',
  'GW': 'XOF',
  // Central Africa (CFA franc zone)
  'CM': 'XAF',
  'CF': 'XAF',
  'TD': 'XAF',
  'CG': 'XAF',
  'GQ': 'XAF',
  // Other Africa
  'NG': 'NGN',
  'GH': 'GHS',
  'EG': 'EGP',
  'MA': 'MAD',
  'ZA': 'ZAR',
  'NA': 'ZAR',
  // Asia / Middle East
  'IN': 'INR',
  'CN': 'CNY',
  'JP': 'JPY',
  'SA': 'SAR',
  'QA': 'QAR',
  'AE': 'AED',
  // Americas
  'US': 'USD',
  'EC': 'USD',
  'PA': 'USD',
  'SV': 'USD',
  'PR': 'USD',
  'VI': 'USD',
  'ZW': 'USD',
  'CA': 'CAD',
  'MX': 'MXN',
  'BR': 'BRL',
  // Europe
  'GB': 'GBP',
  'CH': 'CHF',
  'LI': 'CHF',
  'SE': 'SEK',
  'NO': 'NOK',
  'DK': 'DKK',
  'PL': 'PLN',
  'TR': 'TRY',
  'FR': 'EUR',
  'DE': 'EUR',
  'IT': 'EUR',
  'ES': 'EUR',
  'PT': 'EUR',
  'NL': 'EUR',
  'BE': 'EUR',
  'AT': 'EUR',
  'IE': 'EUR',
  'FI': 'EUR',
  'GR': 'EUR',
  'LU': 'EUR',
  'SK': 'EUR',
  'SI': 'EUR',
  'LV': 'EUR',
  'LT': 'EUR',
  'EE': 'EUR',
  'CY': 'EUR',
  'MT': 'EUR',
  'HR': 'EUR',
  'XK': 'EUR',
  'AD': 'EUR',
  'ME': 'EUR',
  'SM': 'EUR',
  // Oceania
  'AU': 'AUD',
};

/// English country names (as returned by profile/IP geolocation) -> ISO code.
const Map<String, String> kCountryNameToCode = {
  'RWANDA': 'RW',
  'KENYA': 'KE',
  'UGANDA': 'UG',
  'TANZANIA': 'TZ',
  'UNITED REPUBLIC OF TANZANIA': 'TZ',
  'BURUNDI': 'BI',
  'ETHIOPIA': 'ET',
  'NIGERIA': 'NG',
  'GHANA': 'GH',
  'SOUTH AFRICA': 'ZA',
  'NAMIBIA': 'NA',
  'EGYPT': 'EG',
  'MOROCCO': 'MA',
  'IVORY COAST': 'CI',
  "CÔTE D'IVOIRE": 'CI',
  'COTE D IVOIRE': 'CI',
  'SENEGAL': 'SN',
  'BURKINA FASO': 'BF',
  'MALI': 'ML',
  'NIGER': 'NE',
  'TOGO': 'TG',
  'GUINEA-BISSAU': 'GW',
  'CAMEROON': 'CM',
  'CENTRAL AFRICAN REPUBLIC': 'CF',
  'CHAD': 'TD',
  'CONGO': 'CG',
  'REPUBLIC OF THE CONGO': 'CG',
  'EQUATORIAL GUINEA': 'GQ',
  'UNITED STATES': 'US',
  'UNITED STATES OF AMERICA': 'US',
  'USA': 'US',
  'ECUADOR': 'EC',
  'PANAMA': 'PA',
  'EL SALVADOR': 'SV',
  'PUERTO RICO': 'PR',
  'ZIMBABWE': 'ZW',
  'CANADA': 'CA',
  'MEXICO': 'MX',
  'BRAZIL': 'BR',
  'UNITED KINGDOM': 'GB',
  'UK': 'GB',
  'GREAT BRITAIN': 'GB',
  'SWITZERLAND': 'CH',
  'LIECHTENSTEIN': 'LI',
  'SWEDEN': 'SE',
  'NORWAY': 'NO',
  'DENMARK': 'DK',
  'POLAND': 'PL',
  'TURKEY': 'TR',
  'TÜRKIYE': 'TR',
  'TURKIYE': 'TR',
  'FRANCE': 'FR',
  'GERMANY': 'DE',
  'ITALY': 'IT',
  'SPAIN': 'ES',
  'PORTUGAL': 'PT',
  'NETHERLANDS': 'NL',
  'BELGIUM': 'BE',
  'AUSTRIA': 'AT',
  'IRELAND': 'IE',
  'FINLAND': 'FI',
  'GREECE': 'GR',
  'LUXEMBOURG': 'LU',
  'SLOVAKIA': 'SK',
  'SLOVENIA': 'SI',
  'LATVIA': 'LV',
  'LITHUANIA': 'LT',
  'ESTONIA': 'EE',
  'CYPRUS': 'CY',
  'MALTA': 'MT',
  'CROATIA': 'HR',
  'KOSOVO': 'XK',
  'ANDORRA': 'AD',
  'MONTENEGRO': 'ME',
  'SAN MARINO': 'SM',
  'AUSTRALIA': 'AU',
  'INDIA': 'IN',
  'CHINA': 'CN',
  'JAPAN': 'JP',
  'SAUDI ARABIA': 'SA',
  'QATAR': 'QA',
  'UNITED ARAB EMIRATES': 'AE',
  'UAE': 'AE',
};

/// Currency for a country code (`"RW"`) or English name (`"Rwanda"`), when
/// that currency is supported. Returns null for unknown countries so callers
/// never guess.
String? currencyForCountry(String? country) {
  final raw = country?.trim();
  if (raw == null || raw.isEmpty) return null;
  final upper = raw.toUpperCase();
  final code = upper.length == 2 ? upper : kCountryNameToCode[upper];
  if (code == null) return null;
  final currency = kCurrencyByCountry[code];
  return currency != null && isSupportedCurrency(currency) ? currency : null;
}

