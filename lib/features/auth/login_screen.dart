import 'dart:async';
import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/services/notification_service.dart';
import '../../core/storage/app_preferences.dart';
import '../../core/widgets/circular_loader.dart';
import '../../core/widgets/common_widgets.dart';
import '../home/main_drawer_shell.dart';
import 'forget_password_screen.dart';
import 'registration_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _usernameCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _rememberPwd = true;
  bool _obscurePassword = true;
  bool _isPermissionDialogShowing = false;
  StreamSubscription<List<ConnectivityResult>>? _connSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkAndRequestPermissions();
      _checkConnectivity();
    });
    _connSub = Connectivity().onConnectivityChanged.listen((results) {
      if (results.every((r) => r == ConnectivityResult.none) && mounted) {
        showToast(context, AppStrings.of(context).get('lblNotConnectedToInternet'));
      }
    });
  }

  @override
  void dispose() {
    _connSub?.cancel();
    _usernameCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<bool> _checkConnectivity() async {
    final res = await Connectivity().checkConnectivity();
    final offline = res.every((r) => r == ConnectivityResult.none);
    if (offline && mounted) {
      showToast(context, AppStrings.of(context).get('lblNotConnectedToInternet'));
    }
    return !offline;
  }

  Future<void> _checkAndRequestPermissions() async {
    if (_isPermissionDialogShowing) return;
    final perms = <Permission>[
      Permission.camera,
      Permission.microphone,
      Permission.location,
      if (Platform.isAndroid) Permission.notification,
    ];
    final statuses = await perms.request();
    final permanentlyDenied =
        statuses.values.any((s) => s.isPermanentlyDenied);
    final denied = statuses.values.any((s) => s.isDenied);

    if (!mounted) return;
    if (permanentlyDenied) {
      _isPermissionDialogShowing = true;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: const Text('Permissions Required'),
          content: const Text(
            'Some permissions are permanently denied. Please open Settings and grant all required permissions.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                _isPermissionDialogShowing = false;
                Navigator.of(ctx).pop();
                showToast(
                  context,
                  AppStrings.of(context).get('lblAppCannotFunctionWithoutPermissions'),
                );
              },
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                _isPermissionDialogShowing = false;
                Navigator.of(ctx).pop();
                openAppSettings();
              },
              child: const Text('Open Settings'),
            ),
          ],
        ),
      );
    } else if (denied) {
      _isPermissionDialogShowing = true;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: const Text('Permissions Required'),
          content: const Text(
            'These permissions are necessary for the app to function properly. Please grant all permissions to continue.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                _isPermissionDialogShowing = false;
                Navigator.of(ctx).pop();
                showToast(
                  context,
                  AppStrings.of(context).get('lblAppCannotFunctionWithoutPermissions'),
                );
              },
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                _isPermissionDialogShowing = false;
                Navigator.of(ctx).pop();
                _checkAndRequestPermissions();
              },
              child: const Text('Try Again'),
            ),
          ],
        ),
      );
    }
  }

  Future<void> _onLogin() async {
    final s = AppStrings.of(context);
    final connected = await _checkConnectivity();
    if (!connected || !mounted) return;

    final username = _usernameCtrl.text.trim();
    final password = _passwordCtrl.text.trim();
    if (username.isEmpty) {
      showToast(context, s.get('lblPleaseEnterUsername'));
      return;
    }
    if (password.isEmpty) {
      showToast(context, s.get('lblPleaseEnterPassword'));
      return;
    }

    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      final fcmToken = await NotificationService.instance.getFcmToken();
      final res = await ApiClient.instance.post(
        ApiEndpoints.login,
        withAuth: false,
        body: {
          'Username': username,
          'Password': password,
          'android_token': fcmToken,
        },
      );
      if (!mounted) return;
      LoadingDialog.hide(context);

      if (res is Map<String, dynamic> && res.containsKey('token')) {
        final prefs = AppPreferences.instance;
        final token = res['token']?.toString() ?? '';
        final profile = Map<String, dynamic>.from(res['profile'] ?? {});

        if (_rememberPwd) {
          try {
            final dir = await getApplicationSupportDirectory();
            final file = File('${dir.path}/LoggedData.txt');
            await file.writeAsString('Username=$username:Password=$password');
          } catch (_) {}
          await prefs.setIsLogin('1');
          await prefs.setUsername(username);
          await prefs.setPassword(password);
        } else {
          await prefs.setIsLogin('0');
          await prefs.setUsername(username);
          await prefs.setPassword(password);
          if (mounted) {
            showToast(context, s.get('lblCouldntSaveLoginDetails'));
          }
        }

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
          if (!mounted) return;
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => const MainDrawerShell()),
          );
        }
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      final msg = e.jsonBody?['msg']?.toString() ?? e.message;
      showToast(context, msg);
    } catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Scaffold(
      backgroundColor: AppColors.white,
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  SizedBox(
                    height: 280,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          height: 185,
                          width: double.infinity,
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Color(0xFF064E89), Color(0xFF2196BD)],
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                            ),
                            borderRadius: BorderRadius.only(
                              bottomLeft: Radius.circular(40),
                              bottomRight: Radius.circular(40),
                            ),
                          ),
                        ),
                        Positioned(
                          top: 0,
                          left: 0,
                          child: Image.asset(
                            'assets/images/plus.png',
                            width: 185,
                            height: 185,
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) =>
                                const SizedBox.shrink(),
                          ),
                        ),
                        Positioned(
                          top: 78,
                          left: 28,
                          right: 28,
                          child: Container(
                            height: 162,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 24, vertical: 16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              boxShadow: const [
                                BoxShadow(
                                  color: Colors.black12,
                                  blurRadius: 10,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Center(
                              child: Image.asset(
                                'assets/images/evm_logo_new.png',
                                fit: BoxFit.contain,
                                errorBuilder: (_, __, ___) =>
                                    Image.asset(
                                  'assets/images/evmcare_logo.png',
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          bottom: 0,
                          left: 0,
                          right: 0,
                          child: const Text(
                            'Healing Virtually, Caring Globally',
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 16,
                              color: AppColors.black,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          s.get('lblWelcomeBack'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            color: AppColors.lblBlue,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            const SizedBox(
                              width: 52,
                              child: Text(
                                '+251',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: 'Montserrat',
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.red,
                                ),
                              ),
                            ),
                            Expanded(
                              child: TextField(
                                controller: _usernameCtrl,
                                keyboardType: TextInputType.phone,
                                maxLength: 9,
                                decoration: InputDecoration(
                                  counterText: '',
                                  hintText: s.get('lblMobile'),
                                  filled: true,
                                  fillColor: const Color(0xFFF7F8FA),
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 14),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(11),
                                    borderSide: const BorderSide(
                                        color: AppColors.greyBorder),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(11),
                                    borderSide: const BorderSide(
                                        color: AppColors.greyBorder),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          controller: _passwordCtrl,
                          obscureText: _obscurePassword,
                          decoration: InputDecoration(
                            hintText: s.get('Password'),
                            filled: true,
                            fillColor: const Color(0xFFF7F8FA),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 14),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_off
                                    : Icons.visibility,
                              ),
                              onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword),
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(11),
                              borderSide:
                                  const BorderSide(color: AppColors.greyBorder),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(11),
                              borderSide:
                                  const BorderSide(color: AppColors.greyBorder),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Container(
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF064E89), Color(0xFF2196BD)],
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            onPressed: _onLogin,
                            child: Text(
                              s.get('lblLogin'),
                              style: const TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Checkbox(
                              value: _rememberPwd,
                              activeColor: AppColors.blue,
                              onChanged: (v) =>
                                  setState(() => _rememberPwd = v ?? true),
                            ),
                            Expanded(
                              child: GestureDetector(
                                onTap: () => setState(
                                    () => _rememberPwd = !_rememberPwd),
                                child: Text(
                                  s.get('lblRemembermMe'),
                                  style: const TextStyle(
                                    fontFamily: 'Montserrat',
                                    fontSize: 13,
                                    color: AppColors.blue,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => const ForgetPassword1Screen(),
                                  ),
                                );
                              },
                              child: Text(
                                s.get('lblForgotPassword'),
                                style: const TextStyle(
                                  fontFamily: 'Montserrat',
                                  fontSize: 13,
                                  color: AppColors.red,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 22),
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF064E89), Color(0xFF2196BD)],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const RegistrationScreen(),
                    ),
                  );
                },
                child: Text(
                  s.get('lblNewPatientRegistration'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
