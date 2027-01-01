import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/services/payment_service.dart';
import '../../core/storage/app_preferences.dart';
import '../../core/utils/date_time_utils.dart';
import '../../core/widgets/circular_loader.dart';
import '../../core/widgets/common_widgets.dart';
import '../booking/booking_status_screen.dart';
import '../booking/payment_webview_screen.dart';

/// Exact port of Android `Fragment_Instant_Consultation_Payment.java`.
class InstantConsultationPaymentScreen extends StatefulWidget {
  final Map<String, dynamic> detailsBundle;
  final void Function(String destination, {Map<String, dynamic>? args})
      onNavigateDestination;

  const InstantConsultationPaymentScreen({
    super.key,
    required this.detailsBundle,
    required this.onNavigateDestination,
  });

  @override
  State<InstantConsultationPaymentScreen> createState() =>
      _InstantConsultationPaymentScreenState();
}

class _InstantConsultationPaymentScreenState
    extends State<InstantConsultationPaymentScreen> {
  late int _type;
  late int _specialityId;
  late String _specialityName;
  late double _fee;
  late int _purchasedPlanLabId;
  late int _membershipPlanId;

  final _descCtrl = TextEditingController();
  bool _loading = true;
  List<Map<String, dynamic>> _doctors = [];
  List<Map<String, dynamic>> _reasons = [];
  int _selectedReasonId = 0;
  String _selectedReasonText = '';

  double _walletAmount = 0;
  PlatformFeeBreakdown _platformFeeInfo = PlatformFeeBreakdown.zero;
  double get _platformFee =>
      (_fee > 0 && _platformFeeInfo.platformFee > 0)
          ? _platformFeeInfo.platformFee
          : 0.0;
  int _walletId = 0;
  int _countryId = 1;
  String _walletCountryName = '';
  bool _useWallet = false;
  double _finalPayableAmount = 0;
  int _paymentSelectionMethod = 1;

  late String _slotTimeStr;

  @override
  void initState() {
    super.initState();
    final b = widget.detailsBundle;
    _type = int.tryParse(b['type']?.toString() ?? '1') ?? 1;
    _specialityId = int.tryParse(b['speciality_id']?.toString() ?? '0') ?? 0;
    _specialityName = b['speciality_name']?.toString() ?? '';
    _fee = double.tryParse(b['consulting_fees']?.toString() ?? '45') ?? 45;
    _purchasedPlanLabId =
        int.tryParse(b['purchasedPlanLabId']?.toString() ?? '0') ?? 0;
    _membershipPlanId =
        int.tryParse(b['membership_plan_id']?.toString() ?? '0') ?? 0;
    _finalPayableAmount = _fee;
    _slotTimeStr = DateFormat('MM/dd/yyyy hh:mm:ss a', 'en_US').format(DateTime.now());
    _loadInitialData();
  }

  @override
  void dispose() {
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    try {
      await Future.wait([
        _loadDoctors(),
        _loadWalletDetail(),
        _loadReasons(),
        _loadPlatformFee(),
      ]);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadPlatformFee() async {
    final info = await PaymentService.instance.fetchPlatformFeeBreakdown();
    if (!mounted) return;
    setState(() {
      _platformFeeInfo = info;
      _recomputePayable();
    });
  }

  Future<void> _loadDoctors() async {
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.professionalList,
        body: {
          'is_online': 1,
          'instant_consultation_access_status': 1,
          if (_type == 1 && _specialityId != 0) 'speciality_id': _specialityId,
          'filter_slot_date': DateTimeUtils.currentEatDateMDY(),
          'provider_type': _type,
        },
      );
      if (!mounted) return;
      if (res is List) {
        setState(() {
          _doctors =
              res.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        });
      }
    } catch (_) {}
  }

  Future<void> _loadWalletDetail() async {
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

  void _recomputePayable() {
    final total = _fee + _platformFee;
    if (_useWallet) {
      _finalPayableAmount = (total - _walletAmount).clamp(0, total);
    } else {
      _finalPayableAmount = total;
      _paymentSelectionMethod = 1;
    }
  }

  Future<void> _showPaymentMethodSheet() async {
    if (_useWallet && _finalPayableAmount == 0) return;
    await showEvmPaymentBottomSheet(
      context,
      showSantim: _countryId == 1,
      selectedMethod: _paymentSelectionMethod,
      onSelect: (m) => setState(() => _paymentSelectionMethod = m),
    );
  }

  Future<void> _payNow() async {
    final s = AppStrings.of(context);
    if (_selectedReasonId == 0) {
      showToast(context, s.get('lblPleaseEnterReason'));
      return;
    }
    if (_finalPayableAmount > 0 && _countryId != 1) {
      showToast(context, s.get('lblPleaseSelectPaymentMethod'));
      return;
    }

    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      final reasonStr = _type == 1
          ? 'For $_specialityName Specialist : $_selectedReasonText'
          : _selectedReasonText;
      final res = await ApiClient.instance.post(
        ApiEndpoints.slotsBooking,
        body: {
          'slot_id': 0,
          'is_instant_consultation': 1,
          'test_category_ids': '',
          'membership_plan_id': _membershipPlanId,
          'membership_plan_purchased_id': _purchasedPlanLabId,
          'is_follow_up_booking': 0,
          'type': 1,
          'reason_for_booking_detail': _descCtrl.text.trim(),
          'provider_type': _type,
          'reason_for_booking': reasonStr,
          if (_useWallet) 'wallet_id': _walletId,
          'patient_id': AppPreferences.instance.id,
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
          final prefix =
              _type == 1 ? 'Dr.: ' : (_type == 2 ? 'P.A.: ' : 'N.P.: ');
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => BookingStatusScreen(
                bookingBundle: {
                  'is_amount_0': true,
                  'callUpdate': false,
                  'order_id': orderId,
                  'is_instant_consultation': 1,
                  'status': 'success',
                  'appointment_date': _slotTimeStr,
                  'provider_type': _type,
                  'type': _type,
                  'selected_booking_type': 1,
                  'provider_name': '$prefix${s.get('lblToBeAssigned')}',
                },
                onNavigateDestination: widget.onNavigateDestination,
              ),
            ),
          );
          return;
        }

        // Generate payment transaction
        LoadingDialog.show(context, s.get('lblPleaseWait'));
        final itemName = _type == 1
            ? 'Doctor Appointment'
            : (_type == 2 ? 'Physician Appointment' : 'Nursing Appointment');
        final gateway = _paymentSelectionMethod == 1 ? 'santim_pay' : 'WeBirr';
        final genRes = await ApiClient.instance.post(
          ApiEndpoints.paymentTransactionGenerate,
          body: {
            'item_type': _type,
            'item_name': itemName,
            'payment_gateway': gateway,
            'slot_booking_id': bookingId,
          },
        );
        if (!mounted) return;
        LoadingDialog.hide(context);

        if (genRes is Map &&
            int.tryParse(genRes['response_code']?.toString() ?? '0') == 200) {
          final genObj = Map<String, dynamic>.from(genRes['obj'] as Map);
          if (_paymentSelectionMethod == 1) {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => PaymentWebViewScreen(
                  webIrrId: int.tryParse(genObj['id']?.toString() ?? '0') ?? 0,
                  type: _type,
                  paymentSelectionMethod: 'Santim',
                  onNavigateDestination: widget.onNavigateDestination,
                ),
              ),
            );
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
    final currency =
        _countryId == 1 ? s.get('lblETB') : s.get('lblUSD');
    final totalWithPlatform = _fee + _platformFee;
    final walletDeduction = _useWallet
        ? (totalWithPlatform - _finalPayableAmount).clamp(0, totalWithPlatform)
        : 0;
    final payTypeLabel = (_useWallet && _finalPayableAmount == 0)
        ? s.get('lblWallet')
        : s.get('lblSantimPay');
    final assignText = _type == 1
        ? s.get('lblDoctorAssignText')
        : (_type == 2
            ? s.get('lblPhysicianAssignText')
            : s.get('lblNursingAssignText'));

    final walletCountryLabel =
        '${_walletCountryName.isNotEmpty ? _walletCountryName : (_countryId == 1 ? 'Ethiopia' : '')} ${s.get('lblWallet')}'
            .trim();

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
                      if (_type == 1 && _specialityName.isNotEmpty) ...[
                        Text(
                          '${s.get('lblSelectedSpeciality')} - $_specialityName',
                          style: const TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: AppColors.greyDark,
                          ),
                        ),
                        const SizedBox(height: 6),
                      ],
                      Text(
                        assignText,
                        style: const TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                          color: AppColors.greyDark,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (_loading)
                        EvmShimmerList(
                          count: 1,
                          height: MediaQuery.sizeOf(context).width < 360
                              ? 74
                              : 78,
                        )
                      else if (_doctors.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: Text(
                            _type == 1
                                ? s.get('lblNoDoctorAvailableToast')
                                : (_type == 2
                                    ? s.get('lblNoPhysicianAvailableToast')
                                    : s.get('lblNoNursingAvailableToast')),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontFamily: 'Montserrat',
                              color: AppColors.greyDark,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        )
                      else ...[
                        Builder(
                          builder: (ctx) {
                            final screenW = MediaQuery.sizeOf(ctx).width;
                            final isSmall = screenW < 360;
                            final imgSize = isSmall ? 52.0 : 56.0;
                            final cardH = isSmall ? 74.0 : 78.0;
                            final cardW = isSmall ? 215.0 : 235.0;
                            return SizedBox(
                              height: cardH,
                              child: ListView.builder(
                                scrollDirection: Axis.horizontal,
                                itemCount: _doctors.length,
                                itemBuilder: (_, i) {
                                  final d = _doctors[i];
                                  final exp =
                                      d['years_of_experience']?.toString() ??
                                          '';
                                  final prefix = _type == 2
                                      ? 'P.A.'
                                      : (_type == 3 ? 'N.P.' : 'Dr.');
                                  return EvmCard(
                                    width: cardW,
                                    margin: EdgeInsets.only(
                                      right: i == _doctors.length - 1 ? 0 : 10,
                                    ),
                                    padding: EdgeInsets.symmetric(
                                      horizontal: isSmall ? 8 : 10,
                                      vertical: isSmall ? 8 : 10,
                                    ),
                                    child: Row(
                                      children: [
                                        AuthNetworkImage(
                                          endpoint: _type == 2
                                              ? ApiEndpoints.physicianProfilePic
                                              : (_type == 3
                                                  ? ApiEndpoints
                                                      .nursingProfilePic
                                                  : ApiEndpoints
                                                      .doctorProfilePic),
                                          queryParams: {
                                            'userId': d['id'],
                                            'docType': 'ProfilePic',
                                          },
                                          placeholderAsset: _type == 2
                                              ? 'assets/images/physician_profile.png'
                                              : (_type == 3
                                                  ? 'assets/images/nursing_profile.png'
                                                  : 'assets/images/doctor_profile.png'),
                                          width: imgSize,
                                          height: imgSize,
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        const SizedBox(width: 8),
                                        DashedDividerVertical(height: imgSize),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                '$prefix ${d['first_name'] ?? ''} ${d['last_name'] ?? ''}'
                                                    .trim(),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize:
                                                      isSmall ? 12 : 12.5,
                                                  color: AppColors.primary,
                                                ),
                                              ),
                                              Text(
                                                [
                                                  d['qualification'],
                                                  d['speciality_name'],
                                                ]
                                                    .where((e) =>
                                                        e != null &&
                                                        e
                                                            .toString()
                                                            .isNotEmpty &&
                                                        e.toString() != 'null')
                                                    .join(' - '),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: isSmall ? 10.5 : 11,
                                                  color: AppColors.lightBlue,
                                                ),
                                              ),
                                              if (exp.isNotEmpty &&
                                                  exp != 'null')
                                                Text(
                                                  '$exp ${s.get('lblExYearDesc')}',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize:
                                                        isSmall ? 10 : 10.5,
                                                    color: AppColors.greyDark,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            );
                          },
                        ),
                      ],
                      const SizedBox(height: 10),
                      // Date/Time bordered card (vertical matching XML)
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
                            const SizedBox(height: 6),
                            Text(
                              _slotTimeStr,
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
                      const SizedBox(height: 14),
                      // Uncarded Reason for Booking (`tv_reason_for_booking` + `SpReasonForBooking`)
                      RequiredLabel(
                        s.get('lblPleaseEnterReasonWithoutStar'),
                        style: TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize:
                              MediaQuery.sizeOf(context).width < 360 ? 13 : 14,
                          fontWeight: FontWeight.bold,
                          color: AppColors.blue,
                        ),
                      ),
                      const SizedBox(height: 6),
                      EvmSpinnerField<int>(
                        value: _selectedReasonId,
                        items: [
                          DropdownMenuItem(
                            value: 0,
                            child: Text(s.get('lblSelectReason')),
                          ),
                          ..._reasons.map((r) {
                            final id =
                                int.tryParse(r['id']?.toString() ?? '0') ?? 0;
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
                      const SizedBox(height: 14),
                      WalletSelectionCard(
                        countryLabel: walletCountryLabel,
                        walletAmount: _walletAmount,
                        currency: currency,
                        useWallet: _useWallet,
                        onChanged: (v) {
                          setState(() {
                            _useWallet = v;
                            _recomputePayable();
                          });
                        },
                      ),
                      const SizedBox(height: 10),
                      BillDetailsCard(
                        feeLabel: s.get('lblConsultationFees'),
                        feeAmount: _fee,
                        platformFeeAmount: _platformFee,
                        platformFeeBase:
                            _platformFee > 0 ? _platformFeeInfo.baseAmount : 0,
                        platformFeeTax:
                            _platformFee > 0 ? _platformFeeInfo.taxAmount : 0,
                        platformFeeTaxPercentage: _platformFee > 0
                            ? _platformFeeInfo.taxPercentage
                            : 0,
                        usedWalletAmount: walletDeduction.toDouble(),
                        finalPayable: _finalPayableAmount,
                        currency: currency,
                      ),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
              ),
              if (_doctors.isNotEmpty)
                StickyPayBottomBar(
                  paymentMethodLabel: payTypeLabel,
                  onSelectPaymentMethod: _showPaymentMethodSheet,
                  finalPayable: _finalPayableAmount,
                  currency: currency,
                  onPayPressed: _payNow,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
