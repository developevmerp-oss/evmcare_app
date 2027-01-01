import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/services/notification_service.dart';
import '../../core/storage/app_preferences.dart';
import '../../core/utils/date_time_utils.dart';
import '../../core/widgets/circular_loader.dart';
import '../../core/widgets/common_widgets.dart';
import 'appointment_filter_screen.dart';
import 'appointment_reports_screen.dart';
import 'bank_list_screen.dart';

/// Exact port of Android `Fragment_Institute_Appointment_List.java`.
class InstituteAppointmentListScreen extends StatefulWidget {
  final VoidCallback onMenuPressed;
  const InstituteAppointmentListScreen({super.key, required this.onMenuPressed});

  @override
  State<InstituteAppointmentListScreen> createState() =>
      _InstituteAppointmentListScreenState();
}

class _InstituteAppointmentListScreenState
    extends State<InstituteAppointmentListScreen> {
  final List<Map<String, dynamic>> _items = [];
  final Set<int> _openClaimIds = {};
  int _status = 0; // 0=Scheduled, 1=Completed/Cancelled, -1=Missed
  int _approved = 2;
  int _closed = 2;
  int? _pendingNotifFallbackStatus;
  int _pendingNotifFallbackApproved = 2;
  String _filterProviderType = '4,5';
  int _showFamilyBookings = 0;

  Map<String, dynamic>? _filterBundle;
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = false;
  int _currentPage = 1;
  int _loadRequestSeq = 0;

  @override
  void initState() {
    super.initState();
    final prefs = AppPreferences.instance;
    final notifType = prefs.firebaseNotificationType;
    var notifTitle = prefs.firebaseNotificationTitle;
    if (notifTitle.isEmpty && notifType.isNotEmpty) {
      notifTitle = NotificationService.getDialogTitle(notifType);
    }

    if (notifType.isNotEmpty) {
      if (notifType.contains('Confirmed')) {
        _status = 0;
        _approved = 2;
        _closed = 2;
      } else if (notifType.contains('Cancelled') ||
          notifType.contains('Missed')) {
        _status = 0;
        _approved = 2;
        _closed = 2;
        _pendingNotifFallbackStatus = 1;
        _pendingNotifFallbackApproved = 0;
      } else if (notifType.contains('Completed')) {
        _status = 1;
        _approved = 1;
        _closed = 2;
      }
      if (notifTitle.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _showNotificationDialog(notifTitle);
        });
      } else {
        prefs.remove('FirebaseNotificationType');
        prefs.remove('FirebaseNotificationTitle');
      }
    }
    _loadAppointments(isFirstLoad: true);
  }

  void _showNotificationDialog(String message) {
    final s = AppStrings.of(context);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              AppPreferences.instance.remove('FirebaseNotificationType');
              AppPreferences.instance.remove('FirebaseNotificationTitle');
              _loadAppointments(isFirstLoad: true);
            },
            child: Text(s.get('lblYes')),
          ),
        ],
      ),
    );
  }

  Future<void> _loadAppointments({required bool isFirstLoad}) async {
    if (!isFirstLoad && (_loadingMore || !_hasMore || _loading)) return;
    final reqId = ++_loadRequestSeq;
    if (isFirstLoad) {
      setState(() {
        _loading = true;
        _loadingMore = false;
        _currentPage = 1;
        _items.clear();
      });
    } else {
      setState(() {
        _loadingMore = true;
        _currentPage++;
      });
    }

    final body = <String, dynamic>{
      'status': _status,
      if (_approved != 2) 'approved': _approved,
      if (_closed != 2) 'closed': _closed,
      'filter_provider_type': _filterProviderType,
      'page_no': _currentPage,
      'show_family_bookings': _showFamilyBookings,
    };

    if (_filterBundle != null) {
      final sDate = _filterBundle!['filter_slot_date_start']?.toString() ?? '';
      final eDate = _filterBundle!['filter_slot_date_end']?.toString() ?? '';
      final name = _filterBundle!['NameOfAll']?.toString() ?? '';
      if (sDate.isNotEmpty) body['filter_start_date'] = sDate;
      if (eDate.isNotEmpty) body['filter_end_date'] = eDate;
      if (name.isNotEmpty) body['filter_provider_name'] = name;
    }

    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.appointmentListForAll,
        body: body,
      );
      if (!mounted || reqId != _loadRequestSeq) return;
      final list = res is List
          ? res.map((e) => Map<String, dynamic>.from(e as Map)).toList()
          : <Map<String, dynamic>>[];
      final existingIds = isFirstLoad
          ? <String>{}
          : _items
              .map((e) => e['id']?.toString() ?? '')
              .where((id) => id.isNotEmpty)
              .toSet();
      final uniqueList = <Map<String, dynamic>>[];
      for (final item in list) {
        final itemId = item['id']?.toString() ?? '';
        if (itemId.isEmpty || existingIds.add(itemId)) {
          uniqueList.add(item);
        }
      }
      setState(() {
        if (isFirstLoad) _items.clear();
        _items.addAll(uniqueList);
        _hasMore = list.length >= 10 && (isFirstLoad || uniqueList.isNotEmpty);
        _loading = false;
        _loadingMore = false;
      });
      if (isFirstLoad && _pendingNotifFallbackStatus != null) {
        final fbStatus = _pendingNotifFallbackStatus!;
        final fbApproved = _pendingNotifFallbackApproved;
        _pendingNotifFallbackStatus = null;
        if (_status == 0 && !_items.any(_isApptClaimable)) {
          setState(() {
            _status = fbStatus;
            _approved = fbApproved;
            _closed = 2;
          });
          await _loadAppointments(isFirstLoad: true);
          return;
        }
      }
    } catch (_) {
      if (mounted && reqId == _loadRequestSeq) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  bool _isApptClaimable(Map<String, dynamic> item) {
    final status = int.tryParse(item['status']?.toString() ?? '0') ?? 0;
    final paymentStatus =
        int.tryParse(item['payment_status']?.toString() ?? '0') ?? 0;
    return (status == -2 || status == -3 || status == -4 || status == -6) &&
        paymentStatus == 1;
  }

  bool _willHaveClaimRefund(Map<String, dynamic> item) {
    final paymentStatus =
        int.tryParse(item['payment_status']?.toString() ?? '0') ?? 0;
    final paidAmount = double.tryParse(
          (item['total_amount'] ?? item['payment_amount'] ?? '0').toString(),
        ) ??
        0;
    return paymentStatus == 1 && paidAmount > 0;
  }

  Future<void> _cancelAppointment(Map<String, dynamic> appt) async {
    final s = AppStrings.of(context);
    LoadingDialog.show(context, s.get('lblPleaseWait'));
    List<Map<String, dynamic>> reasons = [];
    try {
      final res = await ApiClient.instance
          .get(ApiEndpoints.reasonList, paramString: 'type=5');
      if (res is List) {
        reasons = res.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      }
    } catch (_) {}
    if (!mounted) return;
    LoadingDialog.hide(context);

    String selectedReason = s.get('lblSelectReason');
    final reasonItems = <String>[
      s.get('lblSelectReason'),
      ...reasons
          .map((r) => r['text']?.toString() ?? '')
          .where((t) => t.isNotEmpty),
    ];

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(s.get('lblCancelAppointment')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(s.get('lblAreYouSureToCancelAppointment')),
              const SizedBox(height: 10),
              if (reasons.isNotEmpty)
                DropdownButtonFormField<String>(
                  value: selectedReason,
                  isExpanded: true,
                  items: reasonItems
                      .map((r) => DropdownMenuItem(
                            value: r,
                            child: Text(r),
                          ))
                      .toList(),
                  onChanged: (v) =>
                      setS(() => selectedReason = v ?? s.get('lblSelectReason')),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(s.get('lblCancel')),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(s.get('lblYes')),
            ),
          ],
        ),
      ),
    );
    if (confirm != true || !mounted) return;

    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      await ApiClient.instance.post(
        ApiEndpoints.appointmentCancelForAll,
        body: {
          'id': appt['id'],
          'slot_id': appt['slot_id'],
          'reason_for_cancellation': selectedReason,
        },
      );
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, s.get('lblAppointmentCancelledSuccessfully'));
      final apptId = appt['id']?.toString();
      if (_willHaveClaimRefund(appt)) {
        _pendingNotifFallbackStatus = null;
        setState(() {
          _status = 0;
          _approved = 2;
          _closed = 2;
        });
        await _loadAppointments(isFirstLoad: true);
        if (!mounted) return;
        final stillInScheduled =
            _items.any((e) => e['id']?.toString() == apptId);
        if (!stillInScheduled) {
          setState(() {
            _status = 1;
            _approved = 0;
            _closed = 2;
          });
          await _loadAppointments(isFirstLoad: true);
        }
      } else {
        _pendingNotifFallbackStatus = null;
        setState(() {
          _status = 1;
          _approved = 0;
          _closed = 2;
        });
        await _loadAppointments(isFirstLoad: true);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.jsonBody?['msg']?.toString() ?? e.message);
    }
  }

  Future<void> _refundToWallet(int id, int status) async {
    final s = AppStrings.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(s.get('lblAreYouSureRefundToWallet')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(s.get('lblCancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(s.get('lblYes')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      final res = await ApiClient.instance
          .post(ApiEndpoints.refundToWallet, body: {'id': id});
      if (!mounted) return;
      LoadingDialog.hide(context);
      if (res is Map && res['response_code']?.toString() == '200') {
        final msg = (status == -3 || status == -4)
            ? s.get('lblRefundToWalletCancelled')
            : s.get('lblRefundToWalletMissed');
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            content: Text(msg),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(s.get('lblOk')),
              ),
            ],
          ),
        );
        setState(() {
          _status = 1;
          _approved = 0;
          _closed = 2;
        });
        _loadAppointments(isFirstLoad: true);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final statusIdx = _status == 0 ? 0 : (_approved == 1 ? 1 : 2);

    Widget iconTab(String activeAsset, String inactiveAsset, String label,
        bool selected, VoidCallback onTap) {
      return Expanded(
        child: InkWell(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: selected ? AppColors.blue : Colors.transparent,
                  width: 2,
                ),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  selected ? activeAsset : inactiveAsset,
                  width: 44,
                  height: 34,
                  fit: BoxFit.contain,
                ),
                const SizedBox(height: 3),
                Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                    color: selected ? AppColors.lblBlue : AppColors.greyDark,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          const EvmPlusRedWatermark(),
          Column(
            children: [
              EvmAppHeader(
                title: s.get('InstituteAppointment'),
                onMenu: widget.onMenuPressed,
                actions: [
                  InkWell(
                    onTap: () async {
                      final res = await Navigator.of(context)
                          .push<Map<String, dynamic>>(
                        MaterialPageRoute(
                          builder: (_) => AppointmentFilterScreen(
                            isProfessional: false,
                            existingFilter: _filterBundle,
                          ),
                        ),
                      );
                      if (res != null) {
                        setState(() {
                          _filterBundle = res['_clear'] == true ? null : res;
                        });
                        _loadAppointments(isFirstLoad: true);
                      }
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      width: 36,
                      height: 36,
                      margin: const EdgeInsets.only(right: 6),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.filter_alt_outlined,
                          color: AppColors.blue,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              Container(
                color: Colors.white,
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                child: Column(
                  children: [
                    SegmentedControlRow(
                      labels: [
                        s.get('schedule'),
                        s.get('completed'),
                        s.get('cancelled'),
                      ],
                      selectedIndex: statusIdx,
                      onChanged: (idx) {
                        setState(() {
                          if (idx == 0) {
                            _status = 0;
                            _approved = 2;
                            _closed = 2;
                          } else if (idx == 1) {
                            _status = 1;
                            _approved = 1;
                            _closed = 2;
                          } else {
                            _status = 1;
                            _approved = 0;
                            _closed = 2;
                          }
                        });
                        _loadAppointments(isFirstLoad: true);
                      },
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        iconTab(
                          'assets/images/diagnostics_all_active.png',
                          'assets/images/diagnostics_all_inactive.png',
                          s.get('lblAll'),
                          _filterProviderType == '4,5',
                          () {
                            setState(() => _filterProviderType = '4,5');
                            _loadAppointments(isFirstLoad: true);
                          },
                        ),
                        iconTab(
                          'assets/images/laboratory_selection_active.png',
                          'assets/images/laboratory_selection_inactive.png',
                          s.get('lblDashboardLaboratoryCenters'),
                          _filterProviderType == '4',
                          () {
                            setState(() => _filterProviderType = '4');
                            _loadAppointments(isFirstLoad: true);
                          },
                        ),
                        iconTab(
                          'assets/images/imaging_selection_active.png',
                          'assets/images/imaging_selection_inactive.png',
                          s.get('lblDashboardImagingCenters'),
                          _filterProviderType == '5',
                          () {
                            setState(() => _filterProviderType = '5');
                            _loadAppointments(isFirstLoad: true);
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SegmentedControlRow(
                      labels: [
                        s.get('lblMyBookings'),
                        s.get('lblFamilyBooking'),
                      ],
                      selectedIndex: _showFamilyBookings,
                      onChanged: (idx) {
                        setState(() => _showFamilyBookings = idx);
                        _loadAppointments(isFirstLoad: true);
                      },
                    ),
                  ],
                ),
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () => _loadAppointments(isFirstLoad: true),
                  child: _loading
                      ? const EvmShimmerList(count: 6, height: 145)
                      : _items.isEmpty
                          ? ListView(
                              children: [
                                const SizedBox(height: 100),
                                Center(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 20),
                                    child: Text(
                                      s.get('lblAppointmentNotFound'),
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontFamily: 'Montserrat',
                                        fontSize:
                                            MediaQuery.sizeOf(context).width <
                                                    360
                                                ? 13
                                                : 14,
                                        color: AppColors.greyDark,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : EvmInfiniteScrollListener(
                              hasMore: _hasMore,
                              isLoading: _loadingMore,
                              onLoadMore: () =>
                                  _loadAppointments(isFirstLoad: false),
                              child: ListView.builder(
                                padding: EdgeInsets.fromLTRB(
                                  12,
                                  12,
                                  12,
                                  MediaQuery.paddingOf(context).bottom + 14,
                                ),
                                itemCount:
                                    _items.length + (_loadingMore ? 1 : 0),
                                itemBuilder: (_, i) {
                                  if (i == _items.length) {
                                    return const EvmLoadMoreShimmer();
                                  }

                                final item = _items[i];
                                final id = int.tryParse(
                                        item['id']?.toString() ?? '0') ??
                                    0;
                                final slotId = int.tryParse(
                                        item['slot_id']?.toString() ?? '0') ??
                                    0;
                                final pType = int.tryParse(
                                        item['provider_type']?.toString() ??
                                            '4') ??
                                    4;
                                final providerId = int.tryParse(
                                        item['provider_id']?.toString() ??
                                            '0') ??
                                    0;
                                final status = int.tryParse(
                                        item['status']?.toString() ?? '0') ??
                                    0;
                                final approved = int.tryParse(
                                        item['approved']?.toString() ?? '0') ??
                                    0;
                                final paymentStatus = int.tryParse(
                                        item['payment_status']?.toString() ??
                                            '0') ??
                                    0;
                                final isImaging = pType == 5 ||
                                    item['provider_type_title']?.toString() ==
                                        'imagingcenter';
                                final formattedDate =
                                    DateTimeUtils.formatAppointmentDateTime(
                                        item['slot_date']?.toString());
                                final geo =
                                    item['geo_location']?.toString() ?? '';

                                final showCancel = status == 0 &&
                                    (approved == 0 || approved == 1);
                                final showReports =
                                    status == 1 && approved == 1;
                                final showClaim = (status == -2 ||
                                        status == -3 ||
                                        status == -4 ||
                                        status == -6) &&
                                    paymentStatus == 1;
                                final claimOpen = _openClaimIds.contains(id);
                                final isMembership = (int.tryParse(item[
                                                    'membership_plan_purchased_id']
                                                ?.toString() ??
                                            '0') ??
                                        0) !=
                                        0 ||
                                    (item['is_membership']?.toString() ??
                                            '0') ==
                                        '1';
                                final providerTypeLabel = isImaging
                                    ? s.get('lblImagingCenter')
                                    : s.get('lblLaboratoryCenter');
                                final cancelReason =
                                    item['reason_for_cancellation']
                                            ?.toString() ??
                                        '';
                                final patientName =
                                    item['patient_name']?.toString() ?? '';
                                final rawAddr = (item['provider_address']
                                            ?.toString() ??
                                        '')
                                    .trim()
                                    .replaceAll(RegExp(r',+$'), '');
                                final providerAddr = [
                                  rawAddr,
                                  item['provider_city']?.toString().trim(),
                                  item['provider_region']?.toString().trim(),
                                  item['provider_country']?.toString().trim(),
                                ]
                                    .where((e) =>
                                        e != null &&
                                        e.isNotEmpty &&
                                        e.toLowerCase() != 'null')
                                    .join(', ');

                                String? statusBadge;
                                Color statusBadgeColor = AppColors.blue;
                                if (status == 0 && approved == 0) {
                                  statusBadge = s.get('lblPending');
                                  statusBadgeColor = AppColors.red;
                                } else if (status == 0 && approved == 1) {
                                  statusBadge = s.get('lblConfirmed');
                                  statusBadgeColor = AppColors.blue;
                                }

                                String? statusBanner;
                                if (status == -1) {
                                  statusBanner =
                                      '${s.get('lblMissedAppointmentMarkedBy')} $providerTypeLabel ${s.get('lblNotEligibleForRefund')}';
                                } else if (status == -2) {
                                  statusBanner =
                                      '$providerTypeLabel ${s.get('lblMissedAppointmentMarkedByYou')}';
                                } else if (status == -4) {
                                  statusBanner =
                                      '${s.get('lblYouHaveCancelledThe')} $providerTypeLabel ${s.get('lblAppointment')}';
                                } else if (status == -3) {
                                  statusBanner =
                                      '$providerTypeLabel ${s.get('lblHasCancelledAppointment')}';
                                } else if (status == -5) {
                                  statusBanner =
                                      s.get('lblSystemMarkedAsMissed');
                                } else if (status == -6) {
                                  statusBanner =
                                      '$providerTypeLabel ${s.get('lblDidNotConfirmMissed')}';
                                }

                                String? refundBanner;
                                final refundType =
                                    item['refund_type']?.toString() ?? '';
                                final refundBankName =
                                    item['refund_bank_name']?.toString() ?? '';
                                final refundAccNo =
                                    item['refund_account_number']?.toString() ??
                                        '';
                                if (paymentStatus == -1 ||
                                    paymentStatus == -2) {
                                  if (refundType == '1') {
                                    final masked = refundAccNo.length > 4
                                        ? '${'x' * (refundAccNo.length - 4)}${refundAccNo.substring(refundAccNo.length - 4)}'
                                        : refundAccNo;
                                    final stateStr = paymentStatus == -1
                                        ? s.get('lblPending')
                                        : s.get('lblSuccess');
                                    refundBanner =
                                        '${s.get('lblRefundTo')} $refundBankName ${s.get('lblBankAcc')} : $masked ($stateStr)';
                                  } else if (refundType == '2') {
                                    refundBanner =
                                        s.get('lblRefundToWalletSuccess');
                                  }
                                }

                                return Padding(
                                  padding: const EdgeInsets.only(
                                      top: 10, bottom: 10),
                                  child: Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      EvmCard(
                                        margin: const EdgeInsets.only(top: 10),
                                        padding: EdgeInsets.fromLTRB(
                                          MediaQuery.sizeOf(context).width < 360
                                              ? 12
                                              : 14,
                                          MediaQuery.sizeOf(context).width < 360
                                              ? 28
                                              : 30,
                                          MediaQuery.sizeOf(context).width < 360
                                              ? 12
                                              : 14,
                                          14,
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                ClipRRect(
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                  child: AuthNetworkImage(
                                                    endpoint: isImaging
                                                        ? ApiEndpoints
                                                            .imagingProfilePic
                                                        : ApiEndpoints
                                                            .laboratoryProfilePic,
                                                    queryParams: {
                                                      'userId': providerId,
                                                      'docType': 'StorePic',
                                                    },
                                                    placeholderAsset: isImaging
                                                        ? 'assets/images/imaging_profile.png'
                                                        : 'assets/images/laboratory_profile.png',
                                                    width: 95,
                                                    height: 100,
                                                    circular: false,
                                                  ),
                                                ),
                                                const SizedBox(width: 10),
                                                const DashedDividerVertical(
                                                    height: 100),
                                                const SizedBox(width: 10),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        item['provider_name']
                                                                ?.toString() ??
                                                            '',
                                                        style: const TextStyle(
                                                          fontFamily:
                                                              'Montserrat',
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          fontSize: 15,
                                                          color: AppColors.blue,
                                                        ),
                                                      ),
                                                      const SizedBox(height: 4),
                                                      Row(
                                                        children: [
                                                          CircleIconBadge(
                                                            icon: Icons
                                                                .payments_outlined,
                                                            size: MediaQuery.sizeOf(context).width < 360
                                                                ? 18
                                                                : 20,
                                                            iconSize: MediaQuery.sizeOf(context).width < 360
                                                                ? 11
                                                                : 12,
                                                          ),
                                                          const SizedBox(
                                                              width: 5),
                                                          Expanded(
                                                            child: Text(
                                                              '${s.get('lblConsultationFees')}: ${s.get('lblETB')} ${DateTimeUtils.formatAmount(item['total_amount'], oneDecimal: true)}',
                                                              style:
                                                                  const TextStyle(
                                                                fontFamily:
                                                                    'Montserrat',
                                                                fontSize: 12,
                                                                color: AppColors
                                                                    .primary,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w600,
                                                              ),
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                      const SizedBox(height: 5),
                                                      Row(
                                                        children: [
                                                          const CircleIconBadge(
                                                            asset:
                                                                'assets/images/ic_calendar_tool.png',
                                                            fallbackIcon: Icons
                                                                .calendar_today,
                                                            size: 20,
                                                            iconSize: 12,
                                                          ),
                                                          const SizedBox(
                                                              width: 5),
                                                          Expanded(
                                                            child: Text(
                                                              formattedDate,
                                                              style:
                                                                  const TextStyle(
                                                                fontFamily:
                                                                    'Montserrat',
                                                                fontSize: 12,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w600,
                                                                color: AppColors
                                                                    .primary,
                                                              ),
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                            if (providerAddr.isNotEmpty &&
                                                providerAddr != 'null') ...[
                                              const SizedBox(height: 8),
                                              const Divider(
                                                height: 1,
                                                color: AppColors.cardStroke,
                                              ),
                                              Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        vertical: 6),
                                                child: InkWell(
                                                  onTap: (geo.isNotEmpty &&
                                                          geo != 'null')
                                                      ? () {
                                                          final parts =
                                                              geo.split(',');
                                                          if (parts.length ==
                                                              2) {
                                                            launchUrl(
                                                              Uri.parse(
                                                                  'https://maps.google.com/?q=${parts[0].trim()},${parts[1].trim()}'),
                                                              mode: LaunchMode
                                                                  .externalApplication,
                                                            );
                                                          }
                                                        }
                                                      : null,
                                                  child: Row(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      const CircleIconBadge(
                                                        asset:
                                                            'assets/images/ic_location_blue.png',
                                                        fallbackIcon:
                                                            Icons.location_on,
                                                        size: 20,
                                                        iconSize: 12,
                                                      ),
                                                      const SizedBox(width: 6),
                                                      Expanded(
                                                        child: Text(
                                                          providerAddr,
                                                          style: TextStyle(
                                                            fontFamily:
                                                                'Montserrat',
                                                            fontSize: MediaQuery
                                                                        .sizeOf(
                                                                            context)
                                                                    .width <
                                                                360
                                                                ? 11.5
                                                                : 12,
                                                            color: AppColors
                                                                .primary,
                                                            fontWeight:
                                                                FontWeight.w600,
                                                          ),
                                                        ),
                                                      ),
                                                      if (geo.isNotEmpty &&
                                                          geo != 'null') ...[
                                                        const SizedBox(
                                                            width: 6),
                                                        Image.asset(
                                                          'assets/images/map.png',
                                                          width: 18,
                                                          height: 18,
                                                          errorBuilder: (_, __,
                                                                  ___) =>
                                                              const Icon(
                                                                  Icons.map,
                                                                  size: 18,
                                                                  color: AppColors
                                                                      .red),
                                                        ),
                                                      ],
                                                    ],
                                                  ),
                                                ),
                                              ),
                                              const Divider(
                                                height: 1,
                                                color: AppColors.cardStroke,
                                              ),
                                            ],
                                            if (cancelReason.isNotEmpty &&
                                                cancelReason != 'null') ...[
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                    top: 8, bottom: 5),
                                                child: Text(
                                                  '${s.get('lblReason')} - $cancelReason',
                                                  style: const TextStyle(
                                                    fontFamily: 'Montserrat',
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w600,
                                                    color: AppColors.primary,
                                                  ),
                                                ),
                                              ),
                                              const Divider(
                                                height: 1,
                                                color: AppColors.cardStroke,
                                              ),
                                            ],
                                            if (_showFamilyBookings == 1 &&
                                                patientName.isNotEmpty &&
                                                patientName != 'null') ...[
                                              Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        vertical: 6),
                                                child: Text(
                                                  '${s.get('lblBookedFor')}: $patientName',
                                                  style: const TextStyle(
                                                    fontFamily: 'Montserrat',
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w600,
                                                    color: AppColors.primary,
                                                  ),
                                                ),
                                              ),
                                              const Divider(
                                                height: 1,
                                                color: AppColors.cardStroke,
                                              ),
                                            ],
                                            const SizedBox(height: 10),
                                            Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment
                                                      .spaceBetween,
                                              children: [
                                                Text(
                                                  s.get('lblInPersonVisit'),
                                                  style: const TextStyle(
                                                    fontFamily: 'Montserrat',
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.bold,
                                                    color: AppColors.red,
                                                  ),
                                                ),
                                                if (statusBadge != null)
                                                  Text(
                                                    statusBadge,
                                                    style: TextStyle(
                                                      fontFamily: 'Montserrat',
                                                      color: statusBadgeColor,
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                  ),
                                              ],
                                            ),
                                            if (isMembership)
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                    top: 8),
                                                child: Text(
                                                  s.get(
                                                      'lblBookedviaHealthcarePlan'),
                                                  style: const TextStyle(
                                                    fontFamily: 'Montserrat',
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.bold,
                                                    color: AppColors.lblBlue,
                                                  ),
                                                ),
                                              ),
                                            if (statusBanner != null)
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                    top: 8),
                                                child: Text(
                                                  statusBanner,
                                                  style: const TextStyle(
                                                    fontFamily: 'Montserrat',
                                                    color: AppColors.red,
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ),
                                            if (refundBanner != null)
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                    top: 8),
                                                child: Text(
                                                  refundBanner,
                                                  style: const TextStyle(
                                                    fontFamily: 'Montserrat',
                                                    color: AppColors.lblBlue,
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ),
                                            if (showCancel) ...[
                                              const SizedBox(height: 10),
                                              SizedBox(
                                                width: double.infinity,
                                                height: MediaQuery.sizeOf(
                                                                context)
                                                            .width <
                                                        360
                                                    ? 38
                                                    : 40,
                                                child: ElevatedButton(
                                                  style:
                                                      ElevatedButton.styleFrom(
                                                    backgroundColor:
                                                        AppColors.red,
                                                    foregroundColor:
                                                        Colors.white,
                                                    elevation: 0,
                                                    shape:
                                                        RoundedRectangleBorder(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              8),
                                                    ),
                                                  ),
                                                  onPressed: () =>
                                                      _cancelAppointment(item),
                                                  child: Text(
                                                    s
                                                        .get(
                                                            'lblCancelAppointment')
                                                        .toUpperCase(),
                                                    style: TextStyle(
                                                      fontFamily: 'Montserrat',
                                                      fontSize:
                                                          MediaQuery.sizeOf(
                                                                          context)
                                                                      .width <
                                                                  360
                                                              ? 11
                                                              : 12,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                            if (showReports) ...[
                                              const SizedBox(height: 10),
                                              EvmGradientButton(
                                                text: s.get(isImaging
                                                    ? 'lblViewImagineCenterReports'
                                                    : 'lblViewLabReports'),
                                                uppercase: true,
                                                height: 38,
                                                onPressed: () {
                                                  Navigator.of(context).push(
                                                    MaterialPageRoute(
                                                      builder: (_) =>
                                                          AppointmentReportsScreen(
                                                        isImaging: isImaging,
                                                        args: {
                                                          'id': id,
                                                          'laboratory_id':
                                                              providerId,
                                                          'imaging_center_id':
                                                              providerId,
                                                          'laboratory_name': item[
                                                              'provider_name'],
                                                          'imagingcenter_name':
                                                              item[
                                                                  'provider_name'],
                                                          'location': item[
                                                              'provider_address'],
                                                          'amount': item[
                                                              'total_amount'],
                                                          'slot_date':
                                                              item['slot_date'],
                                                          'ViewLabReportTitle':
                                                              s.get(
                                                                  'lblReports'),
                                                        },
                                                      ),
                                                    ),
                                                  );
                                                },
                                              ),
                                            ],
                                            if (showClaim) ...[
                                              const SizedBox(height: 10),
                                              EvmGradientButton(
                                                text: s.get('lblClaimRefund'),
                                                uppercase: true,
                                                height: 38,
                                                onPressed: () {
                                                  setState(() {
                                                    if (claimOpen) {
                                                      _openClaimIds.remove(id);
                                                    } else {
                                                      _openClaimIds.add(id);
                                                    }
                                                  });
                                                },
                                              ),
                                            ],
                                            if (showClaim && claimOpen) ...[
                                              const SizedBox(height: 10),
                                              Text(
                                                s.get('lblRequestForRefund'),
                                                style: const TextStyle(
                                                  fontFamily: 'Montserrat',
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.bold,
                                                  color: AppColors.lblBlue,
                                                ),
                                              ),
                                              const SizedBox(height: 5),
                                              const Divider(
                                                height: 1,
                                                color: AppColors
                                                    .lightGreyDashboard,
                                              ),
                                              const SizedBox(height: 6),
                                              IntrinsicHeight(
                                                child: Row(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment
                                                          .stretch,
                                                  children: [
                                                  Expanded(
                                                    child: EvmGradientButton(
                                                      height: 44,
                                                      text:
                                                          '${s.get('lblRefundToWallet')}\n(${s.get('lblInstantRefund')})',
                                                      onPressed: () =>
                                                          _refundToWallet(
                                                              id, status),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Expanded(
                                                    child: EvmGradientButton(
                                                      height: 44,
                                                      text:
                                                          '${s.get('lblRefundToBank')}\n(${s.get('lblWithin7Days')})',
                                                      onPressed: () async {
                                                        final done =
                                                            await Navigator.of(
                                                                    context)
                                                                .push<bool>(
                                                          MaterialPageRoute(
                                                            builder: (_) =>
                                                                BankListScreen(
                                                              refundBundle: {
                                                                'id': id,
                                                                'slot_id':
                                                                    slotId,
                                                                'type': pType,
                                                                'status':
                                                                    status,
                                                              },
                                                            ),
                                                          ),
                                                        );
                                                        if (done == true) {
                                                          setState(() {
                                                            _status = 1;
                                                            _approved = 0;
                                                            _closed = 2;
                                                          });
                                                          _loadAppointments(
                                                              isFirstLoad:
                                                                  true);
                                                        }
                                                      },
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                      Positioned(
                                        top: -2,
                                        left: MediaQuery.sizeOf(context).width <
                                                360
                                            ? 20
                                            : 32,
                                        right:
                                            MediaQuery.sizeOf(context).width <
                                                    360
                                                ? 20
                                                : 32,
                                        child: EvmAppointmentTitlePill(
                                          title: providerTypeLabel,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
