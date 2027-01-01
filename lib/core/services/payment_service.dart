import 'dart:convert';
import 'package:crypto/crypto.dart';
import '../constants/api_endpoints.dart';
import '../network/api_client.dart';

class PlatformFeeBreakdown {
  final double platformFee;
  final double taxPercentage;
  final double baseAmount;
  final double taxAmount;

  const PlatformFeeBreakdown({
    this.platformFee = 0.0,
    this.taxPercentage = 0.0,
    this.baseAmount = 0.0,
    this.taxAmount = 0.0,
  });

  static const zero = PlatformFeeBreakdown();
}

class PaymentService {
  PaymentService._();
  static final PaymentService instance = PaymentService._();

  /// Fetches the platform fee breakdown from `GET /api/v1/public/platform-fee`.
  /// Defaults to `PlatformFeeBreakdown.zero` if missing, null, or on error.
  Future<PlatformFeeBreakdown> fetchPlatformFeeBreakdown() async {
    try {
      final res = await ApiClient.instance.get(ApiEndpoints.platformFee);
      return _parsePlatformFeeBreakdown(res);
    } catch (_) {
      return PlatformFeeBreakdown.zero;
    }
  }

  /// Fetches the total platform fee amount from `GET /api/v1/public/platform-fee`.
  /// Defaults to `0.0` if the backend returns null, missing, or errors.
  Future<double> fetchPlatformFee() async {
    final breakdown = await fetchPlatformFeeBreakdown();
    return breakdown.platformFee;
  }

  static double _nonNegDouble(dynamic v) {
    if (v == null) return 0.0;
    if (v is num) return v < 0 ? 0.0 : v.toDouble();
    final parsed = double.tryParse(v.toString().trim()) ?? 0.0;
    return parsed < 0 ? 0.0 : parsed;
  }

  static PlatformFeeBreakdown _parsePlatformFeeBreakdown(dynamic res) {
    if (res == null) return PlatformFeeBreakdown.zero;
    if (res is num || res is String) {
      final fee = _nonNegDouble(res);
      return PlatformFeeBreakdown(platformFee: fee, baseAmount: fee);
    }
    if (res is Map) {
      final inner = res['obj'] is Map
          ? Map<String, dynamic>.from(res['obj'] as Map)
          : (res['data'] is Map
              ? Map<String, dynamic>.from(res['data'] as Map)
              : Map<String, dynamic>.from(res));

      final fee = _nonNegDouble(
        inner['platform_fee'] ??
            inner['platformFee'] ??
            inner['fee'] ??
            inner['amount'] ??
            inner['value'],
      );
      final taxPct = _nonNegDouble(
        inner['tax_percentage'] ?? inner['taxPercentage'],
      );
      final base = inner.containsKey('platform_fee_base') ||
              inner.containsKey('platformFeeBase')
          ? _nonNegDouble(
              inner['platform_fee_base'] ?? inner['platformFeeBase'],
            )
          : fee;
      final tax = _nonNegDouble(
        inner['platform_fee_tax'] ?? inner['platformFeeTax'],
      );

      return PlatformFeeBreakdown(
        platformFee: fee,
        taxPercentage: taxPct,
        baseAmount: base,
        taxAmount: tax,
      );
    }
    return PlatformFeeBreakdown.zero;
  }

  static const String cyberSourceSecretKey =
      'e0149059aadb4f46a06569d9f9b0d49dfc75e5b28af84bdf909c1cf2e92c427ac10f2b57d89f4d48bbb23f329a41b1f32663297b16b8449ead9fbf2b4942d12eb4d6d9d837e2492e8adaed6c874ad9b7791b7a5f92714fb791bd21f7b75b81e4b1e9e9a558034fd9bf4b64b4ea37f62579eca9e8b820436ba781a5bf0b803a96';

  /// Exact port of `Signature_Generator.sign(params)`.
  static String signCyberSource(Map<String, String> params) {
    final signedFieldNames = (params['signed_field_names'] ?? '').split(',');
    final parts = signedFieldNames
        .map((field) => '$field=${params[field] ?? ''}')
        .toList();
    final dataToSign = parts.join(',');
    final key = utf8.encode(cyberSourceSecretKey);
    final bytes = utf8.encode(dataToSign);
    final hmacSha256 = Hmac(sha256, key);
    final digest = hmacSha256.convert(bytes);
    return base64Encode(digest.bytes);
  }
}
