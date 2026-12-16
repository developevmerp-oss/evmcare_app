import 'package:flutter/material.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/widgets/circular_loader.dart';
import '../../core/widgets/common_widgets.dart';

/// Exact port of Android `Fragment_Add_Bank.java`.
class AddBankScreen extends StatefulWidget {
  const AddBankScreen({super.key});

  @override
  State<AddBankScreen> createState() => _AddBankScreenState();
}

class _AddBankScreenState extends State<AddBankScreen> {
  final _fullNameCtrl = TextEditingController();
  final _accNoCtrl = TextEditingController();
  final _branchNameCtrl = TextEditingController();
  final _mobileCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();

  int _selectedOptionIdx = 0;

  @override
  void dispose() {
    _fullNameCtrl.dispose();
    _accNoCtrl.dispose();
    _branchNameCtrl.dispose();
    _mobileCtrl.dispose();
    _cityCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final s = AppStrings.of(context);
    final options = [
      s.get('lblSelectOption'),
      s.get('lblTelebirr'),
      s.get('lblMpesa'),
      s.get('lblCbeBirr'),
      s.get('lblCommercialBankOfEthiopia'),
    ];
    final bankName = options[_selectedOptionIdx];
    final isCbe = _selectedOptionIdx == 4;

    if (_fullNameCtrl.text.trim().isEmpty ||
        _selectedOptionIdx == 0 ||
        _mobileCtrl.text.trim().isEmpty ||
        (isCbe &&
            (_accNoCtrl.text.trim().isEmpty ||
                _branchNameCtrl.text.trim().isEmpty ||
                _cityCtrl.text.trim().isEmpty))) {
      showToast(context, s.get('lblPleaseFillAllTheFields'));
      return;
    }

    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      await ApiClient.instance.post(
        ApiEndpoints.bankDetailsSave,
        body: {
          'beneficiary_name': _fullNameCtrl.text.trim(),
          'account_number': _accNoCtrl.text.trim(),
          'bank_name': bankName,
          'branch_name': _branchNameCtrl.text.trim(),
          'mobile': _mobileCtrl.text.trim(),
          'address_city': _cityCtrl.text.trim(),
        },
      );
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, s.get('lblAccountAddedSuccessfully'));
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final options = [
      s.get('lblSelectOption'),
      s.get('lblTelebirr'),
      s.get('lblMpesa'),
      s.get('lblCbeBirr'),
      s.get('lblCommercialBankOfEthiopia'),
    ];
    final isCbe = _selectedOptionIdx == 4;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          EvmAppHeader(
            title: s.get('lblAddNewAccount'),
            onBack: () => Navigator.of(context).pop(false),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Card(
                color: Colors.white,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DropdownButtonFormField<int>(
                        value: _selectedOptionIdx,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: s.get('lblSelectBank'),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                        items: List.generate(
                          options.length,
                          (i) => DropdownMenuItem(
                            value: i,
                            child: Text(options[i]),
                          ),
                        ),
                        onChanged: (v) =>
                            setState(() => _selectedOptionIdx = v ?? 0),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _fullNameCtrl,
                        decoration: InputDecoration(
                          labelText: s.get('lblEnterFullName'),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _mobileCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(
                          labelText: s.get('lblMobile'),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                      if (isCbe) ...[
                        const SizedBox(height: 12),
                        TextField(
                          controller: _accNoCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: s.get('lblAccountNo'),
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _branchNameCtrl,
                          decoration: InputDecoration(
                            labelText: s.get('lblEnterBranchName'),
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _cityCtrl,
                          decoration: InputDecoration(
                            labelText: s.get('lblCity'),
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.darkBlue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        onPressed: _submit,
                        child: Text(s.get('lblAddAccount')),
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
