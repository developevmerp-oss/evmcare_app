import 'package:flutter/material.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/widgets/circular_loader.dart';
import '../../core/widgets/common_widgets.dart';

class ForgetPassword1Screen extends StatefulWidget {
  const ForgetPassword1Screen({super.key});

  @override
  State<ForgetPassword1Screen> createState() => _ForgetPassword1ScreenState();
}

class _ForgetPassword1ScreenState extends State<ForgetPassword1Screen> {
  final _mobileCtrl = TextEditingController();

  @override
  void dispose() {
    _mobileCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendOtp() async {
    final s = AppStrings.of(context);
    final mobile = _mobileCtrl.text.trim();
    if (mobile.isEmpty) {
      showToast(context, s.get('lblPleaseEnterMobile'));
      return;
    }
    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.generateOtpForgetPassword,
        withAuth: false,
        body: {'mobile': mobile},
      );
      if (!mounted) return;
      LoadingDialog.hide(context);
      if (res is Map && res.containsKey('msg')) {
        showToast(context, res['msg'].toString());
      }
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => ForgetPassword2Screen(mobile: mobile),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.jsonBody?['msg']?.toString() ?? e.message);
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
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          EvmAppHeader(
            title: s.get('lblForgotPassword'),
            onBack: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Card(
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _mobileCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(
                          labelText: s.get('lblMobile'),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.darkBlue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        onPressed: _sendOtp,
                        child: Text(s.get('lblGenerateVerificationCode')),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: Text(s.get('lblLogin')),
                      ),
                    ],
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

class ForgetPassword2Screen extends StatefulWidget {
  final String mobile;
  const ForgetPassword2Screen({super.key, required this.mobile});

  @override
  State<ForgetPassword2Screen> createState() => _ForgetPassword2ScreenState();
}

class _ForgetPassword2ScreenState extends State<ForgetPassword2Screen> {
  final _otpCtrl = TextEditingController();
  final _newPassCtrl = TextEditingController();
  final _confirmPassCtrl = TextEditingController();
  bool _obscure1 = true;
  bool _obscure2 = true;

  static final RegExp _passwordRegex = RegExp(
    r'^(?=.*[0-9])(?=.*[a-z])(?=.*[A-Z])(?=.*[@#$%^&+=!*])(?=\S+$).{8,}$',
  );

  @override
  void dispose() {
    _otpCtrl.dispose();
    _newPassCtrl.dispose();
    _confirmPassCtrl.dispose();
    super.dispose();
  }

  Future<void> _resendOtp() async {
    final s = AppStrings.of(context);
    if (widget.mobile.isEmpty) {
      showToast(context, s.get('lblPleaseEnterMobile'));
      return;
    }
    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.generateOtpForgetPassword,
        withAuth: false,
        body: {'mobile': widget.mobile},
      );
      if (!mounted) return;
      LoadingDialog.hide(context);
      if (res is Map && res.containsKey('msg')) {
        showToast(context, res['msg'].toString());
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.jsonBody?['msg']?.toString() ?? e.message);
    }
  }

  Future<void> _resetPassword() async {
    final s = AppStrings.of(context);
    final otp = _otpCtrl.text.trim();
    final pass = _newPassCtrl.text.trim();
    final confirm = _confirmPassCtrl.text.trim();

    if (!_passwordRegex.hasMatch(pass)) {
      showToast(context, s.get('lblPasswordCriteriaDoesNotMatch'));
      return;
    }
    if (pass != confirm) {
      showToast(context, s.get('lblPasswordAndReTypePasswordDoesNotMatch'));
      return;
    }
    if (otp.isEmpty) {
      showToast(context, s.get('lblPleaseEnterOtp'));
      return;
    }

    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.forgetPassword,
        withAuth: false,
        body: {
          'mobile': widget.mobile,
          'otp': otp,
          'password': pass,
          'retypepassword': confirm,
        },
      );
      if (!mounted) return;
      LoadingDialog.hide(context);
      if (res is Map && res.containsKey('msg')) {
        showToast(context, res['msg'].toString());
      }
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.jsonBody?['msg']?.toString() ?? e.message);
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
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          EvmAppHeader(
            title: s.get('lblForgotPassword'),
            onBack: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Card(
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextFormField(
                        initialValue: widget.mobile,
                        enabled: false,
                        decoration: InputDecoration(
                          labelText: s.get('lblMobile'),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _otpCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: s.get('lblOtp'),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _newPassCtrl,
                        obscureText: _obscure1,
                        decoration: InputDecoration(
                          labelText: s.get('lblNewPassword'),
                          suffixIcon: IconButton(
                            icon: Icon(_obscure1
                                ? Icons.visibility_off
                                : Icons.visibility),
                            onPressed: () =>
                                setState(() => _obscure1 = !_obscure1),
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _confirmPassCtrl,
                        obscureText: _obscure2,
                        decoration: InputDecoration(
                          labelText: s.get('lblConfirmPassword'),
                          suffixIcon: IconButton(
                            icon: Icon(_obscure2
                                ? Icons.visibility_off
                                : Icons.visibility),
                            onPressed: () =>
                                setState(() => _obscure2 = !_obscure2),
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: _resendOtp,
                          child: Text(s.get('lblResendOtp')),
                        ),
                      ),
                      const SizedBox(height: 10),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.darkBlue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        onPressed: _resetPassword,
                        child: Text(s.get('lblSetPasswordAllCaps')),
                      ),
                    ],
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
