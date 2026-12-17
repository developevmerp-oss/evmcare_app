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
  late double _amount;
  late String _title;
  late String _validTill;

  double _walletAmount = 0;
  int _walletId = 0;
  int _countryId = 1;
  String _walletCountryName = '';
  bool _useWallet = false;
  double _finalPayable = 0;
  int _paymentSelectionMethod = 1;

  @override
  void initState() {
    super.initState();
    final b = widget.planBundle;
    _planId = int.tryParse(b['id']?.toString() ?? '0') ?? 0;
    _duration = int.tryParse(b['duration']?.toString() ?? '1') ?? 1;
    _amount = double.tryParse((b['amount'] ?? '0').toString()) ?? 0;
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
      final walletMap = res is Map
          ? (res['obj'] is Map
              ? Map<String, dynamic>.from(res['obj'] as Map)
              : Map<String, dynamic>.from(res))
          : null;
      if (walletMap != null) {
        setState(() {
          _walletAmount =
              double.tryParse(walletMap['amount']?.toString() ?? '0') ?? 0;
          _walletId = int.tryParse(walletMap['id']?.toString() ?? '0') ?? 0;
          final parsedCid =
              int.tryParse(walletMap['country_id']?.toString() ?? '1') ?? 1;
          _countryId = parsedCid <= 0 ? 1 : parsedCid;
          _walletCountryName = walletMap['country']?.toString() ?? '';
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
    await showEvmPaymentBottomSheet(
      context,
      showSantim: _countryId == 1,
      showStripe: _countryId == 62 || _countryId == 63 || _countryId == 64,
      selectedMethod: _paymentSelectionMethod,
      onSelect: (m) => setState(() => _paymentSelectionMethod = m),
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
            double.tryParse(obj['transaction_amount']?.toString() ?? '0') ?? 0;

        if (txAmount <= 0) {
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
                .presentStripePaymentSheet(amountDollars: txAmount.round());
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
        } else if (mounted) {
          final errMsg = (genRes is Map
                  ? (genRes['obj'] ?? genRes['message'])
                  : null)
              ?.toString();
          showToast(
              context,
              (errMsg != null && errMsg.isNotEmpty)
                  ? errMsg
                  : 'Unable to initiate payment');
        }
      } else if (mounted) {
        final errMsg =
            (res is Map ? (res['obj'] ?? res['message']) : null)?.toString();
        showToast(
            context,
            (errMsg != null && errMsg.isNotEmpty) ? errMsg : 'Booking failed');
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
    } catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.toString());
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
      body: Stack(
        children: [
          const EvmPlusRedWatermark(),
          Column(
            children: [
              EvmAppHeader(
                title: s.get('lblBookingOverview'),
                onBack: () => Navigator.of(context).pop(),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(14),
                  children: [
                    // 1. Gradient membership plan title card
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF064E89), Color(0xFF2196BD)],
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _title,
                        style: const TextStyle(
                          fontFamily: 'Montserrat',
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    // 2. Separate End Date bordered card
                    EvmCard(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Image.asset(
                                'assets/images/ic_timer_black.png',
                                width: 20,
                                height: 20,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                s.get('lblHealthcarePlanEndDate'),
                                style: const TextStyle(
                                  fontFamily: 'Montserrat',
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.lblBlue,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _validTill,
                            style: const TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.lblBlue,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    WalletSelectionCard(
                      countryLabel: walletLabel,
                      walletAmount: _walletAmount,
                      currency: curr,
                      useWallet: _useWallet,
                      onChanged: (v) {
                        setState(() {
                          _useWallet = v;
                          _recompute();
                        });
                      },
                    ),
                    const SizedBox(height: 10),
                    BillDetailsCard(
                      feeLabel: s.get('lblMembershipFee'),
                      feeAmount: _amount,
                      usedWalletAmount: usedWallet.toDouble(),
                      finalPayable: _finalPayable,
                      currency: curr,
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
              StickyPayBottomBar(
                paymentMethodLabel: payTypeLabel,
                onSelectPaymentMethod: _selectPaymentMethod,
                finalPayable: _finalPayable,
                currency: curr,
                onPayPressed: _payNow,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
