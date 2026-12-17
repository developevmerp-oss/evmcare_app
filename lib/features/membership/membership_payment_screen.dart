import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/services/payment_service.dart';
import '../../core/services/telebirr_service.dart';
import '../../core/storage/app_preferences.dart';
import '../../core/widgets/circular_loader.dart';
import '../../core/widgets/common_widgets.dart';
import '../booking/booking_status_screen.dart';
import '../booking/payment_webview_screen.dart';

/// Exact port of Android `Fragment_Membership_Payment.java`.
class MembershipPaymentScreen extends StatefulWidget {
  final Map<String, dynamic> planBundle;
  final void Function(String destination, {Map<String, dynamic>? args})
      onNavigateDestination;

  const MembershipPaymentScreen({
    super.key,
    required this.planBundle,
    required this.onNavigateDestination,
  });

  @override
  State<MembershipPaymentScreen> createState() =>
      _MembershipPaymentScreenState();
}

class _MembershipPaymentScreenState extends State<MembershipPaymentScreen> {
  late int _planId;
  late int _duration;
  late int _amount;
  late String _title;
  late String _validTill;

  int _walletAmount = 0;
  int _walletId = 0;
  int _countryId = 1;
  String _walletCountryName = '';
  bool _useWallet = false;
  int _finalPayable = 0;
  int _paymentSelectionMethod = 1;

  @override
  void initState() {
    super.initState();
    final b = widget.planBundle;
    _planId = int.tryParse(b['id']?.toString() ?? '0') ?? 0;
    _duration = int.tryParse(b['duration']?.toString() ?? '1') ?? 1;
    _amount = int.tryParse(
            (b['amount'] ?? '0').toString().replaceAll('.0', '')) ??
        0;
    _title = b['title']?.toString() ?? '';
    _finalPayable = _amount;

    final now = DateTime.now();
    final expiry = DateTime(now.year, now.month + _duration, now.day)
        .subtract(const Duration(days: 1));
    _validTill = DateFormat('MM/dd/yyyy').format(expiry);

    _loadWallet();
  }

  Future<void> _loadWallet() async {
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.walletDetail,
        body: {'patient_id': AppPreferences.instance.id},
      );
      if (!mounted) return;
      if (res is Map) {
        setState(() {
          _walletAmount = int.tryParse(res['amount']?.toString() ?? '0') ?? 0;
          _walletId = int.tryParse(res['id']?.toString() ?? '0') ?? 0;
          _countryId = int.tryParse(res['country_id']?.toString() ?? '1') ?? 1;
          _walletCountryName = res['country']?.toString() ?? '';
          _paymentSelectionMethod = _countryId == 1 ? 1 : 3;
          _recompute();
        });
      }
    } catch (_) {}
  }

  void _recompute() {
    _finalPayable =
        _useWallet ? (_amount - _walletAmount).clamp(0, _amount) : _amount;
  }

  Future<void> _selectPaymentMethod() async {
    if (_useWallet && _finalPayable == 0) return;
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
            Text(
              s.get('lblSelectPaymentMethod'),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            if (_countryId == 1)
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
            if (_countryId == 62 || _countryId == 63 || _countryId == 64)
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
    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.membershipBooking,
        body: {
          'membership_plan_id': _planId,
          if (_useWallet) 'wallet_id': _walletId,
        },
      );
      if (!mounted) return;
      LoadingDialog.hide(context);

      if (res is Map &&
          int.tryParse(res['response_code']?.toString() ?? '0') == 200) {
        final obj = Map<String, dynamic>.from(res['obj'] as Map);
        final bookingId = int.tryParse(obj['id']?.toString() ?? '0') ?? 0;
        final memPlanId =
            int.tryParse(obj['membership_plan_id']?.toString() ?? '0') ??
                _planId;
        final txAmount =
            int.tryParse(obj['transaction_amount']?.toString() ?? '0') ?? 0;

        if (txAmount == 0) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => BookingStatusScreen(
                bookingBundle: {
                  'is_amount_0': true,
                  'status': 'success',
                  'appointment_date': _validTill,
                  'type': 6,
                  'provider_name': _title,
                },
                onNavigateDestination: widget.onNavigateDestination,
              ),
            ),
          );
          return;
        }

        LoadingDialog.show(context, s.get('lblPleaseWait'));
        final gateway = _countryId == 1
            ? (_paymentSelectionMethod == 1 ? 'Santim' : 'WeBirr')
            : 'Stripe';
        final genRes = await ApiClient.instance.post(
          ApiEndpoints.paymentTransactionGenerate,
          body: {
            'item_type': 6,
            'item_name': 'Membership Plan',
            'payment_gateway': gateway,
            'slot_booking_id': bookingId,
            'slot_id': memPlanId,
          },
        );
        if (!mounted) return;
        LoadingDialog.hide(context);

        if (genRes is Map &&
            int.tryParse(genRes['response_code']?.toString() ?? '0') == 200) {
          final genObj = Map<String, dynamic>.from(genRes['obj'] as Map);
          final txId = int.tryParse(genObj['id']?.toString() ?? '0') ?? 0;
          final genOrderId = genObj['order_id']?.toString() ?? '';
          if (_paymentSelectionMethod == 1) {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder: (_) => PaymentWebViewScreen(
                  webIrrId: txId,
                  type: 6,
                  paymentSelectionMethod: 'Santim',
                  onNavigateDestination: widget.onNavigateDestination,
                ),
              ),
            );
          } else if (_paymentSelectionMethod == 2) {
            final tRes = await ApiClient.instance
                .post(ApiEndpoints.telebirrInitiate, body: {'id': txId});
            final code =
                (tRes is Map ? tRes['receive_code']?.toString() : null) ?? '';
            if (code.isNotEmpty) {
              await TelebirrService.instance.startPayment(receiveCode: code);
            }
          } else if (_paymentSelectionMethod == 3) {
            final piId = await PaymentService.instance
                .presentStripePaymentSheet(amountDollars: txAmount);
            if (piId != null && mounted) {
              LoadingDialog.show(context, s.get('lblPleaseWait'));
              await PaymentService.instance.updateStripePayment(
                paymentTransactionId: txId,
                orderId: genOrderId,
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
                      'order_id': genOrderId,
                      'status': 'success',
                      'appointment_date': _validTill,
                      'type': 6,
                      'provider_name': _title,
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
      final body = e.jsonBody;
      if (body != null &&
          int.tryParse(body['response_code']?.toString() ?? '0') == 201) {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            content: Text(body['obj']?.toString() ?? ''),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(s.get('lblOk')),
              ),
            ],
          ),
        );
      } else {
        showToast(context, e.message);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final curr = _countryId == 1 ? s.get('lblETB') : s.get('lblUSD');
    final usedWallet =
        _useWallet ? (_amount - _finalPayable).clamp(0, _amount) : 0;
    final payTypeLabel = (_useWallet && _finalPayable == 0)
        ? s.get('lblWallet')
        : (_paymentSelectionMethod == 1
            ? s.get('lblSantimPay')
            : s.get('lblStripe'));
    final walletLabel = _walletCountryName.isNotEmpty
        ? '$_walletCountryName ${s.get('lblWallet')}'
        : s.get('lblWallet');

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          EvmAppHeader(
            title: s.get('lblMembershipPlanListTitle'),
            onBack: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  color: Colors.white,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_title,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 17,
                                color: AppColors.primary)),
                        const SizedBox(height: 6),
                        Text('${s.get('lblValidTill')}: $_validTill'),
                        const SizedBox(height: 6),
                        Text('${s.get('lblAmount')}: $curr $_amount'),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  color: Colors.white,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          value: _useWallet,
                          onChanged: _walletAmount > 0
                              ? (v) => setState(() {
                                    _useWallet = v ?? false;
                                    _recompute();
                                  })
                              : null,
                          title: Text(walletLabel,
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text('$curr $_walletAmount'),
                        ),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(s.get('lblPayUsing')),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                payTypeLabel,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.darkBlue,
                                ),
                              ),
                              if (!(_useWallet && _finalPayable == 0))
                                const Icon(Icons.keyboard_arrow_up,
                                    color: AppColors.darkBlue),
                            ],
                          ),
                          onTap: _selectPaymentMethod,
                        ),
                        const Divider(),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(s.get('lblMembershipFee')),
                            Text('$curr $_amount'),
                          ],
                        ),
                        if (_useWallet) ...[
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(s.get('lblWalletAmount')),
                              Text('- $curr $usedWallet',
                                  style:
                                      const TextStyle(color: AppColors.green)),
                            ],
                          ),
                        ],
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(s.get('lblTotalPayable'),
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold)),
                            Text('$curr $_finalPayable',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                    color: AppColors.green)),
                          ],
                        ),
                      ],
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
                  onPressed: _payNow,
                  child: Text(_finalPayable == 0
                      ? s.get('lblBookNow')
                      : '$curr $_finalPayable  ${s.get('lblPayNow')}'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
