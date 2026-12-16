import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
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

/// Exact port of Android `Fragment_Home_Care_Booking.java`.
class HomeCareBookingScreen extends StatefulWidget {
  final Map<String, dynamic> detailsBundle;
  final void Function(String destination, {Map<String, dynamic>? args})
      onNavigateDestination;

  const HomeCareBookingScreen({
    super.key,
    required this.detailsBundle,
    required this.onNavigateDestination,
  });

  @override
  State<HomeCareBookingScreen> createState() => _HomeCareBookingScreenState();
}

class _HomeCareBookingScreenState extends State<HomeCareBookingScreen> {
  final _addressCtrl = TextEditingController();

  late bool _isComeFromSlotListPage;
  late int _id; // slot id when from slot page, or package_id/institute_id
  late int _packageId;
  late int _countryId;
  late int _packagePrice;

  int _walletAmount = 0;
  int _walletId = 0;
  bool _useWallet = false;
  int _finalPayable = 0;
  int _paymentSelectionMethod = 1;

  bool _forFamily = false;
  List<Map<String, dynamic>> _families = [];
  int _selectedFamilyPatientId = 0;

  String _displayDate = '';
  String _packageStartDate = ''; // yyyy-MM-dd

  @override
  void initState() {
    super.initState();
    final b = widget.detailsBundle;
    _isComeFromSlotListPage = b['isComeFromSlotListPage'] == true;
    _id = int.tryParse(b['id']?.toString() ?? '0') ?? 0;
    _packageId = int.tryParse(b['package_id']?.toString() ?? '$_id') ?? _id;
    _countryId = int.tryParse(b['country_id']?.toString() ?? '1') ?? 1;
    _packagePrice = int.tryParse(b['package_price']?.toString() ?? '0') ?? 0;

    final now = DateTime.now();
    _displayDate = DateFormat('MM/dd/yyyy').format(now);
    _packageStartDate = DateFormat('yyyy-MM-dd').format(now);
    _finalPayable = _isComeFromSlotListPage ? 0 : _packagePrice;
    _paymentSelectionMethod = _countryId == 1 ? 1 : 3;

    if (!_isComeFromSlotListPage) {
      _loadWallet();
    }
  }

  @override
  void dispose() {
    _addressCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadWallet() async {
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.walletDetail,
        body: {'country_id': _countryId, 'patient_id': AppPreferences.instance.id},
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
    if (_isComeFromSlotListPage) {
      _finalPayable = 0;
      return;
    }
    _finalPayable = _useWallet
        ? (_packagePrice - _walletAmount).clamp(0, _packagePrice)
        : _packagePrice;
  }

  Future<void> _bookNow() async {
    final s = AppStrings.of(context);
    if (!_isComeFromSlotListPage && _addressCtrl.text.trim().isEmpty) {
      showToast(context, 'Please Enter Address');
      return;
    }

    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      final patientId =
          _forFamily && _selectedFamilyPatientId != 0
              ? _selectedFamilyPatientId
              : AppPreferences.instance.id;

      final dynamic res;
      if (_isComeFromSlotListPage) {
        res = await ApiClient.instance.post(
          ApiEndpoints.slotsBooking,
          body: {
            'slot_id': _id,
            'is_instant_consultation': 0,
            'test_category_ids': 0,
            'membership_plan_id': 0,
            'membership_plan_purchased_id': 0,
            'is_follow_up_booking': '',
            'reason_for_booking': 'Free Consultation',
            'reason_for_booking_detail': '',
            'provider_type': 6,
            'itemtype': 9,
            if (_useWallet) 'wallet_id': _walletId,
            'patient_id': patientId,
            'type': 1,
          },
        );
      } else {
        res = await ApiClient.instance.post(
          ApiEndpoints.homeCarePackageBooking,
          body: {
            'patient_address': _addressCtrl.text.trim(),
            'start_date': _packageStartDate,
            if (_useWallet) 'wallet_id': _walletId,
            'patient_id': patientId,
            'institute_package_id': _packageId,
          },
        );
      }
      if (!mounted) return;
      LoadingDialog.hide(context);

      if (res is Map &&
          int.tryParse(res['response_code']?.toString() ?? '0') == 200) {
        final obj = Map<String, dynamic>.from(res['obj'] as Map);
        final bookingId = int.tryParse(obj['id']?.toString() ?? '0') ?? 0;
        final instPkgId =
            int.tryParse(obj['institute_package_id']?.toString() ?? '0') ??
                _packageId;
        final txAmount =
            int.tryParse(obj['transaction_amount']?.toString() ?? '0') ?? 0;

        if (txAmount == 0) {
          final slotBoth = DateTimeUtils.formatAppointmentDateTime(
              widget.detailsBundle['slot_datetimeBoth']?.toString());
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => BookingStatusScreen(
                bookingBundle: {
                  'is_amount_0': true,
                  'status': 'success',
                  'appointment_date': _displayDate,
                  'type': 8,
                  'provider_name': widget.detailsBundle['package_name'] ??
                      widget.detailsBundle['name'],
                  'slot_datetimeBoth': slotBoth,
                  'isComeFromSlotListPage': _isComeFromSlotListPage,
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
            'item_type': 8,
            'item_name':
                widget.detailsBundle['package_name']?.toString() ?? 'HomeCare',
            'payment_gateway': gateway,
            'slot_booking_id': bookingId,
            'slot_id': instPkgId,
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
                  type: 8,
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
    final curr = _countryId == 1 ? s.get('lblETB') : s.get('lblUSD');

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          EvmAppHeader(
            title: _isComeFromSlotListPage
                ? s.get('lblFreeVideoConsultation')
                : s.get('lblHomeCareService'),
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
                          Text(
                            b['name']?.toString() ?? '',
                            style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: AppColors.primary),
                          ),
                          if (!_isComeFromSlotListPage)
                            Text(
                              b['package_name']?.toString() ?? '',
                              style: const TextStyle(color: AppColors.lightBlue),
                            )
                          else
                            Text(
                              DateTimeUtils.formatAppointmentDateTime(
                                  b['slot_datetimeBoth']?.toString()),
                            ),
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
                  if (!_isComeFromSlotListPage) ...[
                    const SizedBox(height: 12),
                    Card(
                      color: Colors.white,
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          children: [
                            ListTile(
                              title: Text(s.get('lblStartDate')),
                              trailing: Text(_displayDate,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.darkBlue)),
                              onTap: () async {
                                final now = DateTime.now();
                                final d = await showDatePicker(
                                  context: context,
                                  initialDate: now,
                                  firstDate:
                                      DateTime(now.year, now.month, now.day),
                                  lastDate: DateTime(now.year + 2),
                                );
                                if (d != null && mounted) {
                                  setState(() {
                                    _displayDate =
                                        DateFormat('MM/dd/yyyy').format(d);
                                    _packageStartDate =
                                        DateFormat('yyyy-MM-dd').format(d);
                                  });
                                }
                              },
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _addressCtrl,
                              maxLines: 2,
                              decoration: InputDecoration(
                                labelText: s.get('lblAddress'),
                                border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10)),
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
                          children: [
                            CheckboxListTile(
                              value: _useWallet,
                              onChanged: _walletAmount > 0
                                  ? (v) {
                                      setState(() {
                                        _useWallet = v ?? false;
                                        _recomputePayable();
                                      });
                                    }
                                  : null,
                              title: Text(
                                  '${s.get('lblUseWalletAmount')} ($curr $_walletAmount)'),
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(s.get('lblTotalPayable'),
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold)),
                                Text(
                                  '$curr $_finalPayable',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                      color: AppColors.green),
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
                    onPressed: _bookNow,
                    child: Text(_isComeFromSlotListPage || _finalPayable == 0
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
