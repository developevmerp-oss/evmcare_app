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
  bool _obscure1 = true;
  bool _obscure2 = true;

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
    return Scaffold(
      backgroundColor: AppColors.white,
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  SizedBox(
                    height: 270,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          height: 180,
                          width: double.infinity,
                          padding: EdgeInsets.only(
                              top: MediaQuery.of(context).padding.top + 14),
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Color(0xFF064E89), Color(0xFF2196BD)],
                            ),
                            borderRadius: BorderRadius.only(
                              bottomLeft: Radius.circular(40),
                              bottomRight: Radius.circular(40),
                            ),
                          ),
                          child: Text(
                            s.get('lblRegistrationAllCaps'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontFamily: 'Montserrat',
                              fontWeight: FontWeight.bold,
                              fontSize: 20,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        Positioned(
                          top: 0,
                          left: 0,
                          child: Image.asset(
                            'assets/images/plus_1.png',
                            width: 175,
                            height: 175,
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) =>
                                const SizedBox.shrink(),
                          ),
                        ),
                        Positioned(
                          top: 82,
                          left: 28,
                          right: 28,
                          child: Container(
                            height: 150,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 24, vertical: 14),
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
                              ),
                            ),
                          ),
                        ),
                        const Positioned(
                          bottom: 0,
                          left: 0,
                          right: 0,
                          child: Text(
                            'Healing Virtually, Caring Globally',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 15,
                              color: AppColors.black,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          s.get('lblRegistrationAllCaps'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: AppColors.lblBlue,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _firstNameCtrl,
                                decoration: InputDecoration(
                                  hintText: s.get('lblFirstName'),
                                  filled: true,
                                  fillColor: const Color(0xFFF7F8FA),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: const BorderSide(
                                        color: AppColors.greyBorder),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: _lastNameCtrl,
                                decoration: InputDecoration(
                                  hintText: s.get('lblLastName'),
                                  filled: true,
                                  fillColor: const Color(0xFFF7F8FA),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: const BorderSide(
                                        color: AppColors.greyBorder),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            const SizedBox(
                              width: 50,
                              child: Text(
                                '+251',
                                textAlign: TextAlign.center,
                                style: TextStyle(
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
                                decoration: InputDecoration(
                                  counterText: '',
                                  hintText: s.get('lblMobile'),
                                  filled: true,
                                  fillColor: const Color(0xFFF7F8FA),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: const BorderSide(
                                        color: AppColors.greyBorder),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        if (!_otpSent)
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
                              onPressed: () =>
                                  _generateOtp(showDisclaimer: true),
                              child:
                                  Text(s.get('lblGenerateVerificationCode')),
                            ),
                          ),
                        if (_otpSent) ...[
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _passwordCtrl,
                                  obscureText: _obscure1,
                                  decoration: InputDecoration(
                                    hintText: s.get('Password'),
                                    filled: true,
                                    fillColor: const Color(0xFFF7F8FA),
                                    suffixIcon: IconButton(
                                      icon: Icon(_obscure1
                                          ? Icons.visibility_off
                                          : Icons.visibility),
                                      onPressed: () => setState(
                                          () => _obscure1 = !_obscure1),
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextField(
                                  controller: _retypeCtrl,
                                  obscureText: _obscure2,
                                  decoration: InputDecoration(
                                    hintText: s.get('lblReTypePassword'),
                                    filled: true,
                                    fillColor: const Color(0xFFF7F8FA),
                                    suffixIcon: IconButton(
                                      icon: Icon(_obscure2
                                          ? Icons.visibility_off
                                          : Icons.visibility),
                                      onPressed: () => setState(
                                          () => _obscure2 = !_obscure2),
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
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
                            decoration: InputDecoration(
                              counterText: '',
                              hintText: s.get('lblOtp'),
                              filled: true,
                              fillColor: const Color(0xFFF7F8FA),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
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
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '${s.get('lblAlreadyHaveAnAccount')} ',
                              style: const TextStyle(color: AppColors.greyDark),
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
