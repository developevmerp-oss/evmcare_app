import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/services/chime_service.dart';
import '../../core/services/notification_service.dart';
import '../../core/storage/app_preferences.dart';
import '../../core/utils/date_time_utils.dart';
import '../../core/widgets/circular_loader.dart';
import '../../core/widgets/common_widgets.dart';
import 'appointment_details_screen.dart';
import 'appointment_filter_screen.dart';
import 'bank_list_screen.dart';
import 'grant_medical_access_screen.dart';

/// Exact port of Android `Fragment_Professional_Appointment_List.java`.
class ProfessionalAppointmentListScreen extends StatefulWidget {
  final VoidCallback onMenuPressed;
  final void Function(String destination, {Map<String, dynamic>? args})
  onNavigateDestination;

  const ProfessionalAppointmentListScreen({
    super.key,
    required this.onMenuPressed,
    required this.onNavigateDestination,
  });

  @override
  State<ProfessionalAppointmentListScreen> createState() =>
      _ProfessionalAppointmentListScreenState();
}

class _ProfessionalAppointmentListScreenState
    extends State<ProfessionalAppointmentListScreen>
    with WidgetsBindingObserver {
  final List<Map<String, dynamic>> _items = [];
  final Map<int, int> _timers = {};
  final Map<int, DateTime> _timerEnds = {};
  final Set<int> _openClaimIds = {};
  Timer? _ticker;
  Timer? _autoRefreshTimer;

  int _status = 0; // 0=Scheduled, 1=Completed/Cancelled, -1=Missed
  int _approved = 2; // 2=omitted, 1=Completed, 0=Cancelled
  int _closed = 2; // 2=omitted
  int _followUpNeeded = 0;
  int? _pendingNotifFallbackStatus;
  int _pendingNotifFallbackApproved = 2;
  String _filterProviderType = '1,2,3,6';
  String _showFamilyBookings = '0';
  int _followUpCount = 0;

  Map<String, dynamic>? _filterBundle;
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = false;
  int _currentPage = 1;
  int _loadRequestSeq = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final prefs = AppPreferences.instance;
    final savedFam = prefs.showFamilyBookings;
    if (savedFam == '1') _showFamilyBookings = '1';

    final notifType = prefs.firebaseNotificationType;
    var notifTitle = prefs.firebaseNotificationTitle;
    if (notifTitle.isEmpty && notifType.isNotEmpty) {
      notifTitle = NotificationService.getDialogTitle(notifType);
    }

    if (notifType.isNotEmpty) {
      if (notifType.contains('Confirmed') || notifType.contains('Joined')) {
        _status = 0;
        _approved = 2;
        _closed = 2;
        _followUpNeeded = 0;
      } else if (notifType.contains('Cancelled')) {
        // Start on Scheduled so claim-refund appointments are shown immediately;
        // if none are claimable in the API response, fallback to Cancelled.
        _status = 0;
        _approved = 2;
        _closed = 2;
        _followUpNeeded = 0;
        _pendingNotifFallbackStatus = 1;
        _pendingNotifFallbackApproved = 0;
      } else if (notifType.contains('Completed')) {
        _status = 1;
        _approved = 1;
        _closed = 2;
        _followUpNeeded = 0;
      } else if (notifType.contains('Missed')) {
        // Start on Scheduled so claim-refund appointments are shown immediately;
        // if none are claimable in the API response, fallback to Missed.
        _status = 0;
        _approved = 2;
        _closed = 2;
        _followUpNeeded = 0;
        _pendingNotifFallbackStatus = -1;
        _pendingNotifFallbackApproved = 2;
      }
      if (notifTitle.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _showNotificationDialog(notifTitle);
        });
      } else {
        prefs.remove('FirebaseNotificationType');
        prefs.remove('FirebaseNotificationTitle');
      }
    } else {
      final savedTab = prefs.getInt('SelectedRadioButtonId', -1);
      if (savedTab == 1) {
        _status = 1;
        _approved = 1;
        _closed = 2;
      } else if (savedTab == 2) {
        _status = 1;
        _approved = 0;
        _closed = 2;
      } else if (savedTab == 3) {
        _status = -1;
        _approved = 2;
        _closed = 2;
      } else if (savedTab == 4) {
        _status = 1;
        _approved = 1;
        _followUpNeeded = 1;
      }
      final savedTypeInt = prefs.getInt('SelectedTypeInt', 0);
      if (savedTypeInt == 1) {
        _filterProviderType = '1';
      } else if (savedTypeInt == 2) {
        _filterProviderType = '2';
      } else if (savedTypeInt == 3) {
        _filterProviderType = '3';
      } else {
        _filterProviderType = '1,2,3,6';
      }
    }

    _loadStats();
    _loadAppointments(isFirstLoad: true);
    _autoRefreshTimer = Timer.periodic(const Duration(minutes: 6), (_) {
      if (!mounted) return;
      _loadStats();
      _loadAppointments(isFirstLoad: true);
    });
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _timerEnds.isEmpty) return;
      final now = DateTime.now();
      var reload = false;
      setState(() {
        final keys = _timerEnds.keys.toList();
        for (final k in keys) {
          final end = _timerEnds[k];
          final rem = end != null ? end.difference(now).inSeconds : 0;
          if (rem <= 0) {
            _timerEnds.remove(k);
            _timers.remove(k);
            reload = true;
          } else {
            _timers[k] = rem;
          }
        }
      });
      if (reload) _loadAppointments(isFirstLoad: true);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _loadStats();
      _loadAppointments(isFirstLoad: true);
    }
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
              _loadStats();
              _loadAppointments(isFirstLoad: true);
            },
            child: Text(s.get('lblYes')),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    _autoRefreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadStats() async {
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.dashboardStats,
        body: {},
      );
      if (mounted && res is Map) {
        setState(() {
          _followUpCount =
              int.tryParse(res['follow_up_count']?.toString() ?? '0') ?? 0;
        });
      }
    } catch (_) {}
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
        _timers.clear();
        _timerEnds.clear();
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
      if (_followUpNeeded != 0) 'follow_up_needed': _followUpNeeded,
      'page_no': _currentPage,
      'show_family_bookings': int.tryParse(_showFamilyBookings) ?? 0,
    };

    if (_filterBundle != null) {
      final start = _filterBundle!['filter_slot_date_start']?.toString() ?? '';
      final end = _filterBundle!['filter_slot_date_end']?.toString() ?? '';
      final name = _filterBundle!['NameOfAll']?.toString() ?? '';
      final selAppts =
          _filterBundle!['selected_appointments']?.toString() ?? '';
      if (start.isNotEmpty) body['filter_start_date'] = start;
      if (end.isNotEmpty) body['filter_end_date'] = end;
      if (name.isNotEmpty) body['filter_provider_name'] = name;
      if (selAppts.isNotEmpty) body['selected_appointments'] = selAppts;
    }

    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.appointmentListForAll,
        body: body,
      );
      if (!mounted || reqId != _loadRequestSeq) return;
      var list = res is List
          ? res.map((e) => Map<String, dynamic>.from(e as Map)).toList()
          : <Map<String, dynamic>>[];

      if (_followUpNeeded == 1 &&
          list.any((e) => e.containsKey('follow_up_needed'))) {
        list = list.where((e) {
          final v = e['follow_up_needed'];
          return v == true ||
              v == 1 ||
              v?.toString() == '1' ||
              v?.toString().toLowerCase() == 'true';
        }).toList();
      }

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

      final now = DateTime.now();
      for (final item in uniqueList) {
        final id = int.tryParse(item['id']?.toString() ?? '0') ?? 0;
        final wt = int.tryParse(item['waiting_time']?.toString() ?? '0') ?? 0;
        if (wt > 0) {
          _timers[id] = wt;
          _timerEnds[id] = now.add(Duration(seconds: wt));
        } else {
          _timers.remove(id);
          _timerEnds.remove(id);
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
            _followUpNeeded = 0;
          });
          await _loadAppointments(isFirstLoad: true);
          return;
        }
      }

      final seenPics = <String>{};
      for (final item in list) {
        final pid = int.tryParse(item['provider_id']?.toString() ?? '0') ?? 0;
        if (pid <= 0) continue;
        final pt = int.tryParse(item['provider_type']?.toString() ?? '1') ?? 1;
        final docType = pt == 6 ? 'InstitutePic' : 'ProfilePic';
        final key = '$pt:$pid:$docType';
        if (seenPics.add(key)) {
          AuthNetworkImage.warmCache(
            _picEndpoint(pt),
            queryParams: {'userId': pid, 'docType': docType},
          );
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

  Future<void> _joinChime(Map<String, dynamic> appt) async {
    final s = AppStrings.of(context);
    final id = int.tryParse(appt['id']?.toString() ?? '0') ?? 0;
    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.videoJoinPatient(id),
        body: {},
      );
      if (!mounted) return;
      LoadingDialog.hide(context);
      if (res is Map &&
          res['obj'] is Map &&
          res['obj']['sessionMetadata'] is Map) {
        await ChimeService.instance.startVideoCallFromSessionMetadata(
          context: context,
          sessionMetadata: Map<String, dynamic>.from(
            res['obj']['sessionMetadata'] as Map,
          ),
          doctorName:
              '${appt['provider_type_initial'] ?? ''} ${appt['provider_name'] ?? ''}'
                  .trim(),
        );
        if (mounted) {
          _loadStats();
          _loadAppointments(isFirstLoad: true);
        }
      }
    } catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.toString());
    }
  }

  bool _isApptClaimable(Map<String, dynamic> item) {
    final pType = int.tryParse(item['provider_type']?.toString() ?? '0') ?? 0;
    final status = int.tryParse(item['status']?.toString() ?? '0') ?? 0;
    final paymentStatus =
        int.tryParse(item['payment_status']?.toString() ?? '0') ?? 0;
    final paidAmount = double.tryParse(
          (item['total_amount'] ?? item['payment_amount'] ?? '0').toString(),
        ) ??
        0;
    return pType != 6 &&
        paidAmount > 0 &&
        (status == -2 || status == -3 || status == -4 || status == -6) &&
        paymentStatus == 1;
  }

  bool _willHaveClaimRefund(Map<String, dynamic> item) {
    final pType = int.tryParse(item['provider_type']?.toString() ?? '0') ?? 0;
    final paymentStatus =
        int.tryParse(item['payment_status']?.toString() ?? '0') ?? 0;
    final paidAmount = double.tryParse(
          (item['total_amount'] ?? item['payment_amount'] ?? '0').toString(),
        ) ??
        0;
    return pType != 6 && paidAmount > 0 && paymentStatus == 1;
  }

  Future<void> _switchTab({
    required int status,
    required int approved,
    int closed = 2,
    int followUpNeeded = 0,
    int? savedTabId,
  }) async {
    _pendingNotifFallbackStatus = null;
    if (savedTabId != null) {
      await AppPreferences.instance.setInt('SelectedRadioButtonId', savedTabId);
    }
    if (!mounted) return;
    setState(() {
      _status = status;
      _approved = approved;
      _closed = closed;
      _followUpNeeded = followUpNeeded;
    });
  }

  Future<void> _redirectAfterRefund(int statusForTab) async {
    if (statusForTab == -3 || statusForTab == -4) {
      await _switchTab(status: 1, approved: 0, savedTabId: 2);
    } else if (statusForTab == -2 || statusForTab == -6) {
      await _switchTab(status: -1, approved: 2, savedTabId: 3);
    }
    if (mounted) await _loadAppointments(isFirstLoad: true);
  }

  Future<void> _markMissed(Map<String, dynamic> appt) async {
    final s = AppStrings.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(s.get('lblAreYouSureToMarkThisAppointmentAsMissed')),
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

    final apptId = appt['id']?.toString();
    final hasClaim = _willHaveClaimRefund(appt);
    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      await ApiClient.instance.post(
        ApiEndpoints.appointmentMissedForDoctor,
        body: {'id': appt['id'], 'slot_id': appt['slot_id']},
      );
      if (!mounted) return;
      LoadingDialog.hide(context);
      if (hasClaim) {
        await _switchTab(status: 0, approved: 2, savedTabId: 0);
        await _loadAppointments(isFirstLoad: true);
        if (!mounted) return;
        final stillInScheduled =
            _items.any((e) => e['id']?.toString() == apptId);
        if (!stillInScheduled) {
          await _switchTab(status: -1, approved: 2, savedTabId: 3);
          await _loadAppointments(isFirstLoad: true);
        }
      } else {
        await _switchTab(status: -1, approved: 2, savedTabId: 3);
        await _loadAppointments(isFirstLoad: true);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.jsonBody?['msg']?.toString() ?? e.message);
    }
  }

  Future<void> _cancelAppointment(Map<String, dynamic> appt) async {
    final s = AppStrings.of(context);
    LoadingDialog.show(context, s.get('lblPleaseWait'));
    List<Map<String, dynamic>> reasons = [];
    try {
      final res = await ApiClient.instance.get(
        ApiEndpoints.reasonList,
        paramString: 'type=5',
      );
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
      builder: (ctx) {
        final isSmall = MediaQuery.sizeOf(ctx).width < 360;
        return StatefulBuilder(
          builder: (ctx, setS) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            title: Text(
              s.get('lblCancelAppointment'),
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontWeight: FontWeight.bold,
                fontSize: isSmall ? 15 : 16,
                color: AppColors.blue,
              ),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.get('lblAreYouSureToCancelAppointment'),
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: isSmall ? 12.5 : 13.5,
                  ),
                ),
                const SizedBox(height: 10),
                if (reasons.isNotEmpty)
                  DropdownButtonFormField<String>(
                    value: selectedReason,
                    isExpanded: true,
                    decoration: InputDecoration(
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: isSmall ? 8 : 10,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    items: reasonItems
                        .map(
                          (r) => DropdownMenuItem(
                            value: r,
                            child: Text(
                              r,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: isSmall ? 12.5 : 13),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setS(
                      () => selectedReason = v ?? s.get('lblSelectReason'),
                    ),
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
        );
      },
    );
    if (confirm != true || !mounted) return;

    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.appointmentCancelForAll,
        body: {
          'id': appt['id'],
          'slot_id': appt['slot_id'],
          'reason_for_cancellation': selectedReason,
        },
      );
      if (!mounted) return;
      LoadingDialog.hide(context);
      final code = res is Map ? res['response_code']?.toString() : null;
      if (res is Map && (code == null || code == '200')) {
        showToast(context, s.get('lblAppointmentCancelledSuccessfully'));
        final apptId = appt['id']?.toString();
        if (_willHaveClaimRefund(appt)) {
          await _switchTab(status: 0, approved: 2, savedTabId: 0);
          await _loadAppointments(isFirstLoad: true);
          if (!mounted) return;
          final stillInScheduled =
              _items.any((e) => e['id']?.toString() == apptId);
          if (!stillInScheduled) {
            await _switchTab(status: 1, approved: 0, savedTabId: 2);
            await _loadAppointments(isFirstLoad: true);
          }
        } else {
          await _switchTab(status: 1, approved: 0, savedTabId: 2);
          await _loadAppointments(isFirstLoad: true);
        }
      } else if (res is Map) {
        final msg = (res['obj'] ?? res['msg'] ?? '').toString();
        if (msg.isNotEmpty) showToast(context, msg);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.jsonBody?['msg']?.toString() ?? e.message);
    } catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.toString());
    }
  }

  Future<void> _refundToWallet(int id, int statusForWallet) async {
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
      final res = await ApiClient.instance.post(
        ApiEndpoints.refundToWallet,
        body: {'id': id},
      );
      if (!mounted) return;
      LoadingDialog.hide(context);
      if (res is Map && res['response_code']?.toString() == '200') {
        final msg = (statusForWallet == -3 || statusForWallet == -4)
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
        await _redirectAfterRefund(statusForWallet);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.message);
    }
  }

  String _picEndpoint(int pType) {
    if (pType == 2) return ApiEndpoints.physicianProfilePic;
    if (pType == 3) return ApiEndpoints.nursingProfilePic;
    if (pType == 6) return ApiEndpoints.homeCareProfilePic;
    return ApiEndpoints.doctorProfilePic;
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final statusTabIdx = _followUpNeeded == 1
        ? -1
        : (_status == 0
              ? 0
              : (_status == 1 && _approved == 1
                    ? 1
                    : (_status == 1 && _approved == 0 ? 2 : 3)));

    Widget iconTab(
      String activeAsset,
      String inactiveAsset,
      String label,
      bool selected,
      VoidCallback onTap,
    ) {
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
                  width: MediaQuery.sizeOf(context).width < 360 ? 36 : 44,
                  height: MediaQuery.sizeOf(context).width < 360 ? 28 : 34,
                  fit: BoxFit.contain,
                ),
                const SizedBox(height: 3),
                Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: MediaQuery.sizeOf(context).width < 360
                        ? 9.5
                        : 10.5,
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
                title: s.get('lblProfessionalAppointments'),
                onMenu: widget.onMenuPressed,
                actions: [
                  InkWell(
                    onTap: () async {
                      final res = await Navigator.of(context)
                          .push<Map<String, dynamic>>(
                            MaterialPageRoute(
                              builder: (_) => AppointmentFilterScreen(
                                isProfessional: true,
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
                    if (_followUpCount != 0) ...[
                      InkWell(
                        onTap: () {
                          AppPreferences.instance.setInt(
                            'SelectedRadioButtonId',
                            4,
                          );
                          AppPreferences.instance.setInt('SelectedTypeInt', 0);
                          setState(() {
                            _status = 1;
                            _approved = 1;
                            _closed = 2;
                            _followUpNeeded = 1;
                            _filterProviderType = '1,2,3,6';
                          });
                          _loadAppointments(isFirstLoad: true);
                        },
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          width: double.infinity,
                          padding: EdgeInsets.symmetric(
                            horizontal: MediaQuery.sizeOf(context).width < 360
                                ? 10
                                : 14,
                            vertical: MediaQuery.sizeOf(context).width < 360
                                ? 8
                                : 10,
                          ),
                          decoration: BoxDecoration(
                            gradient: _followUpNeeded == 1
                                ? const LinearGradient(
                                    colors: [
                                      Color(0xFF064E89),
                                      Color(0xFF2196BD),
                                    ],
                                  )
                                : null,
                            color: _followUpNeeded == 1 ? null : Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: _followUpNeeded == 1
                                  ? Colors.transparent
                                  : AppColors.blue,
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  '${s.get('lblRequestedFollowUps')} ($_followUpCount)',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'Montserrat',
                                    fontWeight: FontWeight.bold,
                                    fontSize:
                                        MediaQuery.sizeOf(context).width < 360
                                        ? 12
                                        : 13,
                                    color: _followUpNeeded == 1
                                        ? Colors.white
                                        : AppColors.blue,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Icon(
                                Icons.arrow_forward_ios,
                                size: 14,
                                color: _followUpNeeded == 1
                                    ? Colors.white
                                    : AppColors.blue,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    SegmentedControlRow(
                      labels: [
                        s.get('schedule'),
                        s.get('completed'),
                        s.get('cancelled'),
                        s.get('lblMissed'),
                      ],
                      selectedIndex: statusTabIdx,
                      onChanged: (idx) {
                        AppPreferences.instance.setInt(
                          'SelectedRadioButtonId',
                          idx,
                        );
                        AppPreferences.instance.setInt('SelectedTypeInt', 0);
                        setState(() {
                          _followUpNeeded = 0;
                          _filterProviderType = '1,2,3,6';
                          if (idx == 0) {
                            _status = 0;
                            _approved = 2;
                            _closed = 2;
                          } else if (idx == 1) {
                            _status = 1;
                            _approved = 1;
                            _closed = 2;
                          } else if (idx == 2) {
                            _status = 1;
                            _approved = 0;
                            _closed = 2;
                          } else {
                            _status = -1;
                            _approved = 2;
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
                          'assets/images/video_all_active.png',
                          'assets/images/video_all_inactive.png',
                          s.get('lblAll'),
                          _filterProviderType == '1,2,3,6',
                          () {
                            AppPreferences.instance.setInt(
                              'SelectedTypeInt',
                              0,
                            );
                            setState(() => _filterProviderType = '1,2,3,6');
                            _loadAppointments(isFirstLoad: true);
                          },
                        ),
                        iconTab(
                          'assets/images/doctor_selection_active.png',
                          'assets/images/doctor_selection_inactive.png',
                          s.get('lblDoctors'),
                          _filterProviderType == '1',
                          () {
                            AppPreferences.instance.setInt(
                              'SelectedTypeInt',
                              1,
                            );
                            setState(() => _filterProviderType = '1');
                            _loadAppointments(isFirstLoad: true);
                          },
                        ),
                        iconTab(
                          'assets/images/physician_selection_active.png',
                          'assets/images/physician_selection_inactive.png',
                          s.get('lblDashboardPhysicianAssistance'),
                          _filterProviderType == '2',
                          () {
                            AppPreferences.instance.setInt(
                              'SelectedTypeInt',
                              2,
                            );
                            setState(() => _filterProviderType = '2');
                            _loadAppointments(isFirstLoad: true);
                          },
                        ),
                        iconTab(
                          'assets/images/nursing_selection_active.png',
                          'assets/images/nursing_selection_inactive.png',
                          s.get('lblDashboardNursingPractioners'),
                          _filterProviderType == '3',
                          () {
                            AppPreferences.instance.setInt(
                              'SelectedTypeInt',
                              3,
                            );
                            setState(() => _filterProviderType = '3');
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
                      selectedIndex: _showFamilyBookings == '1' ? 1 : 0,
                      onChanged: (idx) {
                        final v = idx == 1 ? '1' : '0';
                        AppPreferences.instance.setShowFamilyBookings(v);
                        AppPreferences.instance.setInt('SelectedTypeInt', 0);
                        setState(() {
                          _showFamilyBookings = v;
                          _filterProviderType = '1,2,3,6';
                        });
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
                      ? const EvmShimmerList(count: 6, height: 150)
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
                                    fontSize: MediaQuery.sizeOf(context).width <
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
                            itemCount: _items.length + (_loadingMore ? 1 : 0),
                            itemBuilder: (_, i) {
                              if (i == _items.length) {
                                return const EvmLoadMoreShimmer();
                              }

                            final item = _items[i];
                            final id =
                                int.tryParse(item['id']?.toString() ?? '0') ??
                                0;
                            final slotId =
                                int.tryParse(
                                  item['slot_id']?.toString() ?? '0',
                                ) ??
                                0;
                            final pType =
                                int.tryParse(
                                  item['provider_type']?.toString() ?? '1',
                                ) ??
                                1;
                            final providerId =
                                int.tryParse(
                                  item['provider_id']?.toString() ?? '0',
                                ) ??
                                0;
                            final type =
                                int.tryParse(item['type']?.toString() ?? '1') ??
                                1;
                            final status =
                                int.tryParse(
                                  item['status']?.toString() ?? '0',
                                ) ??
                                0;
                            final approved =
                                int.tryParse(
                                  item['approved']?.toString() ?? '0',
                                ) ??
                                0;
                            final slotStatus =
                                int.tryParse(
                                  item['slot_status']?.toString() ?? '0',
                                ) ??
                                0;
                            final zoomStatus =
                                int.tryParse(
                                  item['zoom_status']?.toString() ?? '0',
                                ) ??
                                0;
                            final paymentStatus =
                                int.tryParse(
                                  item['payment_status']?.toString() ?? '0',
                                ) ??
                                0;
                            final isInstant =
                                int.tryParse(
                                  item['is_instant_consultation']?.toString() ??
                                      '0',
                                ) ??
                                0;
                            final followUpNo =
                                int.tryParse(
                                  item['follow_up_appointment_no']
                                          ?.toString() ??
                                      '0',
                                ) ??
                                0;
                            final natId =
                                int.tryParse(
                                  item['provider_nationality_id']?.toString() ??
                                      '1',
                                ) ??
                                1;
                            final curr = DateTimeUtils.currencyForCountryId(
                              natId,
                            );
                            final zoomId =
                                item['zoom_session_id']?.toString() ?? '';

                            final formattedDate = isInstant == 1
                                ? DateTimeUtils.addThreeHoursFormatted(
                                    item['created_timestamp']?.toString(),
                                  )
                                : DateTimeUtils.formatAppointmentDateTime(
                                    item['slot_date']?.toString(),
                                  );
                            final startSlot =
                                int.tryParse(
                                  item['start_time']?.toString() ?? '0',
                                ) ??
                                0;
                            final endSlot =
                                int.tryParse(
                                  item['end_time']?.toString() ?? '0',
                                ) ??
                                0;
                            final timeRange =
                                '${DateTimeUtils.slotIndexTo12Hour(startSlot)} To ${DateTimeUtils.slotIndexTo12Hour(endSlot)}';

                            final isSelf = _showFamilyBookings == '0';
                            final showGrant =
                                isSelf &&
                                status == 0 &&
                                approved == 1 &&
                                ((type == 1 &&
                                        slotStatus >= 0 &&
                                        slotStatus <= 2) ||
                                    type == 2);
                            final showJoin =
                                isSelf &&
                                status == 0 &&
                                approved == 1 &&
                                type == 1 &&
                                (zoomStatus >= 1 && zoomStatus <= 3) &&
                                ((slotStatus >= 1 && slotStatus <= 2) ||
                                    (slotStatus == 3 && zoomStatus == 3)) &&
                                zoomId.isNotEmpty &&
                                zoomId != 'null';
                            final showMissed =
                                isSelf &&
                                status == 0 &&
                                approved == 1 &&
                                type == 1 &&
                                slotStatus == 2 &&
                                (zoomStatus == 0 || zoomStatus == 2);
                            final showCancel =
                                isSelf &&
                                ((type == 1 &&
                                        status == 0 &&
                                        (approved == 0 ||
                                            (approved == 1 &&
                                                slotStatus == -1))) ||
                                    (type == 2 && status == 0));
                            final showDetails =
                                isSelf && status == 1 && approved == 1;
                            final paidAmount = double.tryParse(
                                  (item['total_amount'] ??
                                          item['payment_amount'] ??
                                          '0')
                                      .toString(),
                                ) ??
                                0;
                            final showClaim =
                                pType != 6 &&
                                paidAmount > 0 &&
                                (status == -2 ||
                                    status == -3 ||
                                    status == -4 ||
                                    status == -6) &&
                                paymentStatus == 1;

                            final consultLabel = followUpNo == 1
                                ? s.get('lblFirstFollowupConsultation')
                                : followUpNo == 2
                                ? s.get('lblSecondFollowupConsultation')
                                : followUpNo == 3
                                ? s.get('lblThirdFollowupConsultation')
                                : pType == 6
                                ? s.get('lblFreeVideoConsultation')
                                : isInstant == 1
                                ? s.get('lblInstantConsultation')
                                : s.get('lblNormalConsultation');

                            final remSec = _timers[id] ?? 0;
                            final rawTitle =
                                (item['provider_type_title']?.toString() ?? '')
                                    .toLowerCase();
                            final providerTypeTitle = rawTitle == 'doctor'
                                ? s.get('lblDoctor')
                                : rawTitle == 'physician'
                                ? s.get('lblPhysicianAssistant')
                                : rawTitle == 'nursing'
                                ? s.get('lblNursingPractitioners')
                                : rawTitle == 'homecare'
                                ? s.get('lblHomecare')
                                : (item['provider_type_title']?.toString() ??
                                      '');
                            final mm = (remSec ~/ 60).toString().padLeft(
                              2,
                              '0',
                            );
                            final ss = (remSec % 60).toString().padLeft(2, '0');
                            String? timerPrefix;
                            String? timerCountdown;
                            if (status == 0 &&
                                (approved == 0 || approved == 1)) {
                              if (slotStatus == 0 &&
                                  remSec > 0 &&
                                  isInstant == 0 &&
                                  type == 1) {
                                timerPrefix = approved == 1
                                    ? '${s.get('lblYourAppointmentWillStartIn')} '
                                    : '${s.get('lblWaitingFor')} $providerTypeTitle ${s.get('lblToApproveIn')} ';
                                timerCountdown = '$mm:$ss ${s.get('lblMins')}';
                              } else if (slotStatus == 1 &&
                                  zoomStatus == 0 &&
                                  approved == 1 &&
                                  remSec > 0 &&
                                  type == 1) {
                                timerPrefix =
                                    '${s.get('lblWaitingFor')} $providerTypeTitle ${s.get('lblToInitiateVideoCall')}';
                              } else if (slotStatus == 1 && zoomStatus == 1) {
                                timerPrefix =
                                    '$providerTypeTitle ${s.get('lblHasInitiatedVideoCall')}';
                              } else if (slotStatus == 2 &&
                                  (zoomStatus == 0 || zoomStatus == 2) &&
                                  type == 1) {
                                timerPrefix =
                                    '$providerTypeTitle ${s.get('lblMissedAppointmentRefund')} ';
                                if (remSec > 0) {
                                  timerCountdown = '$mm:$ss';
                                }
                              } else if (remSec > 0 &&
                                  isInstant == 1 &&
                                  zoomStatus == 0) {
                                timerPrefix =
                                    '${s.get('lblYourAppointmentWillStartInApprox')} ';
                                timerCountdown = '$mm:$ss ${s.get('lblMins')}';
                              }
                            }

                            String? cancelledBanner;
                            if (status == -1) {
                              cancelledBanner =
                                  '${s.get('lblMissedAppointmentMarkedBy')} $providerTypeTitle ${s.get('lblNotEligibleForRefund')}';
                            } else if (status == -2) {
                              cancelledBanner =
                                  '$providerTypeTitle ${s.get('lblMissedAppointmentMarkedByYou')}';
                            } else if (status == -4) {
                              cancelledBanner =
                                  '${s.get('lblYouHaveCancelledThe')} $providerTypeTitle ${s.get('lblAppointment')}';
                            } else if (status == -3) {
                              cancelledBanner =
                                  '$providerTypeTitle ${s.get('lblHasCancelledAppointment')}';
                            } else if (status == -5) {
                              cancelledBanner = s.get(
                                'lblSystemMarkedAsMissed',
                              );
                            } else if (status == -6) {
                              cancelledBanner =
                                  '$providerTypeTitle ${s.get('lblDidNotConfirmMissed')}';
                            }

                            String? statusBadge;
                            Color statusBadgeColor = AppColors.darkBlue;
                            if (status == 0 &&
                                approved == 0 &&
                                slotStatus == 0) {
                              statusBadge = s.get('lblPending');
                              statusBadgeColor = AppColors.red;
                            } else if (status == 0 &&
                                approved == 1 &&
                                slotStatus == 0) {
                              statusBadge = s.get('lblConfirmed');
                              statusBadgeColor = AppColors.blue;
                            } else if (type == 1 &&
                                status == 0 &&
                                ((approved == 0 && slotStatus > 0) ||
                                    (approved == 1 && slotStatus == 3)) &&
                                (zoomStatus == 0 || zoomStatus == 1)) {
                              statusBadge = s.get('lblAppointmentMissed');
                              statusBadgeColor = AppColors.red;
                            }
                            if (status == 0 &&
                                approved == 1 &&
                                slotStatus >= 2 &&
                                zoomStatus == 3) {
                              statusBadge =
                                  '${s.get('lblWaitingFor')} $providerTypeTitle ${s.get('lblToComplete')}';
                              statusBadgeColor = AppColors.red;
                            }

                            String? refundBanner;
                            final refundType =
                                item['refund_type']?.toString() ?? '';
                            final refundBankName =
                                item['refund_bank_name']?.toString() ?? '';
                            final refundAccNo =
                                item['refund_account_number']?.toString() ?? '';
                            if (paymentStatus == -1 || paymentStatus == -2) {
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
                                refundBanner = s.get(
                                  'lblRefundToWalletSuccess',
                                );
                              }
                            }

                            final geo =
                                item['linked_institute_geo_location']
                                    ?.toString() ??
                                '';
                            final linkedInstName =
                                item['linked_institute_name']?.toString() ?? '';
                            final linkedInstAddr =
                                item['linked_institute_full_address']
                                    ?.toString() ??
                                '';
                            final bookingReason =
                                item['reason_for_booking']?.toString() ?? '';
                            final cancelReason =
                                item['reason_for_cancellation']?.toString() ??
                                '';
                            final patientName =
                                item['patient_name']?.toString() ?? '';
                            final bookedByPatientId =
                                int.tryParse(
                                  item['booked_by_patient_id']?.toString() ??
                                      '0',
                                ) ??
                                0;
                            final bookedPatientId =
                                int.tryParse(
                                  item['patient_id']?.toString() ?? '0',
                                ) ??
                                0;
                            final bookedByName =
                                item['booked_by_patient_name']?.toString() ??
                                '';
                            final providerCity =
                                item['provider_city']?.toString() ?? '';
                            final providerRegion =
                                item['provider_region']?.toString() ?? '';
                            final providerCountry =
                                item['provider_country']?.toString() ?? '';
                            final providerAddr =
                                [providerCity, providerRegion, providerCountry]
                                    .where((e) => e.isNotEmpty && e != 'null')
                                    .join(', ');
                            final homeCareAddr = [providerCity, providerRegion]
                                .where((e) => e.isNotEmpty && e != 'null')
                                .join(', ');
                            final qualSpec =
                                [
                                      item['provider_qualification'],
                                      item['provider_speciality'],
                                    ]
                                    .where(
                                      (e) =>
                                          e != null &&
                                          e.toString().isNotEmpty &&
                                          e.toString() != 'null',
                                    )
                                    .join(' - ');
                            final claimOpen = _openClaimIds.contains(id);

                            final pillLabel = pType == 6
                                ? s.get('lblFreeVideoConsultation')
                                : '$providerTypeTitle ${s.get('lblAppointment')}';
                            final showTopStopwatch =
                                type == 1 &&
                                remSec > 0 &&
                                status == 0 &&
                                approved == 1 &&
                                slotStatus == 1 &&
                                (zoomStatus == 0 || zoomStatus == 1);
                            final rawAmountStr = DateTimeUtils.formatAmount(
                              item['total_amount'],
                            );

                            return Padding(
                              padding: const EdgeInsets.only(
                                top: 10,
                                bottom: 10,
                              ),
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  EvmCard(
                                    margin: const EdgeInsets.only(top: 10),
                                    padding: EdgeInsets.fromLTRB(
                                      MediaQuery.sizeOf(context).width < 360
                                          ? 10
                                          : 12,
                                      MediaQuery.sizeOf(context).width < 360
                                          ? 28
                                          : 30,
                                      MediaQuery.sizeOf(context).width < 360
                                          ? 10
                                          : 12,
                                      14,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        if (timerPrefix != null) ...[
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              bottom: 8,
                                            ),
                                            child: Text.rich(
                                              TextSpan(
                                                style: const TextStyle(
                                                  fontFamily: 'Montserrat',
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color: AppColors.greyDark,
                                                ),
                                                children: [
                                                  TextSpan(text: timerPrefix),
                                                  if (timerCountdown != null)
                                                    TextSpan(
                                                      text: timerCountdown,
                                                      style: const TextStyle(
                                                        color: AppColors.blue,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
                                                    ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                        if (pType == 6) ...[
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                            child: AuthNetworkImage(
                                              endpoint: _picEndpoint(pType),
                                              queryParams: {
                                                'userId': providerId,
                                                'docType': 'InstitutePic',
                                              },
                                              placeholderAsset: 'assets/images/homecare_default_profile_image.png',
                                              width: double.infinity,
                                              height: MediaQuery.sizeOf(context)
                                                          .width <
                                                      360
                                                  ? 170
                                                  : 190,
                                              fit: BoxFit.contain,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          const Divider(
                                            height: 1,
                                            color: AppColors.grey,
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            item['provider_name']?.toString() ??
                                                '',
                                            style: const TextStyle(
                                              fontFamily: 'Roboto',
                                              fontWeight: FontWeight.bold,
                                              fontSize: 16,
                                              color: AppColors.blue,
                                            ),
                                          ),
                                          if (homeCareAddr.isNotEmpty) ...[
                                            const SizedBox(height: 8),
                                            Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                const CircleIconBadge(
                                                  asset: 'assets/images/ic_location_blue.png',
                                                  fallbackIcon:
                                                      Icons.location_on,
                                                  size: 20,
                                                  iconSize: 12,
                                                ),
                                                const SizedBox(width: 6),
                                                Expanded(
                                                  child: Text(
                                                    homeCareAddr,
                                                    style: const TextStyle(
                                                      fontFamily: 'Montserrat',
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: AppColors.primary,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                          const SizedBox(height: 6),
                                          Row(
                                            children: [
                                              const CircleIconBadge(
                                                asset: 'assets/images/ic_calendar_tool.png',
                                                fallbackIcon:
                                                    Icons.calendar_today,
                                                size: 20,
                                                iconSize: 12,
                                              ),
                                              const SizedBox(width: 6),
                                              Expanded(
                                                child: Text(
                                                  formattedDate,
                                                  style: const TextStyle(
                                                    fontFamily: 'Montserrat',
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w600,
                                                    color: AppColors.primary,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ] else
                                          Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              ClipRRect(
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                                child: AuthNetworkImage(
                                                  endpoint: _picEndpoint(pType),
                                                  queryParams: {
                                                    'userId': providerId,
                                                    'docType': 'ProfilePic',
                                                  },
                                                  placeholderAsset: pType == 2
                                                      ? 'assets/images/physician_profile.png'
                                                      : pType == 3
                                                      ? 'assets/images/nursing_profile.png'
                                                      : 'assets/images/doctor_profile.png',
                                                  width: 95,
                                                  height: 100,
                                                  circular: false,
                                                ),
                                              ),
                                              const SizedBox(width: 10),
                                              const DashedDividerVertical(
                                                height: 112,
                                              ),
                                              const SizedBox(width: 10),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      providerId == 0
                                                          ? '${s.get('lblAwaiting')} $providerTypeTitle ${s.get('lblAllocation')}'
                                                          : '${item['provider_type_initial'] ?? ''} ${item['provider_name'] ?? ''}'
                                                                .trim(),
                                                      style: const TextStyle(
                                                        fontFamily:
                                                            'Montserrat',
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        fontSize: 14,
                                                        color: AppColors.blue,
                                                      ),
                                                    ),
                                                    if (providerId != 0 &&
                                                        qualSpec.isNotEmpty)
                                                      Text(
                                                        qualSpec,
                                                        style: const TextStyle(
                                                          fontFamily:
                                                              'Montserrat',
                                                          fontSize: 13,
                                                          fontWeight:
                                                              FontWeight.w500,
                                                          color: AppColors
                                                              .lightBlue,
                                                        ),
                                                      ),
                                                    if (providerId != 0 &&
                                                        (item['provider_experience']
                                                                    ?.toString() ??
                                                                '')
                                                            .isNotEmpty &&
                                                        item['provider_experience']
                                                                .toString() !=
                                                            'null')
                                                      Text(
                                                        '${item['provider_experience']} ${s.get('lblYearsExperience')}...',
                                                        style: const TextStyle(
                                                          fontFamily:
                                                              'Montserrat',
                                                          fontSize: 12,
                                                          color: AppColors
                                                              .greyDark,
                                                        ),
                                                      ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      type == 2
                                                          ? s.get(
                                                              'lblInPersonAppointment',
                                                            )
                                                          : s.get(
                                                              'lblVideoConsultation',
                                                            ),
                                                      style: const TextStyle(
                                                        fontFamily:
                                                            'Montserrat',
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.w500,
                                                        color:
                                                            AppColors.lightBlue,
                                                      ),
                                                    ),
                                                    if (providerAddr
                                                            .isNotEmpty &&
                                                        providerId != 0 &&
                                                        type != 2) ...[
                                                      const SizedBox(height: 5),
                                                      Row(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                          const CircleIconBadge(
                                                            asset: 'assets/images/ic_location_blue.png',
                                                            fallbackIcon: Icons
                                                                .location_on,
                                                            size: 20,
                                                            iconSize: 12,
                                                          ),
                                                          const SizedBox(
                                                            width: 5,
                                                          ),
                                                          Expanded(
                                                            child: Text(
                                                              providerAddr,
                                                              style: const TextStyle(
                                                                fontFamily: 'Montserrat',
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
                                                    if ((item['total_amount']
                                                                ?.toString() ??
                                                            'null') !=
                                                        'null') ...[
                                                      const SizedBox(height: 5),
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
                                                            width: 5,
                                                          ),
                                                          Expanded(
                                                            child: Text(
                                                              '${s.get('lblConsultationFees')}: ${providerId == 0 ? s.get('lblETB') : curr} $rawAmountStr',
                                                              style: const TextStyle(
                                                                fontFamily: 'Montserrat',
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
                                                    ],
                                                    const SizedBox(height: 5),
                                                    Row(
                                                      children: [
                                                        const CircleIconBadge(
                                                          asset: 'assets/images/ic_calendar_tool.png',
                                                          fallbackIcon: Icons
                                                              .calendar_today,
                                                          size: 20,
                                                          iconSize: 12,
                                                        ),
                                                        const SizedBox(
                                                          width: 5,
                                                        ),
                                                        Expanded(
                                                          child: Text(
                                                            formattedDate,
                                                            style: const TextStyle(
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
                                        if (type == 2 &&
                                            ((linkedInstName.isNotEmpty &&
                                                    linkedInstName != 'null') ||
                                                (linkedInstAddr.isNotEmpty &&
                                                    linkedInstAddr !=
                                                        'null'))) ...[
                                          const SizedBox(height: 10),
                                          const Divider(
                                            height: 1,
                                            color: AppColors.cardStroke,
                                          ),
                                          const SizedBox(height: 6),
                                          InkWell(
                                            onTap:
                                                (geo.isNotEmpty &&
                                                    geo != 'null')
                                                ? () {
                                                    final parts = geo.split(
                                                      ',',
                                                    );
                                                    if (parts.length == 2) {
                                                      launchUrl(
                                                        Uri.parse(
                                                          'https://maps.google.com/?q=${parts[0].trim()},${parts[1].trim()}',
                                                        ),
                                                        mode: LaunchMode
                                                            .externalApplication,
                                                      );
                                                    } else {
                                                      showToast(
                                                        context,
                                                        s.get(
                                                          'lblInvalidLocation',
                                                        ),
                                                      );
                                                    }
                                                  }
                                                : null,
                                            child: Row(
                                              children: [
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Row(
                                                        children: [
                                                          const CircleIconBadge(
                                                            asset: 'assets/images/ic_location_blue.png',
                                                            fallbackIcon: Icons
                                                                .location_on,
                                                            size: 20,
                                                            iconSize: 12,
                                                          ),
                                                          const SizedBox(
                                                            width: 6,
                                                          ),
                                                          Expanded(
                                                            child: Text(
                                                              (linkedInstName
                                                                          .isNotEmpty &&
                                                                      linkedInstName !=
                                                                          'null')
                                                                  ? linkedInstName
                                                                  : '-',
                                                              style: const TextStyle(
                                                                fontFamily: 'Montserrat',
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
                                                      const SizedBox(height: 3),
                                                      Text(
                                                        (linkedInstAddr
                                                                    .isNotEmpty &&
                                                                linkedInstAddr !=
                                                                    'null')
                                                            ? linkedInstAddr
                                                            : '-',
                                                        style: const TextStyle(
                                                          fontFamily:
                                                              'Montserrat',
                                                          fontSize: 12,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          color:
                                                              AppColors.primary,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                if (geo.isNotEmpty &&
                                                    geo != 'null') ...[
                                                  const SizedBox(width: 8),
                                                  Image.asset(
                                                    'assets/images/map.png',
                                                    width: 20,
                                                    height: 20,
                                                    errorBuilder:
                                                        (_, __, ___) =>
                                                            const Icon(
                                                              Icons.map,
                                                              size: 20,
                                                              color: AppColors
                                                                  .lightBlue,
                                                            ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                        ],
                                        if (bookingReason.isNotEmpty &&
                                            bookingReason != 'null' &&
                                            pType != 6) ...[
                                          const SizedBox(height: 10),
                                          const Divider(
                                            height: 1,
                                            color: AppColors.cardStroke,
                                          ),
                                          Padding(
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 6,
                                            ),
                                            child: Text(
                                              '${s.get('lblPleaseEnterReasonWithoutStar')}: $bookingReason',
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
                                        ] else if (pType != 6) ...[
                                          const SizedBox(height: 8),
                                          const Divider(
                                            height: 1,
                                            color: AppColors.cardStroke,
                                          ),
                                        ],
                                        if ((_showFamilyBookings == '1' &&
                                                patientName.isNotEmpty &&
                                                patientName != 'null') ||
                                            (_showFamilyBookings != '1' &&
                                                bookedPatientId !=
                                                    bookedByPatientId &&
                                                bookedByName.isNotEmpty &&
                                                bookedByName != 'null')) ...[
                                          Padding(
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 6,
                                            ),
                                            child: Text(
                                              _showFamilyBookings == '1'
                                                  ? '${s.get('lblBookedFor')}: $patientName'
                                                  : '${s.get('lblBookedBy')}: $bookedByName',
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
                                        if (cancelReason.isNotEmpty &&
                                            cancelReason != 'null')
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              top: 8,
                                            ),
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
                                        const SizedBox(height: 10),
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Expanded(
                                              child: Text(
                                                consultLabel,
                                                style: const TextStyle(
                                                  fontFamily: 'Montserrat',
                                                  color: AppColors.lightBlue,
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                            if (statusBadge != null)
                                              Text(
                                                statusBadge,
                                                style: TextStyle(
                                                  fontFamily: 'Montserrat',
                                                  color: statusBadgeColor,
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                          ],
                                        ),
                                        if (cancelledBanner != null)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              top: 8,
                                            ),
                                            child: Text(
                                              cancelledBanner,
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
                                              top: 8,
                                            ),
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
                                        if (showGrant ||
                                            showJoin ||
                                            showCancel) ...[
                                          const SizedBox(height: 10),
                                          Builder(
                                            builder: (ctx) {
                                              final isSmall =
                                                  MediaQuery.sizeOf(ctx).width <
                                                      360;
                                              final btnH =
                                                  isSmall ? 38.0 : 40.0;
                                              Widget buildGrantBtn() =>
                                                  EvmGradientButton(
                                                    text: s.get(
                                                      'lblMedicalRecords',
                                                    ),
                                                    uppercase: true,
                                                    height: btnH,
                                                    onPressed: () {
                                                      Navigator.of(
                                                        context,
                                                      ).push(
                                                        MaterialPageRoute(
                                                          builder: (_) =>
                                                              GrantMedicalAccessScreen(
                                                            grantAccessBundle: {
                                                              'provider_type_title':
                                                                  item['provider_type_title'],
                                                              'provider_type_initial':
                                                                  item['provider_type_initial'],
                                                              'DoctorName':
                                                                  item['provider_name'],
                                                              'doctor_id':
                                                                  item['doctor_id'],
                                                              'list_id': id,
                                                              'provider_id':
                                                                  providerId,
                                                              'type': pType,
                                                              'city':
                                                                  item['provider_city'],
                                                              'region':
                                                                  item['provider_region'],
                                                              'home_care_date':
                                                                  formattedDate,
                                                              'qualification':
                                                                  item['provider_qualification'],
                                                              'speciality':
                                                                  item['provider_speciality'],
                                                              'slot_date':
                                                                  formattedDate,
                                                              'Time': timeRange,
                                                            },
                                                          ),
                                                        ),
                                                      );
                                                    },
                                                  );

                                              Widget buildJoinBtn() =>
                                                  EvmGradientButton(
                                                    text: s.get(
                                                      'lblJoinSession',
                                                    ),
                                                    uppercase: true,
                                                    height: btnH,
                                                    onPressed: () =>
                                                        _joinChime(item),
                                                  );

                                              Widget buildCancelBtn() =>
                                                  SizedBox(
                                                    height: btnH,
                                                    child: ElevatedButton(
                                                      style: ElevatedButton
                                                          .styleFrom(
                                                        backgroundColor:
                                                            AppColors.red,
                                                        foregroundColor:
                                                            Colors.white,
                                                        elevation: 0,
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                          horizontal: 10,
                                                        ),
                                                        shape:
                                                            RoundedRectangleBorder(
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(8),
                                                        ),
                                                      ),
                                                      onPressed: () =>
                                                          _cancelAppointment(
                                                        item,
                                                      ),
                                                      child: FittedBox(
                                                        fit: BoxFit.scaleDown,
                                                        child: Text(
                                                          s
                                                              .get(
                                                                'lblCancelAppointment',
                                                              )
                                                              .toUpperCase(),
                                                          textAlign:
                                                              TextAlign.center,
                                                          style: TextStyle(
                                                            fontFamily:
                                                                'Montserrat',
                                                            fontSize: isSmall
                                                                ? 11
                                                                : 12,
                                                            fontWeight:
                                                                FontWeight.bold,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  );

                                              final topButtons = <Widget>[
                                                if (showGrant) buildGrantBtn(),
                                                if (showJoin) buildJoinBtn(),
                                                if (showCancel &&
                                                    !(showGrant && showJoin))
                                                  buildCancelBtn(),
                                              ];

                                              return Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.stretch,
                                                children: [
                                                  if (topButtons.length == 1)
                                                    topButtons.first
                                                  else if (topButtons.length ==
                                                      2)
                                                    IntrinsicHeight(
                                                      child: Row(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .stretch,
                                                        children: [
                                                          Expanded(
                                                            child:
                                                                topButtons[0],
                                                          ),
                                                          const SizedBox(
                                                            width: 8,
                                                          ),
                                                          Expanded(
                                                            child:
                                                                topButtons[1],
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  if (showGrant &&
                                                      showJoin &&
                                                      showCancel) ...[
                                                    const SizedBox(height: 8),
                                                    buildCancelBtn(),
                                                  ],
                                                ],
                                              );
                                            },
                                          ),
                                        ],
                                        if (showMissed) ...[
                                          const SizedBox(height: 10),
                                          SizedBox(
                                            height: 38,
                                            child: ElevatedButton(
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: AppColors.red,
                                                foregroundColor: Colors.white,
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                ),
                                              ),
                                              onPressed: () =>
                                                  _markMissed(item),
                                              child: Text(
                                                '${s.get('lblMarkAsMissedBy')} $providerTypeTitle'
                                                    .toUpperCase(),
                                                style: const TextStyle(
                                                  fontFamily: 'Montserrat',
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                        if (showDetails) ...[
                                          const SizedBox(height: 10),
                                          EvmGradientButton(
                                            text: s.get('lblViewDetails'),
                                            uppercase: true,
                                            height: 38,
                                            onPressed: () {
                                              Navigator.of(context).push(
                                                MaterialPageRoute(
                                                  builder: (_) => AppointmentDetailsScreen(
                                                    appointmentDetailsBundle: {
                                                      'list_id': id,
                                                      'provider_id': providerId,
                                                      'follow_up_appointment_no':
                                                          followUpNo,
                                                      'type': pType,
                                                      'country_id':
                                                          item['country_id'] ??
                                                          natId,
                                                      'region_id':
                                                          item['region_id'],
                                                      'city_id':
                                                          item['city_id'],
                                                      'nationality_id': natId,
                                                      'DoctorName':
                                                          item['provider_name'],
                                                      'speciality':
                                                          item['provider_speciality'],
                                                      'qualification':
                                                          item['provider_qualification'],
                                                      'experience':
                                                          item['provider_experience'],
                                                      'slot_date':
                                                          item['slot_date'],
                                                      'date_time':
                                                          formattedDate,
                                                      'home_care_date':
                                                          formattedDate,
                                                      'Time': timeRange,
                                                      'fees':
                                                          item['total_amount'],
                                                      'city':
                                                          item['provider_city'],
                                                      'region':
                                                          item['provider_region'],
                                                      'country':
                                                          item['provider_country'],
                                                      'provider_type_title':
                                                          item['provider_type_title'],
                                                      'provider_type_initial':
                                                          item['provider_type_initial'],
                                                    },
                                                    onNavigateDestination: widget
                                                        .onNavigateDestination,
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
                                            color: AppColors.lightGreyDashboard,
                                          ),
                                          const SizedBox(height: 6),
                                          IntrinsicHeight(
                                            child: Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.stretch,
                                              children: [
                                                Expanded(
                                                  child: EvmGradientButton(
                                                    height: 44,
                                                    text:
                                                        '${s.get('lblRefundToWallet')}\n(${s.get('lblInstantRefund')})',
                                                    onPressed: () =>
                                                        _refundToWallet(
                                                          id,
                                                          status,
                                                        ),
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
                                                            context,
                                                          ).push<bool>(
                                                            MaterialPageRoute(
                                                              builder: (_) =>
                                                                  BankListScreen(
                                                                    refundBundle: {
                                                                      'id': id,
                                                                      'slot_id':
                                                                          slotId,
                                                                      'type':
                                                                          pType,
                                                                      'status':
                                                                          status,
                                                                    },
                                                                  ),
                                                            ),
                                                          );
                                                      if (done == true) {
                                                        await _redirectAfterRefund(
                                                          status,
                                                        );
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
                                    left: MediaQuery.sizeOf(context).width < 360
                                        ? 16
                                        : 26,
                                    right:
                                        MediaQuery.sizeOf(context).width < 360
                                            ? 16
                                            : 26,
                                    child: EvmAppointmentTitlePill(
                                      padding: EdgeInsets.symmetric(
                                        horizontal:
                                            MediaQuery.sizeOf(context).width <
                                                    360
                                                ? 10
                                                : 14,
                                        vertical:
                                            MediaQuery.sizeOf(context).width <
                                                    360
                                                ? 4
                                                : 5,
                                      ),
                                      child: Row(
                                        mainAxisAlignment: showTopStopwatch
                                            ? MainAxisAlignment.spaceBetween
                                            : MainAxisAlignment.center,
                                        children: [
                                          Flexible(
                                            child: Text(
                                              pillLabel,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontFamily: 'Montserrat',
                                                fontSize:
                                                    MediaQuery.sizeOf(context)
                                                                .width <
                                                            360
                                                        ? 12.5
                                                        : 13.5,
                                                fontWeight: FontWeight.bold,
                                                color: AppColors.lblBlue,
                                              ),
                                            ),
                                          ),
                                          if (showTopStopwatch)
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Image.asset(
                                                  'assets/images/stopwatch.png',
                                                  width: 24,
                                                  height: 24,
                                                  errorBuilder: (_, __, ___) =>
                                                      const Icon(
                                                        Icons.timer,
                                                        size: 20,
                                                        color: AppColors.blue,
                                                      ),
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  '$mm:$ss',
                                                  style: const TextStyle(
                                                    color: AppColors.blue,
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.bold,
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
