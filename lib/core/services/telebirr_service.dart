import 'dart:io';
import 'package:flutter/services.dart';

class TelebirrService {
  TelebirrService._();
  static final TelebirrService instance = TelebirrService._();

  static const MethodChannel _channel =
      MethodChannel('com.evmcare.patient/telebirr');

  Future<Map<String, dynamic>> startPayment({
    required String receiveCode,
    String appId = '1389986803404806',
    String shortCode = '514384',
  }) async {
    if (!Platform.isAndroid) {
      return {
        'code': -1,
        'error': 'Telebirr SDK is only supported on Android',
      };
    }
    final result = await _channel.invokeMapMethod<String, dynamic>(
      'startPayment',
      {
        'receiveCode': receiveCode,
        'appId': appId,
        'shortCode': shortCode,
      },
    );
    return result ?? {'code': -1, 'error': 'Unknown error'};
  }
}
