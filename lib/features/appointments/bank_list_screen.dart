import 'dart:convert';
import 'package:flutter/material.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/widgets/circular_loader.dart';
import '../../core/widgets/common_widgets.dart';
import 'add_bank_screen.dart';

/// Exact port of Android `Fragment_Bank_List.java`.
class BankListScreen extends StatefulWidget {
  final Map<String, dynamic>? refundBundle;
  final String? refundBundleHomeVisitPackage;

  const BankListScreen({
    super.key,
    this.refundBundle,
    this.refundBundleHomeVisitPackage,
  });

  @override
  State<BankListScreen> createState() => _BankListScreenState();
}

class _BankListScreenState extends State<BankListScreen> {
  List<Map<String, dynamic>> _banks = [];
  int _selectedBankId = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadBanks();
  }

  Future<void> _loadBanks() async {
    setState(() => _loading = true);
    try {
      final res = await ApiClient.instance.get(ApiEndpoints.bankList);
      if (!mounted) return;
      final list = res is List
          ? res.map((e) => Map<String, dynamic>.from(e as Map)).toList()
          : <Map<String, dynamic>>[];
      setState(() {
        _banks = list;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submitRefund() async {
    final s = AppStrings.of(context);
    if (_selectedBankId == 0) {
      showToast(context, s.get('lblSelectBankAccountByTapping'));
      return;
    }

    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      if (widget.refundBundleHomeVisitPackage != null) {
        final pkgObj = Map<String, dynamic>.from(
            jsonDecode(widget.refundBundleHomeVisitPackage!) as Map);
        pkgObj['patientbankdetailid'] = _selectedBankId;
        final res = await ApiClient.instance.post(
          ApiEndpoints.homeCareRefundBank,
          body: pkgObj,
        );
        if (!mounted) return;
        LoadingDialog.hide(context);
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            content: Text(res is Map
                ? (res['obj']?.toString() ?? res.toString())
                : res.toString()),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(s.get('lblOk')),
              ),
            ],
          ),
        );
        if (mounted) Navigator.of(context).pop(true);
      } else {
        final b = widget.refundBundle ?? {};
        final res = await ApiClient.instance.post(
          ApiEndpoints.updateBank,
          body: {
            'id': b['id'] ?? 0,
            'slot_id': b['slot_id'] ?? 0,
            'patientbankdetailid': _selectedBankId,
          },
        );
        if (!mounted) return;
        LoadingDialog.hide(context);
        final status = int.tryParse(b['status']?.toString() ?? '0') ?? 0;
        String msg;
        if (status == -3 || status == -4) {
          msg = s.get('lblBankDetailsSubmittedRefundCancelled');
        } else if (status == -6 || status == -2) {
          msg = s.get('lblBankDetailsSubmittedRefundMissed');
        } else {
          msg = res.toString();
        }
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            content: Text(msg),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(s.get('lblOk')),
              ),
            ],
          ),
        );
        if (mounted) Navigator.of(context).pop(true);
      }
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
      body: Stack(
        children: [
          const EvmPlusRedWatermark(),
          Column(
            children: [
              EvmAppHeader(
                title: s.get('lblSelectBankAccount'),
                onBack: () => Navigator.of(context).pop(false),
              ),
              Expanded(
                child: _loading
                    ? const EvmShimmerList(count: 5, height: 80)
                    : _banks.isEmpty
                        ? Center(child: Text(s.get('lblNoDataFound')))
                        : ListView.builder(
                            padding: const EdgeInsets.all(12),
                            itemCount: _banks.length,
                            itemBuilder: (_, i) {
                              final b = _banks[i];
                              final id =
                                  int.tryParse(b['id']?.toString() ?? '0') ?? 0;
                              final selected = _selectedBankId == id;
                              return InkWell(
                                onTap: () {
                                  setState(() {
                                    _selectedBankId = selected ? 0 : id;
                                  });
                                },
                                borderRadius: BorderRadius.circular(17),
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? const Color(0xFFBDE5FE)
                                        : Colors.white,
                                    borderRadius: BorderRadius.circular(17),
                                    border: Border.all(
                                      color: selected
                                          ? AppColors.blue
                                          : AppColors.cardStroke,
                                      width: selected ? 1.5 : 1,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        b['bank_name']?.toString() ?? '',
                                        style: const TextStyle(
                                          fontFamily: 'Montserrat',
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                          color: AppColors.blue,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Row(
                                        children: [
                                          Text(
                                            '${s.get('lblAccountNo')} : ',
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.lightBlue,
                                            ),
                                          ),
                                          Expanded(
                                            child: Text(
                                              '${b['account_number'] ?? ''}',
                                              style: const TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                                color: AppColors.black,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: _selectedBankId != 0
                      ? EvmGradientButton(
                          text: s.get('feedback_submit'),
                          borderRadius: 14,
                          trailing: const Icon(Icons.arrow_forward,
                              color: Colors.white, size: 18),
                          onPressed: _submitRefund,
                        )
                      : EvmGradientButton(
                          text: s.get('lblAddNewAccount'),
                          borderRadius: 14,
                          trailing: const Icon(Icons.arrow_forward,
                              color: Colors.white, size: 18),
                          onPressed: () async {
                            final added = await Navigator.of(context).push<bool>(
                              MaterialPageRoute(
                                builder: (_) => const AddBankScreen(),
                              ),
                            );
                            if (added == true) _loadBanks();
                          },
                        ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
