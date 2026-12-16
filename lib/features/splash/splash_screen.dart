import 'dart:async';
import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:provider/provider.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/services/notification_service.dart';
import '../../core/storage/app_preferences.dart';
import '../../core/widgets/common_widgets.dart';
import '../auth/login_screen.dart';
import '../home/main_drawer_shell.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  StreamSubscription<List<ConnectivityResult>>? _connSub;

  @override
  void initState() {
    super.initState();
    _initFlow();
    _connSub = Connectivity().onConnectivityChanged.listen((results) {
      if (results.every((r) => r == ConnectivityResult.none) && mounted) {
        showNoInternetDialog(context, onRetry: _proceedAfterUpdateCheck);
      }
    });
  }

  @override
  void dispose() {
    _connSub?.cancel();
    super.dispose();
  }

  Future<void> _initFlow() async {
    await _checkForAppUpdate();
  }

  Future<void> _checkForAppUpdate() async {
    if (Platform.isAndroid) {
      try {
        final info = await InAppUpdate.checkForUpdate();
        if (info.updateAvailability == UpdateAvailability.updateAvailable &&
            info.immediateUpdateAllowed) {
          await InAppUpdate.performImmediateUpdate();
        }
      } catch (_) {
        // Not installed from Play Store or update unavailable; proceed normally
      }
    }
    await _proceedAfterUpdateCheck();
  }

  Future<void> _proceedAfterUpdateCheck() async {
    await Future<void>.delayed(const Duration(milliseconds: 50));
    if (!mounted) return;

    final prefs = AppPreferences.instance;
    if (prefs.isLogin == '1') {
      final username = prefs.username;
      final password = prefs.password;
      final fcmToken = await NotificationService.instance.getFcmToken();
      try {
        final res = await ApiClient.instance.post(
          ApiEndpoints.login,
          withAuth: false,
          body: {
            'Username': username,
            'Password': password,
            'android_token': fcmToken,
          },
        );
        if (res is Map<String, dynamic> && res.containsKey('token')) {
          final token = res['token']?.toString() ?? '';
          final profile = Map<String, dynamic>.from(res['profile'] ?? {});
          await prefs.setToken(token);
          await prefs.setId(int.tryParse(profile['id']?.toString() ?? '0') ?? 0);
          await prefs.setFirstName(profile['first_name']?.toString() ?? '');
          await prefs.setLastName(profile['last_name']?.toString() ?? '');
          await prefs.setMobile(profile['mobile']?.toString() ?? '');
          await prefs.setEmail(profile['email']?.toString() ?? '');
          await prefs.setHouseNo(profile['house_no']?.toString() ?? '');
          await prefs.setStreet(profile['street']?.toString() ?? '');
          await prefs.setCity(profile['city']?.toString() ?? '');
          await prefs.setState(profile['region']?.toString() ?? '');
          await prefs.setPinCode(
            int.tryParse(profile['pincode']?.toString() ?? '0') ?? 0,
          );
          final langCode =
              profile['preferred_language_code']?.toString() ?? 'en';
          await prefs.setPreferredLanguageCode(langCode);
          if (mounted) {
            await context.read<LocaleProvider>().setLanguage(langCode);
            _goToHome();
          }
          return;
        }
      } catch (_) {
        if (mounted) _goToLogin();
        return;
      }
    }
    if (mounted) _goToLogin();
  }

  void _goToHome() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const MainDrawerShell()),
    );
  }

  void _goToLogin() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset(
                'assets/images/evm_logo_new.png',
                width: 220,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Icon(
                  Icons.local_hospital,
                  size: 96,
                  color: AppColors.darkBlue,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Healing Virtually, Caring Globally',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Montserrat',
                  fontSize: 18,
                  color: AppColors.black,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
