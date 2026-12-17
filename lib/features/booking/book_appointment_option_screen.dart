import 'package:flutter/material.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/services/payment_service.dart';
import '../../core/services/telebirr_service.dart';
import '../../core/storage/app_preferences.dart';
import '../../core/utils/date_time_utils.dart';
import '../../core/widgets/circular_loader.dart';
import '../../core/widgets/common_widgets.dart';
import 'booking_status_screen.dart';
import 'payment_webview_screen.dart';

/// Exact port of Android `Fragment_Book_Appointment_Option_Page.java`.
class BookAppointmentOptionScreen extends StatefulWidget {
  final Map<String, dynamic> detailsBundle;
  final void Function(String destination, {Map<String, dynamic>? args})
      onNavigateDestination;

  const BookAppointmentOptionScreen({
    super.key,
    required this.detailsBundle,
    required this.onNavigateDestination,
  });

  @override
  State<BookAppointmentOptionScreen> createState() =>
      _BookAppointmentOptionScreenState();
}

class _BookAppointmentOptionScreenState
    extends State<BookAppointmentOptionScreen> {
  late int _slotId;
  late int _type;
  late int _providerTypeId;
  late int _countryId;
  late int _nationalityId;
  late int _videoInPersonType;
  late double _fee;
  late int _fromAppointmentId;
  late int _isFollowUpBooking;

  double _walletAmount = 0;
  int _walletId = 0;
  String _walletCountryName = '';
  bool _useWallet = false;
  double _finalPayableAmount = 0;
  int _paymentSelectionMethod = 1;

  bool _forFamily = false;
  List<Map<String, dynamic>> _families = [];
  int _selectedFamilyPatientId = 0;

  List<Map<String, dynamic>> _reasons = [];
  int _selectedReasonId = 0;
  String _selectedReasonText = '';

  @override
  void initState() {
    super.initState();
    final b = widget.detailsBundle;
    _slotId = int.tryParse(
            (b['selected_slot_id'] ?? b['id'])?.toString() ?? '0') ??
        0;
    _type = int.tryParse(b['type']?.toString() ?? '1') ?? 1;
    _providerTypeId =
        int.tryParse(b['provider_type_id']?.toString() ?? '$_type') ?? _type;
    _countryId = int.tryParse(
            (b['countryId'] ?? b['country_id'])?.toString() ?? '1') ??
        1;
    _nationalityId = int.tryParse(
            (b['nationalityId'] ?? b['nationality_id'])?.toString() ?? '1') ??
        1;
    _videoInPersonType =
        int.tryParse(b['videoInPersonType']?.toString() ?? '1') ?? 1;
    _fee = double.tryParse(
            (b['consulting_fees'] ?? b['fees'] ?? '0').toString()) ??
        0;
    _fromAppointmentId =
        int.tryParse(b['from_appointment_id']?.toString() ?? '0') ?? 0;
    _isFollowUpBooking = _fromAppointmentId != 0 ? 1 : 0;

    _finalPayableAmount = _fee;
    _paymentSelectionMethod = _countryId == 1 ? 1 : 3;

    _loadInitialData();
  }

  String _formatMoney(double value) {
    if (value == value.floorToDouble()) {
      return value.toInt().toString();
    }
    return value.toStringAsFixed(2);
  }

  String _providerPrefix(int pType) {
    if (pType == 2) return 'P.A. ';
    if (pType == 3) return 'N.P. ';
    return 'Dr. ';
  }

  Future<void> _loadInitialData() async {
    await Future.wait([
      _loadWallet(),
      _loadReasons(),
    ]);
  }

  Future<void> _loadWallet() async {
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.walletDetail,
        body: {
          'country_id': _countryId,
          'patient_id': AppPreferences.instance.id,
        },
      );
      if (!mounted) return;
      if (res is Map) {
        setState(() {
          _walletAmount =
              double.tryParse(res['amount']?.toString() ?? '0') ?? 0;
          _walletId = int.tryParse(res['id']?.toString() ?? '0') ?? 0;
          _walletCountryName = res['country']?.toString() ?? '';
          _recomputePayable();
        });
      }
    } catch (_) {}
  }

  Future<void> _loadReasons() async {
    try {
      final res = await ApiClient.instance.get(
        ApiEndpoints.reasonList,
        paramString: 'type=9',
      );
      if (!mounted) return;
      if (res is List) {
        setState(() {
          _reasons =
              res.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        });
      }
    } catch (_) {}
  }

  Future<void> _loadFamilies() async {
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.familyList,
        body: {},
      );
      if (!mounted) return;
      if (res is List) {
        final approved = res
            .map((e) => Map<String, dynamic>.from(e as Map))
            .where((f) =>
                int.tryParse(f['approval_status']?.toString() ?? '0') == 1)
            .toList();
        setState(() => _families = approved);
      }
    } catch (_) {}
  }

  void _recomputePayable() {
    if (_useWallet) {
      _finalPayableAmount = (_fee - _walletAmount).clamp(0, _fee);
    } else {
      _finalPayableAmount = _fee;
      _paymentSelectionMethod = _countryId == 1 ? 1 : 3;
    }
  }

  Future<void> _selectPaymentMethod() async {
    if (_useWallet && _finalPayableAmount == 0) return;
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
            if (_countryId == 62 || _countryId == 63)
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
    if (_selectedReasonId == 0) {
      showToast(context, s.get('lblPleaseEnterReason'));
      return;
    }
    if (_forFamily && _selectedFamilyPatientId == 0) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          content: Text(s.get('lblNoFamilyMember')),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(s.get('lblOk')),
            ),
          ],
        ),
      );
      return;
    }

    LoadingDialog.show(context, s.get('lblPleaseWait'));
    final effectiveProviderType = (_type == 1 || _type == 2 || _type == 3)
        ? _type
        : _providerTypeId;
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.slotsBooking,
        body: {
          'slot_id': _slotId,
          'is_instant_consultation': 0,
          'test_category_ids': 0,
          'membership_plan_id': 0,
          'membership_plan_purchased_id': 0,
          'is_follow_up_booking': _isFollowUpBooking,
          if (_fromAppointmentId != 0) 'from_appointment_id': _fromAppointmentId,
          'reason_for_booking': _selectedReasonText,
          'provider_type': effectiveProviderType,
          if (_useWallet) 'wallet_id': _walletId,
          'patient_id':
              _forFamily ? _selectedFamilyPatientId : AppPreferences.instance.id,
          if (_videoInPersonType != 0) 'type': _videoInPersonType,
        },
      );
      if (!mounted) return;
      LoadingDialog.hide(context);

      final code = int.tryParse(res['response_code']?.toString() ?? '0') ?? 0;
      if (code == 500) {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            content: Text(res['obj']?.toString() ?? 'Error'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(s.get('lblOk')),
              ),
            ],
          ),
        );
        return;
      }

      if (code == 200 && res['obj'] is Map) {
        final obj = Map<String, dynamic>.from(res['obj'] as Map);
        final bookingId = int.tryParse(obj['id']?.toString() ?? '0') ?? 0;
        final orderId = obj['order_id']?.toString() ?? '0';
        final txAmount =
            double.tryParse(obj['transaction_amount']?.toString() ?? '0') ?? 0;

        if (txAmount == 0) {
          final b = widget.detailsBundle;
          final rawName = b['DoctorName']?.toString() ??
              '${b['first_name'] ?? ''} ${b['last_name'] ?? ''}'.trim();
          final prefixedName =
              '${_providerPrefix(effectiveProviderType)}$rawName'.trim();
          final slotDt = DateTimeUtils.formatAppointmentDateTime(
              b['slot_datetime']?.toString());

          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => BookingStatusScreen(
                bookingBundle: {
                  'is_amount_0': true,
                  'order_id': orderId,
                  'status': 'success',
                  'slot_timing': b['time'],
                  'appointment_date': slotDt,
                  'is_family_booking': _forFamily ? 1 : 0,
                  'type': effectiveProviderType,
                  'provider_name': prefixedName,
                  'selected_booking_type': _videoInPersonType,
                },
                onNavigateDestination: widget.onNavigateDestination,
              ),
            ),
          );
          return;
        }

        LoadingDialog.show(context, s.get('lblPleaseWait'));
        final itemName = effectiveProviderType == 1
            ? 'Doctor Appointment'
            : (effectiveProviderType == 2
                ? 'Physician Appointment'
                : 'Nursing Appointment');
        final gateway = _countryId == 1
            ? (_paymentSelectionMethod == 1 ? 'Santim' : 'WeBirr')
            : 'Stripe';

        final genRes = await ApiClient.instance.post(
          ApiEndpoints.paymentTransactionGenerate,
          body: {
            'item_name': itemName,
            'item_type': effectiveProviderType,
            'payment_gateway': gateway,
            'slot_booking_id': bookingId,
          },
        );
        if (!mounted) return;
        LoadingDialog.hide(context);

        if (genRes is Map &&
            int.tryParse(genRes['response_code']?.toString() ?? '0') == 200) {
          final genObj = Map<String, dynamic>.from(genRes['obj'] as Map);
          final paymentTxId =
              int.tryParse(genObj['id']?.toString() ?? '0') ?? 0;
          final genOrderId = genObj['order_id']?.toString() ?? '';

          if (_paymentSelectionMethod == 1) {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => PaymentWebViewScreen(
                  webIrrId: paymentTxId,
                  type: effectiveProviderType,
                  paymentSelectionMethod: 'Santim',
                  onNavigateDestination: widget.onNavigateDestination,
                ),
              ),
            );
          } else if (_paymentSelectionMethod == 2) {
            final tRes = await ApiClient.instance.post(
              ApiEndpoints.telebirrInitiate,
              body: {'id': paymentTxId},
            );
            if (!mounted) return;
            final receiveCode =
                (tRes is Map ? tRes['receive_code']?.toString() : null) ?? '';
            if (receiveCode.isNotEmpty) {
              await TelebirrService.instance
                  .startPayment(receiveCode: receiveCode);
            }
          } else if (_paymentSelectionMethod == 3) {
            final piId = await PaymentService.instance
                .presentStripePaymentSheet(amountDollars: txAmount.round());
            if (piId != null && mounted) {
              LoadingDialog.show(context, s.get('lblPleaseWait'));
              await PaymentService.instance.updateStripePayment(
                paymentTransactionId: paymentTxId,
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
                      'type': 7,
                      'provider_name': 'Wallet Top-Up',
                      'selected_booking_type': _videoInPersonType,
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
    final b = widget.detailsBundle;
    final curr = DateTimeUtils.currencyForCountryId(_nationalityId);
    final slotDt = DateTimeUtils.formatAppointmentDateTime(
        b['slot_datetime']?.toString());
    final effectiveProviderType =
        (_type == 1 || _type == 2 || _type == 3) ? _type : _providerTypeId;
    final rawName = b['DoctorName']?.toString() ??
        '${b['first_name'] ?? ''} ${b['last_name'] ?? ''}'.trim();
    final payTypeLabel = (_useWallet && _finalPayableAmount == 0)
        ? s.get('lblWallet')
        : (_paymentSelectionMethod == 1
            ? s.get('lblSantimPay')
            : s.get('lblStripe'));
    final walletCountryLabel = _walletCountryName.isNotEmpty
        ? '$_walletCountryName ${s.get('lblWallet')}'
        : s.get('lblWallet');
    final usedWalletAmount =
        _useWallet ? (_fee - _finalPayableAmount).clamp(0.0, _fee) : 0.0;
    final showAppointmentLocation = _type == 4 &&
        _videoInPersonType == 2 &&
        (b['institute_name']?.toString() ?? '').isNotEmpty;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          EvmAppHeader(
            title: s.get('lblBookAppointment'),
            onBack: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.blueLightStroke),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Row(
                      children: [
                        Container(width: 3, height: 64, color: AppColors.red),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(right: 14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${_providerPrefix(effectiveProviderType)}$rawName',
                                  style: const TextStyle(
                                    fontFamily: 'Montserrat',
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                    color: AppColors.primary,
                                  ),
                                ),
                                if (slotDt.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text('${s.get('lblAppointment')}: $slotDt'),
                                ],
                                const SizedBox(height: 4),
                                Text(
                                  '${s.get('lblBookingType')}: ${_videoInPersonType == 2 ? s.get('lblInPersonAppointment') : s.get('lblVideoConsultation')}',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.lightBlue,
                                  ),
                                ),
                                if (showAppointmentLocation) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    s.get('lblAppointmentLocation'),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                  Text('${b['institute_name']}'),
                                  if ((b['institute_address']?.toString() ?? '')
                                      .isNotEmpty)
                                    Text(
                                      b['institute_address'].toString(),
                                      style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.greyDark),
                                    ),
                                ],
                                const SizedBox(height: 8),
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFFF8E1),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    s.get('lblApprovedAppointmentRefund'),
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: AppColors.red,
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
                  const SizedBox(height: 12),
                  Card(
                    color: Colors.white,
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: RadioListTile<bool>(
                                value: false,
                                groupValue: _forFamily,
                                title: Text(s.get('lblMyself')),
                                onChanged: (v) => setState(() {
                                  _forFamily = false;
                                  _selectedFamilyPatientId = 0;
                                }),
                              ),
                            ),
                            Expanded(
                              child: RadioListTile<bool>(
                                value: true,
                                groupValue: _forFamily,
                                title: Text(s.get('lblFamilyMember')),
                                onChanged: (v) {
                                  setState(() => _forFamily = true);
                                  _loadFamilies();
                                },
                              ),
                            ),
                          ],
                        ),
                        if (_forFamily)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                            child: DropdownButtonFormField<int>(
                              value: _families.any((f) =>
                                      int.tryParse(
                                          f['patient_id']?.toString() ?? '0') ==
                                      _selectedFamilyPatientId)
                                  ? _selectedFamilyPatientId
                                  : 0,
                              isExpanded: true,
                              items: _families.isEmpty
                                  ? [
                                      DropdownMenuItem(
                                        value: 0,
                                        enabled: false,
                                        child: Text(s.get('lblNoFamilyMember')),
                                      ),
                                    ]
                                  : [
                                      DropdownMenuItem(
                                          value: 0,
                                          child: Text(
                                              s.get('lblSelectFamilyMember'))),
                                      ..._families.map((f) {
                                        final pid = int.tryParse(
                                                f['patient_id']?.toString() ??
                                                    '0') ??
                                            0;
                                        return DropdownMenuItem(
                                          value: pid,
                                          child: Text(
                                              '${f['patient'] ?? ''} (${f['patient_relation'] ?? ''})'),
                                        );
                                      }),
                                    ],
                              onChanged: (v) => setState(
                                  () => _selectedFamilyPatientId = v ?? 0),
                            ),
                          ),
                      ],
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
                          RequiredLabel(s.get('lblReasonForBooking')),
                          const SizedBox(height: 8),
                          DropdownButtonFormField<int>(
                            value: _selectedReasonId,
                            isExpanded: true,
                            items: [
                              DropdownMenuItem(
                                  value: 0,
                                  child: Text(s.get('lblSelectReason'))),
                              ..._reasons.map((r) {
                                final id =
                                    int.tryParse(r['id']?.toString() ?? '0') ??
                                        0;
                                return DropdownMenuItem(
                                  value: id,
                                  child: Text(r['text']?.toString() ?? ''),
                                );
                              }),
                            ],
                            onChanged: (v) {
                              setState(() {
                                _selectedReasonId = v ?? 0;
                                _selectedReasonText = _reasons
                                        .firstWhere(
                                          (r) =>
                                              int.tryParse(
                                                  r['id']?.toString() ?? '0') ==
                                              _selectedReasonId,
                                          orElse: () => {},
                                        )['text']
                                        ?.toString() ??
                                    '';
                              });
                            },
                          ),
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
                                ? (v) {
                                    setState(() {
                                      _useWallet = v ?? false;
                                      _recomputePayable();
                                    });
                                  }
                                : null,
                            title: Text(walletCountryLabel,
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold)),
                            subtitle: Text('$curr ${_formatMoney(_walletAmount)}'),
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
                                if (!(_useWallet && _finalPayableAmount == 0))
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
                              Text(s.get('lblConsultationFee')),
                              Text('$curr ${_formatMoney(_fee)}'),
                            ],
                          ),
                          if (_useWallet) ...[
                            const SizedBox(height: 4),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(s.get('lblWalletAmount')),
                                Text('- $curr ${_formatMoney(usedWalletAmount)}',
                                    style:
                                        const TextStyle(color: AppColors.green)),
                              ],
                            ),
                          ],
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                s.get('lblTotalPayable'),
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 15),
                              ),
                              Text(
                                '$curr ${_formatMoney(_finalPayableAmount)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                  color: AppColors.green,
                                ),
                              ),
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
                    child: Text(
                      _finalPayableAmount == 0
                          ? s.get('lblBookNow')
                          : '${curr} ${_formatMoney(_finalPayableAmount)}  ${s.get('lblPayNow')}',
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
