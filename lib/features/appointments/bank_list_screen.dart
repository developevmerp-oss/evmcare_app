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
  final _searchCtrl = TextEditingController();
  List<Map<String, dynamic>> _banks = [];
  int _selectedBankId = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadBanks();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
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
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = q.isEmpty
        ? _banks
        : _banks
            .where((b) =>
                (b['bank_name']?.toString() ?? '').toLowerCase().contains(q))
            .toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          EvmAppHeader(
            title: s.get('lblSelectBank'),
            onBack: () => Navigator.of(context).pop(false),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: s.get('lblSearch'),
                prefixIcon: const Icon(Icons.search),
                isDense: true,
                fillColor: Colors.white,
                filled: true,
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          Expanded(
            child: _loading
                ? const EvmShimmerList(count: 5, height: 80)
                : filtered.isEmpty
                    ? Center(child: Text(s.get('lblRecordNotFound')))
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        itemCount: filtered.length,
                        itemBuilder: (_, i) {
                          final b = filtered[i];
                          final id =
                              int.tryParse(b['id']?.toString() ?? '0') ?? 0;
                          final selected = _selectedBankId == id;
                          return Card(
                            color: selected
                                ? AppColors.blueLightStroke
                                : Colors.white,
                            child: ListTile(
                              title: Text(
                                b['bank_name']?.toString() ?? '',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold),
                              ),
                              subtitle:
                                  Text(b['account_number']?.toString() ?? ''),
                              trailing: selected
                                  ? const Icon(Icons.check_circle,
                                      color: AppColors.darkBlue)
                                  : null,
                              onTap: () {
                                setState(() {
                                  _selectedBankId = selected ? 0 : id;
                                });
                              },
                            ),
                          );
                        },
                      ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: SizedBox(
              width: double.infinity,
              child: _selectedBankId != 0
                  ? ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.darkBlue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: _submitRefund,
                      child: Text(s.get('feedback_submit')),
                    )
                  : OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.darkBlue,
                        side: const BorderSide(color: AppColors.darkBlue),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      icon: const Icon(Icons.add),
                      label: Text(s.get('lblAddNewAccount')),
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
    );
  }
}
