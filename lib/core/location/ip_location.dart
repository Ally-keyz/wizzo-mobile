import 'dart:convert';

import 'package:http/http.dart' as http;

/// Coarse country detected from the device's public IP.
class IpGeoCountry {
  const IpGeoCountry({this.countryCode, this.country});

  final String? countryCode;
  final String? country;
}

/// Detects the visitor's country from their public IP (no permission prompt).
///
/// Mirrors the web storefront's keyless providers (`ipapi.co` then
/// `ipwho.is`, plus `ipinfo.io` as a third option). Returns null when offline
/// or when every provider fails, so callers keep the current default.
Future<IpGeoCountry?> detectCountryFromIp() async {
  const headers = {
    'Accept': 'application/json',
    'User-Agent': 'WizzoMobile/1.0',
  };

  Future<Map<String, dynamic>?> getJson(String url) async {
    try {
      final res = await http
          .get(Uri.parse(url), headers: headers)
          .timeout(const Duration(seconds: 4));
      if (res.statusCode != 200) return null;
      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  final ipapi = await getJson('https://ipapi.co/json/');
  if (ipapi != null && ipapi['error'] != true) {
    final code = ipapi['country_code']?.toString();
    final name = ipapi['country_name']?.toString();
    if ((code != null && code.trim().isNotEmpty) ||
        (name != null && name.trim().isNotEmpty)) {
      return IpGeoCountry(countryCode: code?.trim(), country: name?.trim());
    }
  }

  final ipwho = await getJson('https://ipwho.is/');
  if (ipwho != null && ipwho['success'] != false) {
    final code = ipwho['country_code']?.toString();
    final name = ipwho['country']?.toString();
    if ((code != null && code.trim().isNotEmpty) ||
        (name != null && name.trim().isNotEmpty)) {
      return IpGeoCountry(countryCode: code?.trim(), country: name?.trim());
    }
  }

  final ipinfo = await getJson('https://ipinfo.io/json');
  if (ipinfo != null) {
    final code = ipinfo['country']?.toString().trim();
    if (code != null && code.length == 2) {
      return IpGeoCountry(countryCode: code);
    }
  }

  return null;
}
