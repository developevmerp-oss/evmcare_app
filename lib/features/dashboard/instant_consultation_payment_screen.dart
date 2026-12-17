import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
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
  late int _fee;
  late int _purchasedPlanLabId;
  late int _membershipPlanId;

  final _descCtrl = TextEditingController();
  List<Map<String, dynamic>> _doctors = [];
  List<Map<String, dynamic>> _reasons = [];
  int _selectedReasonId = 0;
  String _selectedReasonText = '';

  int _walletAmount = 0;
  int _walletId = 0;
  int _countryId = 1;
  bool _useWallet = false;
  int _finalPayableAmount = 0;
  int _paymentSelectionMethod = 1;

  late String _slotTimeStr;

  @override
  void initState() {
    super.initState();
    final b = widget.detailsBundle;
    _type = int.tryParse(b['type']?.toString() ?? '1') ?? 1;
    _specialityId = int.tryParse(b['speciality_id']?.toString() ?? '0') ?? 0;
    _specialityName = b['speciality_name']?.toString() ?? '';
    _fee = int.tryParse(b['consulting_fees']?.toString() ?? '45') ?? 45;
    _purchasedPlanLabId =
        int.tryParse(b['purchasedPlanLabId']?.toString() ?? '0') ?? 0;
    _membershipPlanId =
        int.tryParse(b['membership_plan_id']?.toString() ?? '0') ?? 0;
    _finalPayableAmount = _fee;
    _slotTimeStr = DateFormat('MM/dd/yyyy hh:mm:ss a').format(DateTime.now());
    _loadInitialData();
  }

  @override
  void dispose() {
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    await Future.wait([
      _loadDoctors(),
      _loadWalletDetail(),
      _loadReasons(),
    ]);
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
      if (res is Map) {
        setState(() {
          _walletAmount = int.tryParse(res['amount']?.toString() ?? '0') ?? 0;
          _walletId = int.tryParse(res['id']?.toString() ?? '0') ?? 0;
          _countryId =
              int.tryParse(res['country_id']?.toString() ?? '1') ?? 1;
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
    if (_useWallet) {
      _finalPayableAmount = (_fee - _walletAmount).clamp(0, _fee);
    } else {
      _finalPayableAmount = _fee;
      _paymentSelectionMethod = _countryId == 1 ? 1 : 3;
    }
  }

  Future<void> _showPaymentMethodSheet() async {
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
              style: const TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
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
            int.tryParse(obj['transaction_amount']?.toString() ?? '0') ?? 0;

        if (txAmount == 0) {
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
        String gateway = 'Stripe';
        if (_countryId == 1) {
          gateway = _paymentSelectionMethod == 1 ? 'santim_pay' : 'WeBirr';
        }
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
    final walletDeduction =
        _useWallet ? (_fee - _finalPayableAmount).clamp(0, _fee) : 0;
    final payTypeLabel = (_useWallet && _finalPayableAmount == 0)
        ? s.get('lblWallet')
        : (_paymentSelectionMethod == 1
            ? s.get('lblSantimPay')
            : s.get('lblStripe'));
    final assignText = _type == 1
        ? s.get('lblDoctorAssignText')
        : (_type == 2
            ? s.get('lblPhysicianAssignText')
            : s.get('lblNursingAssignText'));

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          EvmAppHeader(
            title: s.get('lblBookingOverview'),
            onBack: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_type == 1 && _specialityName.isNotEmpty) ...[
                    Text(
                      '${s.get('lblSelectedSpeciality')} - $_specialityName',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: 6),
                  ],
                  Text(
                    assignText,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: AppColors.darkBlue,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (_doctors.isEmpty)
                    Card(
                      color: Colors.white,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          _type == 1
                              ? s.get('lblNoDoctorAvailableToast')
                              : (_type == 2
                                  ? s.get('lblNoPhysicianAvailableToast')
                                  : s.get('lblNoNursingAvailableToast')),
                          style: const TextStyle(
                              color: AppColors.red,
                              fontWeight: FontWeight.w600),
                        ),
                      ),
                    )
                  else ...[
                    SizedBox(
                      height: 112,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        itemCount: _doctors.length,
                        itemBuilder: (_, i) {
                          final d = _doctors[i];
                          final exp =
                              d['years_of_experience']?.toString() ?? '';
                          return Container(
                            width: 230,
                            margin: const EdgeInsets.only(right: 10),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border:
                                  Border.all(color: AppColors.blueLightStroke),
                            ),
                            child: Row(
                              children: [
                                AuthNetworkImage(
                                  endpoint: _type == 2
                                      ? ApiEndpoints.physicianProfilePic
                                      : (_type == 3
                                          ? ApiEndpoints.nursingProfilePic
                                          : ApiEndpoints.doctorProfilePic),
                                  queryParams: {
                                    'userId': d['id'],
                                    'docType': 'ProfilePic',
                                  },
                                  placeholderAsset: _type == 2
                                      ? 'assets/images/physician_profile.png'
                                      : (_type == 3
                                          ? 'assets/images/nursing_profile.png'
                                          : 'assets/images/doctor_profile.png'),
                                  width: 48,
                                  height: 48,
                                  circular: true,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Dr. ${d['first_name'] ?? ''} ${d['last_name'] ?? ''}'
                                            .trim(),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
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
                                                e.toString().isNotEmpty &&
                                                e.toString() != 'null')
                                            .join(' - '),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                            fontSize: 11,
                                            color: AppColors.lightBlue),
                                      ),
                                      if (exp.isNotEmpty && exp != 'null')
                                        Text(
                                          '$exp ${s.get('lblExYearDesc')}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                              fontSize: 10,
                                              color: AppColors.greyDark),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Card(
                    color: Colors.white,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Image.asset(
                            'assets/images/ic_timer_black.png',
                            width: 22,
                            height: 22,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s.get('lblAppointmentDateTime'),
                                  style: const TextStyle(
                                      fontSize: 11, color: AppColors.greyDark),
                                ),
                                Text(
                                  _slotTimeStr,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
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
                          RequiredLabel(s.get('lblReasonForBooking')),
                          const SizedBox(height: 8),
                          DropdownButtonFormField<int>(
                            value: _selectedReasonId,
                            isExpanded: true,
                            items: [
                              DropdownMenuItem(
                                value: 0,
                                child: Text(s.get('lblSelectReason')),
                              ),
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
                          Text(
                            '${_countryId == 1 ? 'Ethiopia' : ''} ${s.get('lblWallet')}'
                                .trim(),
                            style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppColors.primary),
                          ),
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
                            title: Text(s.get('lblUseWalletAmount')),
                            secondary: Text(
                              '$currency $_walletAmount',
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.darkBlue),
                            ),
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
                          Text(
                            s.get('lblBillDetails'),
                            style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppColors.primary),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(s.get('lblConsultationFees')),
                              Text('$currency $_fee'),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(s.get('lblWalletAmount')),
                              Text('- $currency $walletDeduction'),
                            ],
                          ),
                          const Divider(),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                s.get('lblTotalPayable'),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                              Text(
                                '$currency $_finalPayableAmount',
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
                ],
              ),
            ),
          ),
          if (_doctors.isNotEmpty)
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              decoration: const BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                      color: Colors.black12,
                      blurRadius: 6,
                      offset: Offset(0, -2)),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: _showPaymentMethodSheet,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('${s.get('lblPayUsing')} ^',
                              style: const TextStyle(
                                  fontSize: 11, color: AppColors.greyDark)),
                          Text(
                            payTypeLabel,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: AppColors.darkBlue,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF064E89), Color(0xFF2196BD)],
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        onPressed: _payNow,
                        child: Text(
                          _finalPayableAmount == 0
                              ? s.get('lblBookNow')
                              : '$currency $_finalPayableAmount  •  ${s.get('lblPayNow')}',
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
