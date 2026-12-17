import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// Exact SharedPreferences storage mirroring Android `"EVM_Patient"` keys.
class AppPreferences {
  AppPreferences._();
  static final AppPreferences instance = AppPreferences._();

  late SharedPreferences _prefs;
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    _prefs = await SharedPreferences.getInstance();
    _initialized = true;
  }

  /// Reloads SharedPreferences from disk (needed after background isolate writes).
  Future<void> reload() async {
    if (!_initialized) {
      await init();
    } else {
      await _prefs.reload();
    }
  }

  // Auth & Profile
  String get token => _prefs.getString('token') ?? '';
  Future<void> setToken(String v) => _prefs.setString('token', v);

  int get id => _prefs.getInt('id') ?? 0;
  Future<void> setId(int v) => _prefs.setInt('id', v);

  String get firstName => _prefs.getString('first_name') ?? '';
  Future<void> setFirstName(String v) => _prefs.setString('first_name', v);

  String get lastName => _prefs.getString('last_name') ?? '';
  Future<void> setLastName(String v) => _prefs.setString('last_name', v);

  String get mobile => _prefs.getString('mobile') ?? '';
  Future<void> setMobile(String v) => _prefs.setString('mobile', v);

  String get email => _prefs.getString('email') ?? '';
  Future<void> setEmail(String v) => _prefs.setString('email', v);

  String get houseNo => _prefs.getString('houseNo') ?? '';
  Future<void> setHouseNo(String v) => _prefs.setString('houseNo', v);

  String get street => _prefs.getString('street') ?? '';
  Future<void> setStreet(String v) => _prefs.setString('street', v);

  String get city => _prefs.getString('city') ?? '';
  Future<void> setCity(String v) => _prefs.setString('city', v);

  String get state => _prefs.getString('state') ?? '';
  Future<void> setState(String v) => _prefs.setString('state', v);

  int get pinCode => _prefs.getInt('pinCode') ?? 0;
  Future<void> setPinCode(int v) => _prefs.setInt('pinCode', v);

  String get preferredLanguageCode =>
      _prefs.getString('preferred_language_code') ?? '';
  Future<void> setPreferredLanguageCode(String v) =>
      _prefs.setString('preferred_language_code', v);

  String get isLogin => _prefs.getString('isLogin') ?? '';
  Future<void> setIsLogin(String v) => _prefs.setString('isLogin', v);

  String get username => _prefs.getString('UserName') ?? '';
  Future<void> setUsername(String v) => _prefs.setString('UserName', v);

  String get password => _prefs.getString('Password') ?? '';
  Future<void> setPassword(String v) => _prefs.setString('Password', v);

  // Notification & Navigation Flags
  String get firebaseNotificationType =>
      _prefs.getString('FirebaseNotificationType') ?? '';
  Future<void> setFirebaseNotificationType(String v) =>
      _prefs.setString('FirebaseNotificationType', v);

  String get firebaseNotificationTitle =>
      _prefs.getString('FirebaseNotificationTitle') ?? '';
  Future<void> setFirebaseNotificationTitle(String v) =>
      _prefs.setString('FirebaseNotificationTitle', v);

  String get showFamilyBookings =>
      _prefs.getString('show_family_bookings') ?? '';
  Future<void> setShowFamilyBookings(String v) =>
      _prefs.setString('show_family_bookings', v);

  // Saved Filter Blobs
  Map<String, dynamic>? getJsonMap(String key) {
    final raw = _prefs.getString(key);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return null;
  }

  Future<void> setJsonMap(String key, Map<String, dynamic> map) =>
      _prefs.setString(key, jsonEncode(map));

  Future<void> remove(String key) => _prefs.remove(key);

  String getString(String key, [String def = '']) =>
      _prefs.getString(key) ?? def;
  Future<void> setString(String key, String v) => _prefs.setString(key, v);

  int getInt(String key, [int def = 0]) => _prefs.getInt(key) ?? def;
  Future<void> setInt(String key, int v) => _prefs.setInt(key, v);

  Future<void> clearAll() => _prefs.clear();
}
