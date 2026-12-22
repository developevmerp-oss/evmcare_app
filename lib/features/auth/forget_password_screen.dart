import 'package:flutter/material.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/widgets/circular_loader.dart';
import '../../core/widgets/common_widgets.dart';

Widget _buildForgetHeader(BuildContext context) {
  final topInset = MediaQuery.viewPaddingOf(context).top;
  final screenW = MediaQuery.sizeOf(context).width;
  final isSmall = screenW < 360;
  final cardInsetH = isSmall ? 20.0 : 28.0;

  return SizedBox(
    height: topInset + (isSmall ? 232 : 250),
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          height: topInset + (isSmall ? 135 : 145),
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
          top: topInset,
          left: 0,
          child: IgnorePointer(
            child: Opacity(
              opacity: 0.28,
              child: Image.asset(
                'assets/images/plus.png',
                width: 160,
                height: 160,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
          ),
        ),
        Positioned(
          top: topInset + (isSmall ? 46 : 52),
          left: cardInsetH,
          right: cardInsetH,
          child: Container(
            height: isSmall ? 148 : 162,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x08064E89),
                  blurRadius: 5,
                  offset: Offset(0, 1),
                ),
              ],
            ),
            child: Center(
              child: Image.asset(
                'assets/images/evm_logo_new.png',
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => Image.asset(
                  'assets/images/evmcare_logo.png',
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
        ),
        Positioned(
          bottom: 0,
          left: 16,
          right: 16,
          child: Text(
            'Healing Virtually, Caring Globally',
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontSize: isSmall ? 14.5 : 16,
              color: AppColors.black,
            ),
          ),
        ),
      ],
    ),
  );
}

Widget _buildGoToLoginFooter(BuildContext context, AppStrings s) {
  final isSmall = MediaQuery.sizeOf(context).width < 360;
  final barW = isSmall ? 48.0 : 80.0;
  return SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.only(bottom: 20, top: 8),
      child: InkWell(
        onTap: () => Navigator.of(context).pop(),
        child: Row(
          children: [
            Container(width: barW, height: 7.5, color: AppColors.blue),
            Expanded(
              child: Text(
                s.get('lblGoToLogin'),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Montserrat',
                  fontSize: isSmall ? 14.5 : 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.blue,
                ),
              ),
            ),
            Container(width: barW, height: 7.5, color: AppColors.blue),
          ],
        ),
      ),
    ),
  );
}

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
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => ForgetPassword2Screen(mobile: mobile),
          ),
        );
      }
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
    final isSmall = MediaQuery.sizeOf(context).width < 360;
    final hPad = isSmall ? 18.0 : 24.0;
    return Scaffold(
      backgroundColor: AppColors.white,
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  _buildForgetHeader(context),
                  SizedBox(height: isSmall ? 18 : 22),
                  Padding(
                    padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          s.get('lblForgetPasswordAllCaps'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: isSmall ? 24 : 28,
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
                                  color: AppColors.red,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            Expanded(
                              child: TextField(
                                controller: _mobileCtrl,
                                keyboardType: TextInputType.phone,
                                maxLength: 9,
                                decoration: evmRoundedInputDecoration(
                                  hint: s.get('lblMobile'),
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 14),
                                ).copyWith(counterText: ''),
                              ),
                            ),
                          ],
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
                            onPressed: _sendOtp,
                            child: Text(
                              s.get('lblGenerateVerificationCode'),
                              style: const TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          _buildGoToLoginFooter(context, s),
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
    } catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.toString());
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
        Navigator.of(context).pop();
      }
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
    final isSmall = MediaQuery.sizeOf(context).width < 360;
    final hPad = isSmall ? 18.0 : 24.0;
    return Scaffold(
      backgroundColor: AppColors.white,
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  _buildForgetHeader(context),
                  SizedBox(height: isSmall ? 18 : 22),
                  Padding(
                    padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          s.get('lblForgetPasswordAllCaps'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: isSmall ? 24 : 28,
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
                                  color: AppColors.red,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            Expanded(
                              child: TextFormField(
                                initialValue: widget.mobile,
                                enabled: false,
                                decoration: evmRoundedInputDecoration(
                                  hint: s.get('lblMobile'),
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 14),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _newPassCtrl,
                                decoration: evmRoundedInputDecoration(
                                  hint: s.get('Password'),
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 14),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: _confirmPassCtrl,
                                decoration: evmRoundedInputDecoration(
                                  hint: s.get('lblReTypePassword'),
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 14),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('* ',
                                style: TextStyle(
                                    color: AppColors.red,
                                    fontWeight: FontWeight.bold)),
                            Expanded(
                              child: Text(
                                s.get('lblPasswordCriteria'),
                                style: const TextStyle(
                                    fontSize: 11, color: AppColors.greyDark),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _otpCtrl,
                          keyboardType: TextInputType.number,
                          maxLength: 6,
                          decoration: evmRoundedInputDecoration(
                            hint: s.get('lblVerificationCode'),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 14),
                          ).copyWith(counterText: ''),
                        ),
                        const SizedBox(height: 6),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: _resendOtp,
                            child: Text(
                              s.get('lblResendVerificationCode'),
                              style: const TextStyle(color: AppColors.red),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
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
                            onPressed: _resetPassword,
                            child: Text(
                              s.get('lblSetPasswordAllCaps'),
                              style: const TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          _buildGoToLoginFooter(context, s),
        ],
      ),
    );
  }
}
