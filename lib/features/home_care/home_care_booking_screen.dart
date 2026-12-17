import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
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
  int _walletId = 0;
  String _walletCountryName = '';
  bool _useWallet = false;
  double _finalPayable = 0;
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
    if (_countryId <= 0) _countryId = 1;
    _packagePrice =
        double.tryParse(b['package_price']?.toString() ?? '0') ?? 0;

    final now = DateTime.now();
    _displayDate = DateFormat('MM/dd/yyyy').format(now);
    _packageStartDate = DateFormat('yyyy-MM-dd').format(now);
    _finalPayable = _isComeFromSlotListPage ? 0 : _packagePrice;
    _paymentSelectionMethod = 1;

    _loadWallet();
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

  Future<void> _loadFamilies() async {
    try {
      final res =
          await ApiClient.instance.post(ApiEndpoints.familyList, body: {});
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
      final patientId =
          (_forFamily && _selectedFamilyPatientId != 0)
              ? _selectedFamilyPatientId
              : AppPreferences.instance.id;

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
    final walletDeduction =
        _useWallet ? (_packagePrice - _finalPayable).clamp(0, _packagePrice) : 0;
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
                title: _isComeFromSlotListPage
                    ? s.get('lblFreeVideoConsultation')
                    : s.get('lblHomeCareService'),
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
                                    Text(
                                      b['name']?.toString() ?? '',
                                      style: const TextStyle(
                                        fontFamily: 'Montserrat',
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                        color: AppColors.blue,
                                      ),
                                    ),
                                    if (!_isComeFromSlotListPage &&
                                        (b['package_name']?.toString() ?? '')
                                            .isNotEmpty) ...[
                                      const SizedBox(height: 3),
                                      Text(
                                        b['package_name'].toString(),
                                        style: const TextStyle(
                                          color: AppColors.lightBlue,
                                          fontWeight: FontWeight.w600,
                                        ),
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
                                                color: AppColors.greyDark,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                    const SizedBox(height: 12),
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
                              onChanged: (v) => setState(() {
                                _forFamily = false;
                                _selectedFamilyPatientId = 0;
                              }),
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
                                      child:
                                          Text(s.get('lblSelectFamilyMember'))),
                                  ..._families.map((f) {
                                    final pid = int.tryParse(
                                            f['patient_id']?.toString() ??
                                                '0') ??
                                        0;
                                    return DropdownMenuItem(
                                      value: pid,
                                      child: Text(
                                          '${f['patient'] ?? ''} - ${f['patient_relation'] ?? ''}'),
                                    );
                                  }),
                                ],
                          onChanged: (v) => setState(
                              () => _selectedFamilyPatientId = v ?? 0),
                        ),
                        const SizedBox(height: 12),
                      ],
                      if (!_isComeFromSlotListPage) ...[
                                      const SizedBox(height: 6),
                                      Text(
                                        '${s.get('lblPackagePrice')}: $curr ${DateTimeUtils.formatAmount(_packagePrice)}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: AppColors.blue,
                                        ),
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
                                        ? s.get('lblAppointmentDateTime')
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
                                        : _displayDate,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13.5,
                                      color: AppColors.blue,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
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
                              onChanged: (v) => setState(() {
                                _forFamily = false;
                                _selectedFamilyPatientId = 0;
                              }),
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
                                      child:
                                          Text(s.get('lblSelectFamilyMember'))),
                                  ..._families.map((f) {
                                    final pid = int.tryParse(
                                            f['patient_id']?.toString() ??
                                                '0') ??
                                        0;
                                    return DropdownMenuItem(
                                      value: pid,
                                      child: Text(
                                          '${f['patient'] ?? ''} - ${f['patient_relation'] ?? ''}'),
                                    );
                                  }),
                                ],
                          onChanged: (v) => setState(
                              () => _selectedFamilyPatientId = v ?? 0),
                        ),
                        const SizedBox(height: 12),
                      ],
                      if (!_isComeFromSlotListPage) ...[
                        const SizedBox(height: 12),
                        EvmCard(
                          padding: const EdgeInsets.all(14),
                          child: InkWell(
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
                            child: Row(
                              children: [
                                const CircleIconBadge(
                                  icon: Icons.timer,
                                  size: 28,
                                  iconSize: 15,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        s.get('lblStartDate'),
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.greyDark,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        _displayDate,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13.5,
                                          color: AppColors.blue,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Icon(Icons.edit_calendar,
                                    size: 18, color: AppColors.lightBlue),
                              ],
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
                                  const CircleIconBadge(
                                    icon: Icons.location_on,
                                    size: 26,
                                    iconSize: 14,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    s.get('lblAddress'),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13.5,
                                      color: AppColors.blue,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _addressCtrl,
                                maxLines: 2,
                                decoration: evmRoundedInputDecoration(
                                  hint: s.get('lblAddress'),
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
