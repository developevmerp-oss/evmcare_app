import 'package:flutter/material.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/widgets/circular_loader.dart';
import '../../core/widgets/common_widgets.dart';

class RegistrationScreen extends StatefulWidget {
  const RegistrationScreen({super.key});

  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  final _firstNameCtrl = TextEditingController();
  final _lastNameCtrl = TextEditingController();
  final _mobileCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _retypeCtrl = TextEditingController();

  bool _otpSent = false;

  static final RegExp _passwordRegex = RegExp(
    r'^(?=.*[0-9])(?=.*[a-z])(?=.*[A-Z])(?=.*[@#$%^&+=!*])(?=\S+$).{8,}$',
  );

  @override
  void dispose() {
    _firstNameCtrl.dispose();
    _lastNameCtrl.dispose();
    _mobileCtrl.dispose();
    _otpCtrl.dispose();
    _passwordCtrl.dispose();
    _retypeCtrl.dispose();
    super.dispose();
  }

  Future<void> _generateOtp({bool showDisclaimer = false}) async {
    final s = AppStrings.of(context);
    if (showDisclaimer) {
      final agreed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(s.get('lblDisclaimer')),
          content: SingleChildScrollView(
            child: Text(
              s.get('lblDisclaimerText'),
              style: const TextStyle(fontSize: 13),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(s.get('lblIDisAgree')),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.darkBlue,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(s.get('lblIAgree')),
            ),
          ],
        ),
      );
      if (agreed != true || !mounted) return;
    }

    final fn = _firstNameCtrl.text.trim();
    final ln = _lastNameCtrl.text.trim();
    final mob = _mobileCtrl.text.trim();

    if (fn.isEmpty) {
      showToast(context, s.get('lblPleaseEnterFirstName'));
      return;
    }
    if (ln.isEmpty) {
      showToast(context, s.get('lblPleaseEnterLastName'));
      return;
    }
    if (mob.isEmpty) {
      showToast(context, s.get('lblPleaseEnterMobile'));
      return;
    }

    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      await ApiClient.instance.post(
        ApiEndpoints.generateOtp,
        withAuth: false,
        body: {
          'first_name': fn,
          'last_name': ln,
          'mobile': mob,
        },
      );
      if (!mounted) return;
      LoadingDialog.hide(context);
      setState(() => _otpSent = true);
      showToast(context, s.get('lblOtpSendToYourMobleNumber'));
    } on ApiException catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.rawBody.isNotEmpty ? e.rawBody : e.message);
    } catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.toString());
    }
  }

  Future<void> _register() async {
    final s = AppStrings.of(context);
    final fn = _firstNameCtrl.text.trim();
    final ln = _lastNameCtrl.text.trim();
    final mob = _mobileCtrl.text.trim();
    final otp = _otpCtrl.text.trim();
    final pass = _passwordCtrl.text.trim();
    final retype = _retypeCtrl.text.trim();

    if (!_passwordRegex.hasMatch(pass)) {
      showToast(context, s.get('lblPasswordCriteriaDoesNotMatch'));
      return;
    }
    if (pass != retype) {
      showToast(context, s.get('lblPasswordAndReTypePasswordDoesNotMatch'));
      return;
    }
    if (otp.isEmpty) {
      showToast(context, s.get('lblPleaseEnterOtp'));
      return;
    }

    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      await ApiClient.instance.post(
        ApiEndpoints.registration,
        withAuth: false,
        body: {
          'first_name': fn,
          'last_name': ln,
          'mobile': mob,
          'password': pass,
          'otp': otp,
        },
      );
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, s.get('lblYouHaveRegisteredSuccessfully'));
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
    final topInset = MediaQuery.viewPaddingOf(context).top;
    final screenW = MediaQuery.sizeOf(context).width;
    final isSmall = screenW < 360;
    final hPad = isSmall ? 18.0 : 24.0;
    final cardInsetH = isSmall ? 20.0 : 28.0;

    return Scaffold(
      backgroundColor: AppColors.white,
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  SizedBox(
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
                                errorBuilder: (_, __, ___) =>
                                    const SizedBox.shrink(),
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
                            padding: const EdgeInsets.symmetric(
                                horizontal: 24, vertical: 16),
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
                  ),
                  SizedBox(height: isSmall ? 18 : 22),
                  Padding(
                    padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          s.get('lblRegistrationAllCaps'),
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
                            Expanded(
                              child: TextField(
                                controller: _firstNameCtrl,
                                decoration: evmRoundedInputDecoration(
                                  hint: s.get('lblFirstName'),
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 14),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: _lastNameCtrl,
                                decoration: evmRoundedInputDecoration(
                                  hint: s.get('lblLastName'),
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
                        const SizedBox(height: 18),
                        if (!_otpSent)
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
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              onPressed: () =>
                                  _generateOtp(showDisclaimer: true),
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
                        if (_otpSent) ...[
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _passwordCtrl,
                                  decoration: evmRoundedInputDecoration(
                                    hint: s.get('Password'),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextField(
                                  controller: _retypeCtrl,
                                  decoration: evmRoundedInputDecoration(
                                    hint: s.get('lblReTypePassword'),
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
                              hint: s.get('lblOtp'),
                            ).copyWith(counterText: ''),
                          ),
                          const SizedBox(height: 6),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: () =>
                                  _generateOtp(showDisclaimer: false),
                              child: Text(
                                s.get('lblResendOtp'),
                                style: const TextStyle(color: AppColors.red),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF064E89), Color(0xFF2196BD)],
                              ),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                shadowColor: Colors.transparent,
                                foregroundColor: Colors.white,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                              ),
                              onPressed: _register,
                              child: Text(s.get('lblSignUpAllCaps')),
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        SafeArea(
                          top: false,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  '${s.get('lblAlreadyHaveAnAccount')} ',
                                  style: const TextStyle(color: AppColors.blue),
                                ),
                                InkWell(
                                  onTap: () => Navigator.of(context).pop(),
                                  child: Text(
                                    s.get('lblSignIn'),
                                    style: const TextStyle(
                                      color: AppColors.blue,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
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
        ],
      ),
    );
  }
}
