import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import '../constants/api_endpoints.dart';
import '../network/api_client.dart';

class PaymentService {
  PaymentService._();
  static final PaymentService instance = PaymentService._();

  // Exact keys from Android Fragment_Book_Appointment_Option_Page / Fragment_Instant_Consultation_Payment / Fragment_Wallet_List_Add
  static const String stripePublishKey =
      'pk_live_51QiJ4vAKMITbovGcPvvpLwfWOVaMm5QvgYSkHKKEz1cSThUvSMWFdYSxJ4kF6keBucu5TrbpfVrlq97VRjvBRGTI00OTV5ZnV4';
  static const String stripeSecretKey =
      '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';

  static const String cyberSourceSecretKey =
      'e0149059aadb4f46a06569d9f9b0d49dfc75e5b28af84bdf909c1cf2e92c427ac10f2b57d89f4d48bbb23f329a41b1f32663297b16b8449ead9fbf2b4942d12eb4d6d9d837e2492e8adaed6c874ad9b7791b7a5f92714fb791bd21f7b75b81e4b1e9e9a558034fd9bf4b64b4ea37f62579eca9e8b820436ba781a5bf0b803a96';

  static bool _stripeInitialized = false;

  void ensureStripeInitialized() {
    if (_stripeInitialized) return;
    Stripe.publishableKey = stripePublishKey;
    _stripeInitialized = true;
  }

  /// Exact port of Android `paymentUsingStripe()` -> customer -> ephemeral_key -> payment_intent -> PaymentSheet.
  /// Returns `paymentIntentId` on completion, or `null` if cancelled.
  Future<String?> presentStripePaymentSheet({
    required int amountDollars,
    String merchantDisplayName = 'EVM Care',
  }) async {
    ensureStripeInitialized();
    final dio = Dio();
    final authHeader = 'Bearer $stripeSecretKey';

    // 1. Create customer
    final custResp = await dio.post<String>(
      'https://api.stripe.com/v1/customers',
      options: Options(headers: {'Authorization': authHeader}),
    );
    final custJson = jsonDecode(custResp.data!) as Map<String, dynamic>;
    final customerId = custJson['id'].toString();

    // 2. Create ephemeral key
    final ephResp = await dio.post<String>(
      'https://api.stripe.com/v1/ephemeral_keys',
      data: {'customer': customerId},
      options: Options(
        contentType: Headers.formUrlEncodedContentType,
        headers: {
          'Authorization': authHeader,
          'Stripe-Version': '2022-08-01',
        },
      ),
    );
    final ephJson = jsonDecode(ephResp.data!) as Map<String, dynamic>;
    final ephemeralKey = ephJson['id'].toString();

    // 3. Create payment intent
    final piResp = await dio.post<String>(
      'https://api.stripe.com/v1/payment_intents',
      data: {
        'amount': (amountDollars * 100).toString(),
        'currency': 'usd',
        'customer': customerId,
        'automatic_payment_methods[enabled]': 'true',
      },
      options: Options(
        contentType: Headers.formUrlEncodedContentType,
        headers: {'Authorization': authHeader},
      ),
    );
    final piJson = jsonDecode(piResp.data!) as Map<String, dynamic>;
    final clientSecret = piJson['client_secret'].toString();
    final paymentIntentId = piJson['id'].toString();

    // 4. Present PaymentSheet
    await Stripe.instance.initPaymentSheet(
      paymentSheetParameters: SetupPaymentSheetParameters(
        merchantDisplayName: merchantDisplayName,
        paymentIntentClientSecret: clientSecret,
        customerId: customerId,
        customerEphemeralKeySecret: ephemeralKey,
        style: ThemeMode.light,
      ),
    );

    try {
      await Stripe.instance.presentPaymentSheet();
      return paymentIntentId;
    } on StripeException catch (e) {
      if (e.error.code == FailureCode.Canceled) {
        return null;
      }
      rethrow;
    }
  }

  /// Calls `api/v1/paymenttransaction/updateStripePayment` after Stripe completion.
  Future<Map<String, dynamic>> updateStripePayment({
    required int paymentTransactionId,
    required String orderId,
    required String traceNumber,
  }) async {
    final res = await ApiClient.instance.post(
      ApiEndpoints.updateStripePayment,
      body: {
        'id': paymentTransactionId,
        'order_id': orderId,
        'trace_number': traceNumber,
      },
    );
    return Map<String, dynamic>.from(res as Map);
  }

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
