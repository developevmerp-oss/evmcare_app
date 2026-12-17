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
import '../booking/booking_status_screen.dart';
import '../booking/payment_webview_screen.dart';

/// Exact port of Android `Fragment_Book_Appointment_Laboratory_Option_Page.java`.
class DiagnosticBookingOptionScreen extends StatefulWidget {
  final Map<String, dynamic> detailsBundle;
  final void Function(String destination, {Map<String, dynamic>? args})
      onNavigateDestination;

  const DiagnosticBookingOptionScreen({
    super.key,
    required this.detailsBundle,
    required this.onNavigateDestination,
  });

  @override
  State<DiagnosticBookingOptionScreen> createState() =>
      _DiagnosticBookingOptionScreenState();
}

class _DiagnosticBookingOptionScreenState
    extends State<DiagnosticBookingOptionScreen> {
  late int _slotId;
  late int _providerId;
  late int _labId;
  late int _imagingId;
  late int _purchasedPlanLabId;
  late int _membershipPlanId;
  late String _testCategoryIds;

  List<Map<String, dynamic>> _tests = [];
  double _totalPrice = 0;
  double _walletAmount = 0;
  int _walletId = 0;
  String _walletCountryName = '';
  bool _useWallet = false;
  bool _showTestsExpanded = false;
  double _finalPayable = 0;
  int _paymentSelectionMethod = 1; // 1 = Santim

  bool _forFamily = false;
  List<Map<String, dynamic>> _families = [];
  int _selectedFamilyPatientId = 0;

  bool get _isImaging => _imagingId != 0;
  int get _centerId => _isImaging ? _imagingId : _labId;
  int get _providerType => _isImaging ? 5 : 4;

  @override
  void initState() {
    super.initState();
    final b = widget.detailsBundle;
    _slotId = int.tryParse(b['id']?.toString() ?? '0') ?? 0;
    _providerId = int.tryParse(b['provider_id']?.toString() ?? '0') ?? 0;
    _labId = int.tryParse(b['lab_id']?.toString() ?? '0') ?? 0;
    _imagingId = int.tryParse(b['imaging_id']?.toString() ?? '0') ?? 0;
    _purchasedPlanLabId =
        int.tryParse(b['purchasedPlanLabId']?.toString() ?? '0') ?? 0;
    _membershipPlanId =
        int.tryParse(b['membership_plan_id']?.toString() ?? '0') ?? 0;
    _testCategoryIds = b['test_category_ids']?.toString() ?? '';
    _loadData();
  }

  Future<void> _loadData() async {
    await Future.wait([
      _loadTestsAndPrice(),
      _loadWallet(),
    ]);
  }

  Future<void> _loadTestsAndPrice() async {
    if (_testCategoryIds.isEmpty) return;
    try {
      final endpoint = _isImaging
          ? ApiEndpoints.imagingTestCategoriesListById
          : ApiEndpoints.labTestCategoriesListById;
      final param = _isImaging
          ? 'imagingcenter_id=$_imagingId&test_category_ids=$_testCategoryIds'
          : 'laboratory_id=$_labId&test_category_ids=$_testCategoryIds';
      final res = await ApiClient.instance.get(endpoint, paramString: param);
      if (!mounted) return;
      if (res is List) {
        final list = res.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        double sum = 0;
        for (final t in list) {
          final p = double.tryParse(t['pricing']?.toString() ?? '0') ?? 0;
          final disc =
              double.tryParse(t['discount_percentage']?.toString() ?? '0') ?? 0;
          sum += p - (disc / 100) * p;
        }
        if (_purchasedPlanLabId != 0) sum = 0;
        setState(() {
          _tests = list;
          _totalPrice = sum;
          _recomputePayable();
        });
      }
    } catch (_) {}
  }

  Future<void> _loadWallet() async {
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.walletDetail,
        body: {'country_id': 1, 'patient_id': AppPreferences.instance.id},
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
          _walletCountryName = walletMap['country']?.toString() ?? '';
          _recomputePayable();
        });
      }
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

  void _recomputePayable() {
    if (_purchasedPlanLabId != 0) {
      _finalPayable = 0;
      return;
    }
    if (_useWallet) {
      _finalPayable = (_totalPrice - _walletAmount).clamp(0, _totalPrice);
    } else {
      _finalPayable = _totalPrice;
    }
  }

  Future<void> _payNow() async {
    final s = AppStrings.of(context);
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
    try {
      if (_purchasedPlanLabId != 0) {
        final genRes = await ApiClient.instance.post(
          ApiEndpoints.paymentTransactionGenerate,
          body: {
            'item_name': _isImaging
                ? 'Imaging Center Appointment'
                : 'Laboratory Appointment',
            'item_type': 5,
            'membership_plan_purchased_id': _purchasedPlanLabId,
            'membership_plan_id': _membershipPlanId,
            'test_category_ids': _testCategoryIds,
            'currency_code': 'USD',
            'slot_id': _slotId,
            'provider_id': _providerId,
            'patient_id':
                _forFamily ? _selectedFamilyPatientId : AppPreferences.instance.id,
          },
        );
        if (!mounted) return;
        LoadingDialog.hide(context);
        if (genRes is Map &&
            int.tryParse(genRes['response_code']?.toString() ?? '0') == 200) {
          final obj = genRes['obj'];
          final status = obj is Map ? (obj['status']?.toString() ?? '') : '';
          if (status == 'ACCEPT' || obj is Map) {
            widget.onNavigateDestination('InstituteAppointmentList');
          }
        }
        return;
      }

      final res = await ApiClient.instance.post(
        ApiEndpoints.slotsBooking,
        body: {
          'slot_id': _slotId,
          'provider_id': _providerId,
          'is_instant_consultation': 0,
          'test_category_ids': _testCategoryIds,
          'membership_plan_id': _membershipPlanId,
          'membership_plan_purchased_id': _purchasedPlanLabId,
          'is_follow_up_booking': 0,
          'reason_for_booking': 'diagnostics',
          'reason_for_booking_detail': '',
          'type': 2,
          'provider_type': _providerType,
          if (_useWallet) 'wallet_id': _walletId,
          'patient_id':
              _forFamily ? _selectedFamilyPatientId : AppPreferences.instance.id,
        },
      );
      if (!mounted) return;
      LoadingDialog.hide(context);

      if (res is Map &&
          int.tryParse(res['response_code']?.toString() ?? '0') == 200) {
        final obj = Map<String, dynamic>.from(res['obj'] as Map);
        final bookingId = int.tryParse(obj['id']?.toString() ?? '0') ?? 0;
        final orderId = obj['order_id']?.toString() ?? '0';
        final txAmount =
            double.tryParse(obj['transaction_amount']?.toString() ?? '0') ?? 0;

        if (txAmount <= 0) {
          final slotDt = DateTimeUtils.formatAppointmentDateTime(
              widget.detailsBundle['slot_datetime']?.toString());
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => BookingStatusScreen(
                bookingBundle: {
                  'is_amount_0': true,
                  'order_id': orderId,
                  'status': 'success',
                  'slot_timing': widget.detailsBundle['time'],
                  'appointment_date': slotDt,
                  'is_family_booking': _forFamily ? 1 : 0,
                  'type': _providerType,
                  'provider_name': widget.detailsBundle['store_name'],
                },
                onNavigateDestination: widget.onNavigateDestination,
              ),
            ),
          );
          return;
        }

        LoadingDialog.show(context, s.get('lblPleaseWait'));
        final genRes = await ApiClient.instance.post(
          ApiEndpoints.paymentTransactionGenerate,
          body: {
            'item_name': _isImaging
                ? 'Imaging Center Appointment'
                : 'Laboratory Appointment',
            'item_type': _providerType,
            'payment_gateway': _paymentSelectionMethod == 1 ? 'Santim' : 'WeBirr',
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
                  type: _providerType,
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
            final code =
                (tRes is Map ? tRes['receive_code']?.toString() : null) ?? '';
            if (code.isNotEmpty) {
              await TelebirrService.instance.startPayment(receiveCode: code);
            }
          } else if (_paymentSelectionMethod == 3) {
            final piId = await PaymentService.instance
                .presentStripePaymentSheet(amountDollars: txAmount.round());
            if (piId != null && mounted) {
              await PaymentService.instance.updateStripePayment(
                paymentTransactionId: paymentTxId,
                orderId: genOrderId,
                traceNumber: piId,
              );
              if (!mounted) return;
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
            (errMsg != null && errMsg.isNotEmpty)
                ? errMsg
                : 'Booking failed');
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
    final b = widget.detailsBundle;
    final slotDt =
        DateTimeUtils.formatAppointmentDateTime(b['slot_datetime']?.toString());
    final mobile = (b['public_contact_no'] ?? '').toString().replaceAll('null', '');
    final centerAddr = [b['shop_no'], b['street'], b['city'], b['region'], b['country']]
        .where((e) => e != null && e.toString().isNotEmpty && e.toString() != 'null')
        .join(', ');
    final usedWallet =
        _useWallet ? (_totalPrice - _finalPayable).clamp(0, _totalPrice) : 0.0;
    final walletLabel =
        '${_walletCountryName.isNotEmpty ? _walletCountryName : 'Ethiopia'} ${s.get('lblWallet')}';
    final payTypeLabel = (_useWallet && _finalPayable == 0)
        ? s.get('lblWallet')
        : (_paymentSelectionMethod == 1 ? s.get('lblSantimPay') : 'WeBirr');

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
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // 1. Center card
                      EvmCard(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AuthNetworkImage(
                              endpoint: _isImaging
                                  ? ApiEndpoints.imagingProfilePic
                                  : ApiEndpoints.laboratoryProfilePic,
                              queryParams: {
                                'userId': _centerId,
                                'docType': 'StorePic',
                              },
                              placeholderAsset: _isImaging
                                  ? 'assets/images/imaging_profile.png'
                                  : 'assets/images/laboratory_profile.png',
                              width: 80,
                              height: 80,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            const SizedBox(width: 10),
                            const DashedDividerVertical(height: 80),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    b['store_name']?.toString() ?? '',
                                    style: const TextStyle(
                                      fontFamily: 'Montserrat',
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                      color: AppColors.lblBlue,
                                    ),
                                  ),
                                  if (mobile.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      'M : $mobile',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.lightBlue,
                                      ),
                                    ),
                                  ],
                                  if (centerAddr.isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const CircleIconBadge(
                                          asset: 'assets/images/ic_place_24px.png',
                                          fallbackIcon: Icons.location_on,
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            centerAddr,
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              color: AppColors.greyDark,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      // 2. Date/Time card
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
                                  s.get('lblAppointmentDateTime'),
                                  style: const TextStyle(
                                    fontFamily: 'Montserrat',
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.lblBlue,
                                  ),
                                ),
                              ],
                            ),
                            if (slotDt.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                slotDt,
                                style: const TextStyle(
                                  fontFamily: 'Montserrat',
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.lblBlue,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (_tests.isNotEmpty) ...[
                        const Divider(height: 20, color: AppColors.grey),
                        InkWell(
                          onTap: () => setState(
                              () => _showTestsExpanded = !_showTestsExpanded),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _isImaging
                                      ? s.get('lblSearchSelectedImageScans')
                                      : s.get('lblSearchSelectedTests'),
                                  style: const TextStyle(
                                    fontFamily: 'Montserrat',
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.lblBlue,
                                  ),
                                ),
                                Icon(
                                  _showTestsExpanded
                                      ? Icons.keyboard_arrow_up
                                      : Icons.keyboard_arrow_down,
                                  color: AppColors.lblBlue,
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (_showTestsExpanded)
                          ..._tests.map((t) {
                            final p = double.tryParse(
                                    t['pricing']?.toString() ?? '0') ??
                                0;
                            final disc = double.tryParse(
                                    t['discount_percentage']?.toString() ??
                                        '0') ??
                                0;
                            final pay = p - (disc / 100) * p;
                            final name = (t[_isImaging
                                        ? 'imaging_test_category_name'
                                        : 'lab_test_category_name'] ??
                                    '')
                                .toString();
                            return EvmCard(
                              margin: const EdgeInsets.only(top: 8),
                              padding: const EdgeInsets.all(10),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                      color: AppColors.lblBlue,
                                    ),
                                  ),
                                  const Divider(height: 12),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        'ETB ${DateTimeUtils.formatAmount(p)}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.greyDark,
                                          decoration:
                                              TextDecoration.lineThrough,
                                        ),
                                      ),
                                      Text(
                                        '${DateTimeUtils.formatAmount(disc)}% OFF',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: AppColors.green,
                                        ),
                                      ),
                                      Text(
                                        'ETB ${DateTimeUtils.formatAmount(pay)}',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                          color: AppColors.lblBlue,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          }),
                      ],
                      const SizedBox(height: 14),
                      // 3. I am booking for (uncarded)
                      Text(
                        s.get('lblBookingFor'),
                        style: const TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: AppColors.lblBlue,
                        ),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: RadioListTile<bool>(
                              contentPadding: EdgeInsets.zero,
                              value: false,
                              groupValue: _forFamily,
                              activeColor: AppColors.darkBlue,
                              title: Text(s.get('lblMyself')),
                              onChanged: (v) =>
                                  setState(() => _forFamily = false),
                            ),
                          ),
                          Expanded(
                            child: RadioListTile<bool>(
                              contentPadding: EdgeInsets.zero,
                              value: true,
                              groupValue: _forFamily,
                              activeColor: AppColors.darkBlue,
                              title: Text(s.get('lblFamilyMember')),
                              onChanged: (v) {
                                setState(() => _forFamily = true);
                                _loadFamilies();
                              },
                            ),
                          ),
                        ],
                      ),
                      if (_forFamily) ...[
                        DropdownButtonFormField<int>(
                          value: _families.any((f) =>
                                  int.tryParse(
                                      f['patient_id']?.toString() ?? '0') ==
                                  _selectedFamilyPatientId)
                              ? _selectedFamilyPatientId
                              : 0,
                          isExpanded: true,
                          decoration: evmRoundedInputDecoration(),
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
                        const SizedBox(height: 12),
                      ],
                      if (_purchasedPlanLabId == 0) ...[
                        WalletSelectionCard(
                          countryLabel: walletLabel,
                          walletAmount: _walletAmount,
                          currency: 'ETB',
                          useWallet: _useWallet,
                          onChanged: (v) {
                            setState(() {
                              _useWallet = v;
                              _recomputePayable();
                            });
                          },
                        ),
                        const SizedBox(height: 10),
                      ],
                      BillDetailsCard(
                        feeLabel: s.get('lblConsultationFee'),
                        feeAmount: _purchasedPlanLabId != 0 ? 0 : _totalPrice,
                        usedWalletAmount: _purchasedPlanLabId != 0
                            ? 0
                            : usedWallet.toDouble(),
                        finalPayable:
                            _purchasedPlanLabId != 0 ? 0 : _finalPayable,
                        currency: 'ETB',
                      ),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
              ),
              StickyPayBottomBar(
                paymentMethodLabel: payTypeLabel,
                hidePayUsing: _purchasedPlanLabId != 0,
                forceBookNow: _purchasedPlanLabId != 0,
                onSelectPaymentMethod: () async {
                  await showEvmPaymentBottomSheet(
                    context,
                    showSantim: true,
                    showStripe: false,
                    selectedMethod: _paymentSelectionMethod,
                    onSelect: (m) =>
                        setState(() => _paymentSelectionMethod = m),
                  );
                },
                finalPayable: _finalPayable,
                currency: 'ETB',
                onPayPressed: _payNow,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
