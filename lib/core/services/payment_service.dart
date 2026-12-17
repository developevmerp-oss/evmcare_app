import 'dart:convert';
import 'package:crypto/crypto.dart';

class PaymentService {
  PaymentService._();
  static final PaymentService instance = PaymentService._();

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
