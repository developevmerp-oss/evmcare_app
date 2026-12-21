import 'package:flutter/foundation.dart';
import '../constants/api_endpoints.dart';
import '../network/api_client.dart';
import '../storage/app_preferences.dart';
import '../widgets/common_widgets.dart';

/// Keeps cached patient profile fields and profile picture synchronized
/// across devices without requiring an app restart.
class ProfileSyncService {
  ProfileSyncService._();
  static final ProfileSyncService instance = ProfileSyncService._();

  final ValueNotifier<int> version = ValueNotifier<int>(0);
  Map<String, dynamic>? latestProfile;

  Future<void>? _inFlight;
  DateTime? _lastSyncAt;

  /// Fetches the latest patient profile from the server and refreshes the
  /// profile picture cache if needed.
  Future<void> syncNow({bool forceImage = false}) {
    final existing = _inFlight;
    if (existing != null) return existing;

    final now = DateTime.now();
    if (!forceImage &&
        _lastSyncAt != null &&
        now.difference(_lastSyncAt!) < const Duration(seconds: 8)) {
      return Future.value();
    }

    final future = _performSync(forceImage: forceImage);
    _inFlight = future;
    future.whenComplete(() {
      if (identical(_inFlight, future)) {
        _inFlight = null;
      }
    });
    return future;
  }

  Future<void> _performSync({required bool forceImage}) async {
    final prefs = AppPreferences.instance;
    if (prefs.token.isEmpty) return;

    _lastSyncAt = DateTime.now();

    final imageFuture = AuthNetworkImage.refreshCache(
      ApiEndpoints.getPatientProfile,
      queryParams: const {'docType': 'ProfilePic'},
      force: forceImage,
    );

    try {
      final res = await ApiClient.instance.get(ApiEndpoints.getProfile);
      if (res is Map) {
        final p = Map<String, dynamic>.from(res);
        final changed = !mapEquals(latestProfile, p) ||
            prefs.firstName != (p['first_name']?.toString() ?? '') ||
            prefs.lastName != (p['last_name']?.toString() ?? '') ||
            prefs.email != (p['email']?.toString() ?? '') ||
            prefs.mobile != (p['mobile']?.toString() ?? '');

        latestProfile = p;

        final newId = int.tryParse(p['id']?.toString() ?? '');
        if (newId != null && newId > 0 && prefs.id != newId) {
          await prefs.setId(newId);
        }
        await prefs.setFirstName(p['first_name']?.toString() ?? '');
        await prefs.setLastName(p['last_name']?.toString() ?? '');
        await prefs.setMobile(p['mobile']?.toString() ?? '');
        await prefs.setEmail(p['email']?.toString() ?? '');

        final houseNo = p['house_no']?.toString() ?? '';
        final street = p['street']?.toString() ?? '';
        final city = p['city']?.toString() ?? '';
        final region = p['region']?.toString() ?? '';
        final pin = int.tryParse(p['pincode']?.toString() ?? '') ?? 0;
        final lang = p['preferred_language_code']?.toString() ?? '';

        if (houseNo != 'null') await prefs.setHouseNo(houseNo);
        if (street != 'null') await prefs.setStreet(street);
        if (city != 'null') await prefs.setCity(city);
        if (region != 'null') await prefs.setState(region);
        await prefs.setPinCode(pin);
        if (lang.isNotEmpty && lang != 'null') {
          await prefs.setPreferredLanguageCode(lang);
        }

        if (changed) {
          version.value++;
        }
      }
    } catch (_) {
      // Ignore transient network failures during background sync.
    }

    await imageFuture;
  }
}
