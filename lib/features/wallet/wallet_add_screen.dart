import 'package:flutter/material.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/services/payment_service.dart';
import '../../core/storage/app_preferences.dart';
import '../../core/widgets/circular_loader.dart';
import '../../core/widgets/common_widgets.dart';
import '../booking/booking_status_screen.dart';
import '../booking/payment_webview_screen.dart';

/// Exact port of Android `Fragment_Wallet_List_Add.java`.
class WalletAddScreen extends StatefulWidget {
  final void Function(String destination, {Map<String, dynamic>? args})
      onNavigateDestination;

  const WalletAddScreen({super.key, required this.onNavigateDestination});

  @override
  State<WalletAddScreen> createState() => _WalletAddScreenState();
}

class _WalletAddScreenState extends State<WalletAddScreen> {
  final _amountCtrl = TextEditingController();
  bool _forFamily = false;
  List<Map<String, dynamic>> _families = [];
  int _selectedFamilyPatientId = 0;

  List<Map<String, dynamic>> _wallets = [];
  int _selectedWalletId = 0;
  int _selectedCountryId = 1;
  int _paymentSelectionMethod = 1;

  @override
  void initState() {
    super.initState();
    _loadWallets(AppPreferences.instance.id);
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadWallets(int patientId) async {
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.walletList,
        body: {'patient_id': patientId},
      );
      if (!mounted) return;
      final list = res is List
          ? res.map((e) => Map<String, dynamic>.from(e as Map)).toList()
          : <Map<String, dynamic>>[];
      setState(() {
        _wallets = list;
        _selectedWalletId = 0;
      });
    } catch (_) {}
  }

  Future<void> _loadFamilies() async {
    try {
      final res = await ApiClient.instance.post(ApiEndpoints.familyList, body: {});
      if (!mounted) return;
      if (res is List) {
        setState(() {
          _families = res
              .map((e) => Map<String, dynamic>.from(e as Map))
              .where((f) =>
                  int.tryParse(f['approval_status']?.toString() ?? '0') == 1)
              .toList();
        });
      }
    } catch (_) {}
  }

  Future<void> _selectPaymentMethod() async {
    final s = AppStrings.of(context);
    await showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(s.get('lblSelectPaymentMethod'),
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            if (_selectedCountryId == 1)
              ListTile(
                title: Text(s.get('lblSantimPay')),
                trailing: _paymentSelectionMethod == 1
                    ? const Icon(Icons.check_circle, color: AppColors.green)
                    : null,
                onTap: () {
                  setState(() => _paymentSelectionMethod = 1);
                  Navigator.of(ctx).pop();
                },
              ),
            if (_selectedCountryId == 62 || _selectedCountryId == 63)
              ListTile(
                title: Text(s.get('lblStripe')),
                trailing: _paymentSelectionMethod == 3
                    ? const Icon(Icons.check_circle, color: AppColors.green)
                    : null,
                onTap: () {
                  setState(() => _paymentSelectionMethod = 3);
                  Navigator.of(ctx).pop();
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _payNow() async {
    final s = AppStrings.of(context);
    final amountText = _amountCtrl.text.trim();
    if (_selectedWalletId == 0 || amountText.isEmpty) return;

    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.walletTransactionsAdd,
        body: {'wallet_id': _selectedWalletId, 'amount': amountText},
      );
      if (!mounted) return;
      LoadingDialog.hide(context);

      if (res is Map &&
          int.tryParse(res['response_code']?.toString() ?? '0') == 200) {
        final obj = Map<String, dynamic>.from(res['obj'] as Map);
        final id = int.tryParse(obj['id']?.toString() ?? '0') ?? 0;
        final walletId =
            int.tryParse(obj['wallet_id']?.toString() ?? '0') ?? _selectedWalletId;
        final txAmount =
            int.tryParse(obj['amount']?.toString() ?? '0') ?? 0;

        final gateway = _selectedCountryId == 1
            ? (_paymentSelectionMethod == 1 ? 'Santim' : 'WeBirr')
            : 'Stripe';

        LoadingDialog.show(context, s.get('lblPleaseWait'));
        final genRes = await ApiClient.instance.post(
          ApiEndpoints.paymentTransactionGenerate,
          body: {
            'item_name': 'Wallet Top Up',
            'item_type': 7,
            'payment_gateway': gateway,
            'slot_booking_id': id,
            'slot_id': walletId,
          },
        );
        if (!mounted) return;
        LoadingDialog.hide(context);

        if (genRes is Map &&
            int.tryParse(genRes['response_code']?.toString() ?? '0') == 200) {
          final genObj = Map<String, dynamic>.from(genRes['obj'] as Map);
          final paymentTxId =
              int.tryParse(genObj['id']?.toString() ?? '0') ?? 0;
          final orderId = genObj['order_id']?.toString() ?? '';

          if (_paymentSelectionMethod == 1 || _paymentSelectionMethod == 2) {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder: (_) => PaymentWebViewScreen(
                  webIrrId: paymentTxId,
                  type: 7,
                  paymentSelectionMethod:
                      _paymentSelectionMethod == 1 ? 'Santim' : 'Telebirr',
                  onNavigateDestination: widget.onNavigateDestination,
                ),
              ),
            );
          } else if (_paymentSelectionMethod == 3) {
            final piId = await PaymentService.instance
                .presentStripePaymentSheet(amountDollars: txAmount);
            if (piId != null && mounted) {
              LoadingDialog.show(context, s.get('lblPleaseWait'));
              await PaymentService.instance.updateStripePayment(
                paymentTransactionId: paymentTxId,
                orderId: orderId,
                traceNumber: piId,
              );
              if (!mounted) return;
              LoadingDialog.hide(context);
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(
                  builder: (_) => BookingStatusScreen(
                    bookingBundle: {
                      'is_amount_0': true,
                      'callUpdate': true,
                      'order_id': orderId,
                      'status': 'success',
                      'type': 7,
                      'provider_name': ' ',
                    },
                    onNavigateDestination: widget.onNavigateDestination,
                  ),
                ),
              );
            }
          }
        }
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final showPay =
        _selectedWalletId != 0 && _amountCtrl.text.trim().isNotEmpty;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          EvmAppHeader(
            title: s.get('lblAddWalletAmount'),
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
                      Row(
                        children: [
                          Expanded(
                            child: RadioListTile<bool>(
                              value: false,
                              groupValue: _forFamily,
                              title: Text(s.get('lblMyWallet')),
                              onChanged: (_) {
                                setState(() => _forFamily = false);
                                _loadWallets(AppPreferences.instance.id);
                              },
                            ),
                          ),
                          Expanded(
                            child: RadioListTile<bool>(
                              value: true,
                              groupValue: _forFamily,
                              title: Text(s.get('lblFamilyMember')),
                              onChanged: (_) {
                                setState(() {
                                  _forFamily = true;
                                  _selectedFamilyPatientId = 0;
                                  _selectedWalletId = 0;
                                  _wallets = [];
                                });
                                _loadFamilies();
                              },
                            ),
                          ),
                        ],
                      ),
                      if (_forFamily) ...[
                        DropdownButtonFormField<int>(
                          value: _selectedFamilyPatientId,
                          isExpanded: true,
                          items: [
                            DropdownMenuItem(
                                value: 0,
                                child: Text(s.get('lblSelectFamilyMember'))),
                            ..._families.map((f) {
                              final pid = int.tryParse(
                                      f['patient_id']?.toString() ?? '0') ??
                                  0;
                              return DropdownMenuItem(
                                value: pid,
                                child: Text(
                                    '${f['patient'] ?? ''} (${f['patient_relation'] ?? ''})'),
                              );
                            }),
                          ],
                          onChanged: (v) {
                            setState(() {
                              _selectedFamilyPatientId = v ?? 0;
                              _selectedWalletId = 0;
                            });
                            if (_selectedFamilyPatientId != 0) {
                              _loadWallets(_selectedFamilyPatientId);
                            }
                          },
                        ),
                        const SizedBox(height: 12),
                      ],
                      DropdownButtonFormField<int>(
                        value: _wallets.any((w) =>
                                int.tryParse(w['id']?.toString() ?? '0') ==
                                _selectedWalletId)
                            ? _selectedWalletId
                            : 0,
                        isExpanded: true,
                        items: [
                          DropdownMenuItem(
                              value: 0, child: Text(s.get('lblSelectWallet'))),
                          ..._wallets.map((w) {
                            final id =
                                int.tryParse(w['id']?.toString() ?? '0') ?? 0;
                            final cid = int.tryParse(
                                    w['country_id']?.toString() ?? '1') ??
                                1;
                            final curr = cid == 1 ? s.get('lblETB') : 'USD';
                            return DropdownMenuItem(
                              value: id,
                              child: Text(
                                  '${w['country'] ?? ''} - $curr ${w['amount'] ?? 0}'),
                            );
                          }),
                        ],
                        onChanged: (v) {
                          setState(() {
                            _selectedWalletId = v ?? 0;
                            final w = _wallets.firstWhere(
                                (x) =>
                                    int.tryParse(x['id']?.toString() ?? '0') ==
                                    _selectedWalletId,
                                orElse: () => {});
                            _selectedCountryId = int.tryParse(
                                    w['country_id']?.toString() ?? '1') ??
                                1;
                            _paymentSelectionMethod =
                                _selectedCountryId == 1 ? 1 : 3;
                          });
                        },
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _amountCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: s.get('lblAmount'),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                      if (showPay) ...[
                        const SizedBox(height: 14),
                        ListTile(
                          title: Text(s.get('lblPayUsing')),
                          trailing: Text(
                            _paymentSelectionMethod == 1
                                ? s.get('lblSantimPay')
                                : s.get('lblStripe'),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: AppColors.darkBlue,
                            ),
                          ),
                          onTap: _selectPaymentMethod,
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.darkBlue,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          onPressed: _payNow,
                          child: Text(
                            '${_selectedCountryId == 1 ? s.get('lblETB') : 'USD'} ${_amountCtrl.text.trim()}  ${s.get('lblPayNow')}',
                          ),
                        ),
                      ],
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
