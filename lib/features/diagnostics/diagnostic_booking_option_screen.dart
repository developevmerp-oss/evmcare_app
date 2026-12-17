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
  int _walletAmount = 0;
  int _walletId = 0;
  bool _useWallet = false;
  int _finalPayable = 0;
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
      if (res is Map) {
        setState(() {
          _walletAmount = int.tryParse(res['amount']?.toString() ?? '0') ?? 0;
          _walletId = int.tryParse(res['id']?.toString() ?? '0') ?? 0;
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
    final priceInt = _totalPrice.round();
    if (_useWallet) {
      _finalPayable = (priceInt - _walletAmount).clamp(0, priceInt);
    } else {
      _finalPayable = priceInt;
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
            int.tryParse(obj['transaction_amount']?.toString() ?? '0') ?? 0;

        if (txAmount == 0) {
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
                .presentStripePaymentSheet(amountDollars: txAmount);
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
    final slotDt =
        DateTimeUtils.formatAppointmentDateTime(b['slot_datetime']?.toString());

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
                  Card(
                    color: Colors.white,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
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
                                width: 48,
                                height: 48,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  b['store_name']?.toString() ?? '',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold, fontSize: 15),
                                ),
                              ),
                            ],
                          ),
                          if (slotDt.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text('${s.get('lblAppointment')}: $slotDt'),
                          ],
                          const Divider(),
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
                            return Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(child: Text(name)),
                                Text('ETB ${pay.toStringAsFixed(2)}'),
                              ],
                            );
                          }),
                        ],
                      ),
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
                                onChanged: (v) =>
                                    setState(() => _forFamily = false),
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
                              onChanged: (v) => setState(
                                  () => _selectedFamilyPatientId = v ?? 0),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (_purchasedPlanLabId == 0) ...[
                    const SizedBox(height: 12),
                    Card(
                      color: Colors.white,
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Ethiopia ${s.get('lblWallet')}',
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
                              secondary: Text('ETB $_walletAmount',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.darkBlue)),
                            ),
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text('${s.get('lblPayUsing')} ^'),
                              trailing: Text(
                                _finalPayable == 0
                                    ? s.get('lblWallet')
                                    : (_paymentSelectionMethod == 1
                                        ? s.get('lblSantimPay')
                                        : 'WeBirr'),
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.darkBlue),
                              ),
                              onTap: _finalPayable == 0
                                  ? null
                                  : () async {
                                      await showModalBottomSheet<void>(
                                        context: context,
                                        builder: (ctx) => Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            ListTile(
                                              title: Text(s.get('lblSantimPay')),
                                              onTap: () {
                                                setState(() =>
                                                    _paymentSelectionMethod =
                                                        1);
                                                Navigator.of(ctx).pop();
                                              },
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                            ),
                            const Divider(),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(s.get('lblConsultationFee')),
                                Text('ETB ${_totalPrice.round()}'),
                              ],
                            ),
                            if (_useWallet) ...[
                              const SizedBox(height: 4),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(s.get('lblWalletAmount')),
                                  Text(
                                      '- ETB ${(_totalPrice.round() - _finalPayable).clamp(0, _totalPrice.round())}'),
                                ],
                              ),
                            ],
                            const Divider(),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(s.get('lblTotalPayable'),
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold)),
                                Text(
                                  'ETB $_finalPayable',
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
                  const SizedBox(height: 16),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.darkBlue,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onPressed: _payNow,
                    child: Text(_purchasedPlanLabId != 0 || _finalPayable == 0
                        ? s.get('lblBookNow')
                        : s.get('lblPayNow')),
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
