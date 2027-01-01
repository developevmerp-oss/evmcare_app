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
  late double _packagePrice;

  double _walletAmount = 0;
  PlatformFeeBreakdown _platformFeeInfo = PlatformFeeBreakdown.zero;
  double get _platformFee =>
      (!_isComeFromSlotListPage &&
              _packagePrice > 0 &&
              _platformFeeInfo.platformFee > 0)
          ? _platformFeeInfo.platformFee
          : 0.0;
  int _walletId = 0;
  String _walletCountryName = '';
  bool _useWallet = false;
  double _finalPayable = 0;
  int _paymentSelectionMethod = 1;

  String _purchasingDate = '';
  String _startDisplayDate = '';
  String _packageStartDate = ''; // yyyy-MM-dd

  @override
  void initState() {
    super.initState();
    final b = widget.detailsBundle;
    _isComeFromSlotListPage = b['isComeFromSlotListPage'] == true;
    _id = int.tryParse(b['id']?.toString() ?? '0') ?? 0;
    _packageId = int.tryParse(b['package_id']?.toString() ?? '$_id') ?? _id;
    _countryId = int.tryParse(b['country_id']?.toString() ?? '1') ?? 1;
    if (_countryId <= 0) _countryId = 1;
    final rawPkgPrice = (b['package_price'] ?? b['price'] ?? '0')
        .toString()
        .replaceAll(',', '')
        .trim();
    _packagePrice = double.tryParse(rawPkgPrice) ?? 0;

    final now = DateTime.now();
    _purchasingDate = DateFormat('MM/dd/yyyy').format(now);
    _startDisplayDate = _purchasingDate;
    _packageStartDate = DateFormat('yyyy-MM-dd').format(now);
    _finalPayable = _isComeFromSlotListPage ? 0 : _packagePrice;
    _paymentSelectionMethod = 1;

    _loadWallet();
    _loadPlatformFee();
  }

  Future<void> _loadPlatformFee() async {
    final info = await PaymentService.instance.fetchPlatformFeeBreakdown();
    if (!mounted) return;
    setState(() {
      _platformFeeInfo = info;
      _recomputePayable();
    });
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

  void _recomputePayable() {
    if (_isComeFromSlotListPage) {
      _finalPayable = 0;
      return;
    }
    final total = _packagePrice + _platformFee;
    _finalPayable =
        _useWallet ? (total - _walletAmount).clamp(0, total) : total;
  }

  Future<void> _bookNow() async {
    final s = AppStrings.of(context);
    if (!_isComeFromSlotListPage && _addressCtrl.text.trim().isEmpty) {
      showToast(context, 'Please Enter Address');
      return;
    }
    if (!_isComeFromSlotListPage && _finalPayable > 0 && _countryId != 1) {
      showToast(context, s.get('lblPleaseSelectPaymentMethod'));
      return;
    }

    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      final patientId = AppPreferences.instance.id;

      final dynamic res;
      if (_isComeFromSlotListPage) {
        res = await ApiClient.instance.post(
          ApiEndpoints.slotsBooking,
          body: {
            'slot_id': _packageId,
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
            double.tryParse(obj['transaction_amount']?.toString() ?? '0') ?? 0;

        if (txAmount <= 0) {
          final slotBoth = DateTimeUtils.formatAppointmentDateTime(
              widget.detailsBundle['slot_datetimeBoth']?.toString());
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => BookingStatusScreen(
                bookingBundle: {
                  'is_amount_0': true,
                  'status': 'success',
                  'appointment_date': _startDisplayDate,
                  'type': 8,
                  'provider_name': _isComeFromSlotListPage
                      ? widget.detailsBundle['name']
                      : (widget.detailsBundle['package_name'] ??
                          widget.detailsBundle['name']),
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
        final gateway = _paymentSelectionMethod == 1 ? 'Santim' : 'WeBirr';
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

  Future<void> _showPaymentMethodSheet() async {
    if (_finalPayable == 0) return;
    await showEvmPaymentBottomSheet(
      context,
      showSantim: _countryId == 1,
      selectedMethod: _paymentSelectionMethod,
      onSelect: (m) => setState(() => _paymentSelectionMethod = m),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final b = widget.detailsBundle;
    final curr = _countryId == 1 ? s.get('lblETB') : s.get('lblUSD');
    final totalWithPlatform = _packagePrice + _platformFee;
    final walletDeduction = _useWallet
        ? (totalWithPlatform - _finalPayable).clamp(0, totalWithPlatform)
        : 0;
    final payTypeLabel = (_useWallet && _finalPayable == 0)
        ? s.get('lblWallet')
        : s.get('lblSantimPay');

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
                      EvmCard(
                        padding: EdgeInsets.zero,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(13),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                height: 200,
                                width: double.infinity,
                                child: AuthNetworkImage(
                                  endpoint: ApiEndpoints.homeCareProfilePic,
                                  queryParams: {
                                    'userId': b['institute_id'] ?? b['id'] ?? 0,
                                    'docType': 'InstitutePic',
                                  },
                                  placeholderAsset:
                                      'assets/images/homecare_default_profile_image.png',
                                  width: double.infinity,
                                  height: 200,
                                ),
                              ),
                              const Divider(
                                height: 1,
                                thickness: 1,
                                color: AppColors.cardStroke,
                              ),
                              Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (!_isComeFromSlotListPage &&
                                        (b['package_name']?.toString() ?? '')
                                            .isNotEmpty) ...[
                                      Text(
                                        b['package_name'].toString(),
                                        style: const TextStyle(
                                          fontFamily: 'Montserrat',
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                          color: AppColors.blue,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                    ],
                                    if (!_isComeFromSlotListPage &&
                                        (b['institute_subtype_name']
                                                    ?.toString() ??
                                                '')
                                            .isNotEmpty &&
                                        b['institute_subtype_name'].toString() !=
                                            'null') ...[
                                      Text(
                                        b['institute_subtype_name'].toString(),
                                        style: const TextStyle(
                                          fontFamily: 'Montserrat',
                                          fontWeight: FontWeight.w500,
                                          fontSize: 13,
                                          color: AppColors.lightBlue,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                    ],
                                    Row(
                                      children: [
                                        const CircleIconBadge(
                                          icon: Icons.home_outlined,
                                          size: 20,
                                          iconSize: 12,
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            b['name']?.toString() ?? '',
                                            style: const TextStyle(
                                              fontFamily: 'Montserrat',
                                              fontWeight: FontWeight.w600,
                                              fontSize: 13,
                                              color: AppColors.blue,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (!_isComeFromSlotListPage) ...[
                                      const SizedBox(height: 6),
                                      Row(
                                        children: [
                                          CircleIconBadge(
                                            icon: Icons.payments_outlined,
                                            size: MediaQuery.sizeOf(context).width < 360
                                                ? 18
                                                : 20,
                                            iconSize: MediaQuery.sizeOf(context).width < 360
                                                ? 11
                                                : 12,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            '$curr ${DateTimeUtils.formatAmount(_packagePrice)}',
                                            style: const TextStyle(
                                              fontFamily: 'Montserrat',
                                              fontWeight: FontWeight.w600,
                                              fontSize: 13,
                                              color: AppColors.blue,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                    if ((b['address']?.toString() ?? '')
                                            .isNotEmpty &&
                                        b['address'].toString() != 'null') ...[
                                      const SizedBox(height: 6),
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const CircleIconBadge(
                                            icon: Icons.location_on,
                                            size: 20,
                                            iconSize: 12,
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              b['address'].toString(),
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: AppColors.blue,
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
                      ),
                      const SizedBox(height: 12),
                      EvmCard(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            const CircleIconBadge(
                              icon: Icons.calendar_today,
                              size: 28,
                              iconSize: 15,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _isComeFromSlotListPage
                                        ? s.get('lblAppointmentDate')
                                        : s.get('lblPackagePurchasingDate'),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.greyDark,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _isComeFromSlotListPage
                                        ? DateTimeUtils
                                            .formatAppointmentDateTime(
                                                b['slot_datetimeBoth']
                                                    ?.toString())
                                        : _purchasingDate,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13.5,
                                      color: AppColors.lblBlue,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!_isComeFromSlotListPage) ...[
                        const SizedBox(height: 12),
                        EvmCard(
                          padding: const EdgeInsets.all(12),
                          child: TextField(
                            controller: _addressCtrl,
                            minLines: 4,
                            maxLines: 8,
                            decoration: InputDecoration(
                              border: InputBorder.none,
                              hintText: s.get('lblEnterAddress'),
                              hintStyle: const TextStyle(
                                color: AppColors.greyDark,
                                fontSize: 13,
                              ),
                              contentPadding: const EdgeInsets.all(4),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        EvmCard(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.timer_outlined,
                                      size: 18, color: AppColors.greyDark),
                                  const SizedBox(width: 6),
                                  Text(
                                    s.get('lblPackageStartDate'),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.greyDark,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              InkWell(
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
                                      _startDisplayDate =
                                          DateFormat('MM/dd/yyyy').format(d);
                                      _packageStartDate =
                                          DateFormat('yyyy-MM-dd').format(d);
                                    });
                                  }
                                },
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  height: 45,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                        color: const Color(0xFF233861),
                                        width: 1),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          _startDisplayDate,
                                          style: const TextStyle(
                                            fontSize: 13.5,
                                            color: AppColors.black,
                                          ),
                                        ),
                                      ),
                                      const Icon(Icons.calendar_month,
                                          size: 20, color: AppColors.blue),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        WalletSelectionCard(
                          countryLabel:
                              '${_walletCountryName.isNotEmpty ? _walletCountryName : (_countryId == 1 ? 'Ethiopia' : '')} ${s.get('lblWallet')}'
                                  .trim(),
                          walletAmount: _walletAmount,
                          currency: curr,
                          useWallet: _useWallet,
                          onChanged: (v) {
                            setState(() {
                              _useWallet = v;
                              _recomputePayable();
                            });
                          },
                        ),
                        const SizedBox(height: 12),
                        BillDetailsCard(
                          feeLabel: s.get('lblPackagePrice'),
                          feeAmount: _packagePrice,
                          platformFeeAmount: _platformFee,
                          platformFeeBase: _platformFee > 0
                              ? _platformFeeInfo.baseAmount
                              : 0,
                          platformFeeTax: _platformFee > 0
                              ? _platformFeeInfo.taxAmount
                              : 0,
                          platformFeeTaxPercentage: _platformFee > 0
                              ? _platformFeeInfo.taxPercentage
                              : 0,
                          usedWalletAmount: walletDeduction.toDouble(),
                          finalPayable: _finalPayable,
                          currency: curr,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              StickyPayBottomBar(
                paymentMethodLabel: payTypeLabel,
                finalPayable: _finalPayable,
                currency: curr,
                forceBookNow: _isComeFromSlotListPage,
                hidePayUsing: _isComeFromSlotListPage,
                onSelectPaymentMethod:
                    _finalPayable == 0 ? null : _showPaymentMethodSheet,
                onPayPressed: _bookNow,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
