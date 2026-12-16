import 'dart:async';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/services/chime_service.dart';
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
    extends State<ProfessionalAppointmentListScreen> {
  final List<Map<String, dynamic>> _items = [];
  final Map<int, int> _timers = {};
  Timer? _ticker;

  int _status = 0; // 0=Scheduled, 1=Completed/Cancelled, -1=Missed
  int _approved = 2; // 2=omitted, 1=Completed, 0=Cancelled
  int _closed = 2; // 2=omitted
  int _followUpNeeded = 0;
  String _filterProviderType = '1,2,3,6';
  String _showFamilyBookings = '0';
  int _followUpCount = 0;

  Map<String, dynamic>? _filterBundle;
  bool _loading = true;
  bool _hasMore = false;
  int _currentPage = 1;

  @override
  void initState() {
    super.initState();
    AppPreferences.instance.remove('FirebaseNotificationType');
    AppPreferences.instance.remove('FirebaseNotificationTitle');
    final savedFam = AppPreferences.instance.showFamilyBookings;
    if (savedFam == '1') _showFamilyBookings = '1';
    _loadStats();
    _loadAppointments(isFirstLoad: true);
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _timers.isEmpty) return;
      var reload = false;
      setState(() {
        final keys = _timers.keys.toList();
        for (final k in keys) {
          final v = _timers[k] ?? 0;
          if (v <= 1) {
            _timers.remove(k);
            reload = true;
          } else {
            _timers[k] = v - 1;
          }
        }
      });
      if (reload) _loadAppointments(isFirstLoad: true);
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _loadStats() async {
    try {
      final res =
          await ApiClient.instance.post(ApiEndpoints.dashboardStats, body: {});
      if (mounted && res is Map) {
        setState(() {
          _followUpCount =
              int.tryParse(res['follow_up_count']?.toString() ?? '0') ?? 0;
        });
      }
    } catch (_) {}
  }

  Future<void> _loadAppointments({required bool isFirstLoad}) async {
    if (isFirstLoad) {
      setState(() {
        _loading = true;
        _currentPage = 1;
        _items.clear();
        _timers.clear();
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
      if (start.isNotEmpty) body['filter_start_date'] = start;
      if (end.isNotEmpty) body['filter_end_date'] = end;
      if (name.isNotEmpty) body['filter_provider_name'] = name;
    }

    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.appointmentListForAll,
        body: body,
      );
      if (!mounted) return;
      final list = res is List
          ? res.map((e) => Map<String, dynamic>.from(e as Map)).toList()
          : <Map<String, dynamic>>[];

      for (final item in list) {
        final id = int.tryParse(item['id']?.toString() ?? '0') ?? 0;
        final wt = int.tryParse(item['waiting_time']?.toString() ?? '0') ?? 0;
        if (wt > 0) _timers[id] = wt;
      }

      setState(() {
        _items.addAll(list);
        _hasMore = list.length >= 10;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _joinChime(Map<String, dynamic> appt) async {
    final s = AppStrings.of(context);
    final id = int.tryParse(appt['id']?.toString() ?? '0') ?? 0;
    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      final res = await ApiClient.instance
          .post(ApiEndpoints.videoJoinPatient(id), body: {});
      if (!mounted) return;
      LoadingDialog.hide(context);
      if (res is Map &&
          res['obj'] is Map &&
          res['obj']['sessionMetadata'] is Map) {
        await ChimeService.instance.startVideoCallFromSessionMetadata(
          context: context,
          sessionMetadata:
              Map<String, dynamic>.from(res['obj']['sessionMetadata'] as Map),
          doctorName: appt['provider_name']?.toString() ?? '',
        );
      }
    } catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.toString());
    }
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

    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      await ApiClient.instance.post(
        ApiEndpoints.appointmentMissedForDoctor,
        body: {'id': appt['id'], 'slot_id': appt['slot_id']},
      );
      if (!mounted) return;
      LoadingDialog.hide(context);
      _loadAppointments(isFirstLoad: true);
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
      final res = await ApiClient.instance
          .get(ApiEndpoints.reasonList, paramString: 'type=5');
      if (res is List) {
        reasons = res.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      }
    } catch (_) {}
    if (!mounted) return;
    LoadingDialog.hide(context);

    String? selectedReason =
        reasons.isNotEmpty ? reasons.first['text']?.toString() : null;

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
                  items: reasons
                      .map((r) => DropdownMenuItem(
                            value: r['text']?.toString() ?? '',
                            child: Text(r['text']?.toString() ?? ''),
                          ))
                      .toList(),
                  onChanged: (v) => setS(() => selectedReason = v),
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
          'reason_for_cancellation': selectedReason ?? '',
        },
      );
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, s.get('lblAppointmentCancelledSuccessfully'));
      _loadAppointments(isFirstLoad: true);
    } on ApiException catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.jsonBody?['msg']?.toString() ?? e.message);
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
      final res = await ApiClient.instance
          .post(ApiEndpoints.refundToWallet, body: {'id': id});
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
        _loadAppointments(isFirstLoad: true);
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
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          EvmAppHeader(
            title: s.get('lblProfessionalAppointments'),
            onMenu: widget.onMenuPressed,
            actions: [
              IconButton(
                icon: const Icon(Icons.filter_alt, color: Colors.white),
                onPressed: () async {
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
              ),
            ],
          ),
          // Status & Booking Scope Filters
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Column(
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _StatusPill(
                        label: s.get('schedule'),
                        selected: _status == 0 && _followUpNeeded == 0,
                        onTap: () {
                          setState(() {
                            _status = 0;
                            _approved = 2;
                            _closed = 2;
                            _followUpNeeded = 0;
                          });
                          _loadAppointments(isFirstLoad: true);
                        },
                      ),
                      _StatusPill(
                        label: s.get('completed'),
                        selected: _status == 1 &&
                            _approved == 1 &&
                            _followUpNeeded == 0,
                        onTap: () {
                          setState(() {
                            _status = 1;
                            _approved = 1;
                            _closed = 2;
                            _followUpNeeded = 0;
                          });
                          _loadAppointments(isFirstLoad: true);
                        },
                      ),
                      _StatusPill(
                        label: s.get('cancelled'),
                        selected: _status == 1 && _approved == 0,
                        onTap: () {
                          setState(() {
                            _status = 1;
                            _approved = 0;
                            _closed = 2;
                            _followUpNeeded = 0;
                          });
                          _loadAppointments(isFirstLoad: true);
                        },
                      ),
                      _StatusPill(
                        label: s.get('lblMissed'),
                        selected: _status == -1,
                        onTap: () {
                          setState(() {
                            _status = -1;
                            _approved = 2;
                            _closed = 2;
                            _followUpNeeded = 0;
                          });
                          _loadAppointments(isFirstLoad: true);
                        },
                      ),
                      if (_followUpCount != 0)
                        _StatusPill(
                          label: s.get('lblFollowUpAppointments'),
                          selected: _followUpNeeded == 1,
                          onTap: () {
                            setState(() {
                              _status = 1;
                              _approved = 1;
                              _followUpNeeded = 1;
                              _filterProviderType = '1,2,3,6';
                            });
                            _loadAppointments(isFirstLoad: true);
                          },
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        label: Text(s.get('lblMyBookings')),
                        selected: _showFamilyBookings == '0',
                        onSelected: (_) {
                          setState(() => _showFamilyBookings = '0');
                          _loadAppointments(isFirstLoad: true);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ChoiceChip(
                        label: Text(s.get('lblFamilyBooking')),
                        selected: _showFamilyBookings == '1',
                        onSelected: (_) {
                          setState(() => _showFamilyBookings = '1');
                          _loadAppointments(isFirstLoad: true);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _StatusPill(
                        label: s.get('lblAll'),
                        selected: _filterProviderType == '1,2,3,6',
                        onTap: () {
                          setState(() => _filterProviderType = '1,2,3,6');
                          _loadAppointments(isFirstLoad: true);
                        },
                      ),
                      _StatusPill(
                        label: s.get('lblDoctors'),
                        selected: _filterProviderType == '1',
                        onTap: () {
                          setState(() => _filterProviderType = '1');
                          _loadAppointments(isFirstLoad: true);
                        },
                      ),
                      _StatusPill(
                        label: s.get('lblDashboardPhysicianAssistance'),
                        selected: _filterProviderType == '2',
                        onTap: () {
                          setState(() => _filterProviderType = '2');
                          _loadAppointments(isFirstLoad: true);
                        },
                      ),
                      _StatusPill(
                        label: s.get('lblDashboardNursingPractioners'),
                        selected: _filterProviderType == '3',
                        onTap: () {
                          setState(() => _filterProviderType = '3');
                          _loadAppointments(isFirstLoad: true);
                        },
                      ),
                    ],
                  ),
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
                            Center(child: Text(s.get('lblRecordNotFound'))),
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(12),
                          itemCount: _items.length + (_hasMore ? 1 : 0),
                          itemBuilder: (_, i) {
                            if (i == _items.length) {
                              return ElevatedButton(
                                onPressed: () {
                                  _currentPage++;
                                  _loadAppointments(isFirstLoad: false);
                                },
                                child: Text(s.get('lblLoadMore')),
                              );
                            }

                            final item = _items[i];
                            final id =
                                int.tryParse(item['id']?.toString() ?? '0') ??
                                    0;
                            final slotId = int.tryParse(
                                    item['slot_id']?.toString() ?? '0') ??
                                0;
                            final pType = int.tryParse(
                                    item['provider_type']?.toString() ?? '1') ??
                                1;
                            final providerId = int.tryParse(
                                    item['provider_id']?.toString() ?? '0') ??
                                0;
                            final type =
                                int.tryParse(item['type']?.toString() ?? '1') ??
                                    1;
                            final status = int.tryParse(
                                    item['status']?.toString() ?? '0') ??
                                0;
                            final approved = int.tryParse(
                                    item['approved']?.toString() ?? '0') ??
                                0;
                            final slotStatus = int.tryParse(
                                    item['slot_status']?.toString() ?? '0') ??
                                0;
                            final zoomStatus = int.tryParse(
                                    item['zoom_status']?.toString() ?? '0') ??
                                0;
                            final paymentStatus = int.tryParse(
                                    item['payment_status']?.toString() ??
                                        '0') ??
                                0;
                            final isInstant = int.tryParse(
                                    item['is_instant_consultation']
                                            ?.toString() ??
                                        '0') ??
                                0;
                            final followUpNo = int.tryParse(
                                    item['follow_up_appointment_no']
                                            ?.toString() ??
                                        '0') ??
                                0;
                            final natId = int.tryParse(
                                    item['provider_nationality_id']
                                            ?.toString() ??
                                        '1') ??
                                1;
                            final curr =
                                DateTimeUtils.currencyForCountryId(natId);
                            final zoomId =
                                item['zoom_session_id']?.toString() ?? '';

                            final formattedDate = isInstant == 1
                                ? DateTimeUtils.addThreeHoursFormatted(
                                    item['created_timestamp']?.toString())
                                : DateTimeUtils.formatAppointmentDateTime(
                                    item['slot_date']?.toString());
                            final startSlot = int.tryParse(
                                    item['start_time']?.toString() ?? '0') ??
                                0;
                            final endSlot = int.tryParse(
                                    item['end_time']?.toString() ?? '0') ??
                                0;
                            final timeRange =
                                '${DateTimeUtils.slotIndexTo12Hour(startSlot)} To ${DateTimeUtils.slotIndexTo12Hour(endSlot)}';

                            final isSelf = _showFamilyBookings == '0';
                            final showGrant = isSelf &&
                                status == 0 &&
                                approved == 1 &&
                                ((type == 1 &&
                                        slotStatus >= 0 &&
                                        slotStatus <= 2) ||
                                    type == 2);
                            final showJoin = isSelf &&
                                status == 0 &&
                                approved == 1 &&
                                type == 1 &&
                                (zoomStatus >= 1 && zoomStatus <= 3) &&
                                ((slotStatus >= 1 && slotStatus <= 2) ||
                                    (slotStatus == 3 && zoomStatus == 3)) &&
                                zoomId.isNotEmpty &&
                                zoomId != 'null';
                            final showMissed = isSelf &&
                                status == 0 &&
                                approved == 1 &&
                                type == 1 &&
                                slotStatus == 2 &&
                                (zoomStatus == 0 || zoomStatus == 2);
                            final showCancel = isSelf &&
                                ((type == 1 &&
                                        status == 0 &&
                                        (approved == 0 ||
                                            (approved == 1 &&
                                                slotStatus == -1))) ||
                                    (type == 2 && status == 0));
                            final showDetails = isSelf &&
                                status == 1 &&
                                approved == 1;
                            final showClaim = (status == -2 ||
                                    status == -3 ||
                                    status == -4 ||
                                    status == -6) &&
                                paymentStatus == 1;

                            final consultLabel = followUpNo == 1
                                ? 'First Follow-up'
                                : followUpNo == 2
                                    ? 'Second Follow-up'
                                    : followUpNo == 3
                                        ? 'Third Follow-up'
                                        : pType == 6
                                            ? 'Free Video Consultation'
                                            : isInstant == 1
                                                ? s.get('lblInstantConsultation')
                                                : 'Normal Consultation';

                            final remSec = _timers[id] ?? 0;
                            final rawTitle = (item['provider_type_title']
                                        ?.toString() ??
                                    '')
                                .toLowerCase();
                            final providerTypeTitle = rawTitle == 'doctor'
                                ? s.get('lblDoctor')
                                : rawTitle == 'physician'
                                    ? s.get('lblPhysicianAssistant')
                                    : rawTitle == 'nursing'
                                        ? s.get('lblNursingPractitioners')
                                        : rawTitle == 'homecare'
                                            ? s.get('lblHomecare')
                                            : (item['provider_type_title']
                                                    ?.toString() ??
                                                '');
                            final mm =
                                (remSec ~/ 60).toString().padLeft(2, '0');
                            final ss =
                                (remSec % 60).toString().padLeft(2, '0');
                            String? timerMsg;
                            if (status == 0 && (approved == 0 || approved == 1)) {
                              if (slotStatus == 0 &&
                                  remSec > 0 &&
                                  isInstant == 0 &&
                                  type == 1) {
                                timerMsg = approved == 1
                                    ? '${s.get('lblYourAppointmentWillStartIn')} $mm:$ss ${s.get('lblMins')}'
                                    : '${s.get('lblWaitingFor')} $providerTypeTitle ${s.get('lblToApproveIn')} $mm:$ss ${s.get('lblMins')}';
                              } else if (slotStatus == 1 &&
                                  zoomStatus == 0 &&
                                  approved == 1 &&
                                  remSec > 0 &&
                                  type == 1) {
                                timerMsg =
                                    '${s.get('lblWaitingFor')} $providerTypeTitle ${s.get('lblToInitiateVideoCall')} $mm:$ss';
                              } else if (slotStatus == 1 && zoomStatus == 1) {
                                timerMsg =
                                    '$providerTypeTitle ${s.get('lblHasInitiatedVideoCall')}';
                              } else if (slotStatus == 2 &&
                                  zoomStatus == 0 &&
                                  remSec > 0 &&
                                  isInstant == 0 &&
                                  type == 1) {
                                timerMsg =
                                    '${s.get('lblIfYouDontWantToContinueWaiting')} $providerTypeTitle" ${s.get('lblInNext')} $mm:$ss ${s.get('lblMins')}';
                              } else if (remSec > 0 &&
                                  isInstant == 1 &&
                                  zoomStatus == 0) {
                                timerMsg =
                                    '${s.get('lblYourAppointmentWillStartInApprox')} $mm:$ss ${s.get('lblMins')}';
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
                              cancelledBanner = s.get('lblSystemMarkedAsMissed');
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
                              statusBadge = s.get('lblMissed');
                              statusBadgeColor = AppColors.red;
                            }
                            if (status == 0 &&
                                approved == 1 &&
                                slotStatus >= 2 &&
                                zoomStatus == 3) {
                              statusBadge =
                                  '${s.get('lblWaitingFor')} $providerTypeTitle ${s.get('lblToComplete')}';
                              statusBadgeColor = AppColors.orange;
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
                                refundBanner =
                                    s.get('lblRefundToWalletSuccess');
                              }
                            }

                            final geo =
                                item['linked_institute_geo_location']
                                        ?.toString() ??
                                    '';

                            return Card(
                              color: Colors.white,
                              margin: const EdgeInsets.only(bottom: 12),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14)),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        AuthNetworkImage(
                                          endpoint: _picEndpoint(pType),
                                          queryParams: {
                                            'userId': providerId,
                                            'docType': pType == 6
                                                ? 'InstitutePic'
                                                : 'ProfilePic',
                                          },
                                          placeholderAsset: pType == 6
                                              ? 'assets/images/homecare_default_profile_image.png'
                                              : 'assets/images/doctor_profile.png',
                                          width: 56,
                                          height: 56,
                                          circular: pType != 6,
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                '${item['provider_type_initial'] ?? ''} ${item['provider_name'] ?? ''}'
                                                    .trim(),
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 15,
                                                  color: AppColors.primary,
                                                ),
                                              ),
                                              Text(
                                                '$consultLabel • $curr ${DateTimeUtils.formatAmount(item['total_amount'])}',
                                                style: const TextStyle(
                                                    fontSize: 12,
                                                    color: AppColors.lightBlue),
                                              ),
                                              Text(
                                                formattedDate,
                                                style: const TextStyle(
                                                    fontSize: 12,
                                                    color: AppColors.greyDark),
                                              ),
                                              if ((item['patient_name']
                                                          ?.toString() ??
                                                      '')
                                                  .isNotEmpty)
                                                Text(
                                                  'Patient: ${item['patient_name']}',
                                                  style: const TextStyle(
                                                      fontSize: 11),
                                                ),
                                            ],
                                          ),
                                        ),
                                        if (type == 2 &&
                                            geo.isNotEmpty &&
                                            geo != 'null')
                                          IconButton(
                                            icon: const Icon(Icons.location_on,
                                                color: AppColors.red),
                                            onPressed: () {
                                              final parts = geo.split(',');
                                              if (parts.length == 2) {
                                                launchUrl(
                                                  Uri.parse(
                                                      'https://maps.google.com/?q=${parts[0].trim()},${parts[1].trim()}'),
                                                  mode: LaunchMode
                                                      .externalApplication,
                                                );
                                              }
                                            },
                                          ),
                                      ],
                                    ),
                                    if (statusBadge != null) ...[
                                      const SizedBox(height: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: statusBadgeColor
                                              .withValues(alpha: 0.12),
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          statusBadge,
                                          style: TextStyle(
                                            color: statusBadgeColor,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                    if (timerMsg != null)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 6),
                                        child: Text(
                                          timerMsg,
                                          style: const TextStyle(
                                            color: AppColors.red,
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    if (cancelledBanner != null)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 6),
                                        child: Text(
                                          cancelledBanner,
                                          style: const TextStyle(
                                            color: AppColors.red,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    if (refundBanner != null)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 6),
                                        child: Text(
                                          refundBanner,
                                          style: const TextStyle(
                                            color: AppColors.green,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 6,
                                      children: [
                                        if (showJoin)
                                          ElevatedButton.icon(
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: AppColors.green,
                                              foregroundColor: Colors.white,
                                            ),
                                            icon: const Icon(Icons.videocam,
                                                size: 16),
                                            label:
                                                Text(s.get('lblJoinSession')),
                                            onPressed: () => _joinChime(item),
                                          ),
                                        if (showGrant)
                                          OutlinedButton(
                                            onPressed: () {
                                              Navigator.of(context).push(
                                                MaterialPageRoute(
                                                  builder: (_) =>
                                                      GrantMedicalAccessScreen(
                                                    grantAccessBundle: {
                                                      'provider_type_title': item[
                                                          'provider_type_title'],
                                                      'provider_type_initial': item[
                                                          'provider_type_initial'],
                                                      'DoctorName':
                                                          item['provider_name'],
                                                      'doctor_id':
                                                          item['doctor_id'],
                                                      'list_id': id,
                                                      'provider_id': providerId,
                                                      'type': pType,
                                                      'city':
                                                          item['provider_city'],
                                                      'region': item[
                                                          'provider_region'],
                                                      'home_care_date':
                                                          item['slot_date'],
                                                      'qualification': item[
                                                          'provider_qualification'],
                                                      'speciality': item[
                                                          'provider_speciality'],
                                                      'slot_date': formattedDate,
                                                      'Time': timeRange,
                                                    },
                                                  ),
                                                ),
                                              );
                                            },
                                            child: Text(s.get(
                                                'lblGrantAccessToMedicalRecords')),
                                          ),
                                        if (showMissed)
                                          OutlinedButton(
                                            onPressed: () => _markMissed(item),
                                            child: Text(s.get('lblMarkAsMissed')),
                                          ),
                                        if (showCancel)
                                          TextButton(
                                            style: TextButton.styleFrom(
                                                foregroundColor: AppColors.red),
                                            onPressed: () =>
                                                _cancelAppointment(item),
                                            child: Text(s.get('lblCancel')),
                                          ),
                                        if (showDetails)
                                          ElevatedButton(
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor:
                                                  AppColors.darkBlue,
                                              foregroundColor: Colors.white,
                                            ),
                                            onPressed: () {
                                              Navigator.of(context).push(
                                                MaterialPageRoute(
                                                  builder: (_) =>
                                                      AppointmentDetailsScreen(
                                                    appointmentDetailsBundle: {
                                                      'list_id': id,
                                                      'provider_id': providerId,
                                                      'follow_up_appointment_no':
                                                          followUpNo,
                                                      'type': pType,
                                                      'region_id':
                                                          item['region_id'],
                                                      'city_id': item['city_id'],
                                                      'nationality_id': natId,
                                                      'DoctorName':
                                                          item['provider_name'],
                                                      'speciality': item[
                                                          'provider_speciality'],
                                                      'qualification': item[
                                                          'provider_qualification'],
                                                      'experience': item[
                                                          'provider_experience'],
                                                      'slot_date': formattedDate,
                                                      'Time': timeRange,
                                                      'fees':
                                                          item['total_amount'],
                                                      'city':
                                                          item['provider_city'],
                                                      'region': item[
                                                          'provider_region'],
                                                      'country': item[
                                                          'provider_country'],
                                                      'provider_type_title': item[
                                                          'provider_type_title'],
                                                      'provider_type_initial': item[
                                                          'provider_type_initial'],
                                                    },
                                                    onNavigateDestination: widget
                                                        .onNavigateDestination,
                                                  ),
                                                ),
                                              );
                                            },
                                            child:
                                                Text(s.get('lblViewDetails')),
                                          ),
                                        if (showClaim) ...[
                                          OutlinedButton(
                                            onPressed: () async {
                                              final done =
                                                  await Navigator.of(context)
                                                      .push<bool>(
                                                MaterialPageRoute(
                                                  builder: (_) => BankListScreen(
                                                    refundBundle: {
                                                      'id': id,
                                                      'slot_id': slotId,
                                                      'type': pType,
                                                      'status': status,
                                                    },
                                                  ),
                                                ),
                                              );
                                              if (done == true) {
                                                _loadAppointments(
                                                    isFirstLoad: true);
                                              }
                                            },
                                            child:
                                                Text(s.get('lblRefundToBank')),
                                          ),
                                          ElevatedButton(
                                            onPressed: () =>
                                                _refundToWallet(id, status),
                                            child: Text(
                                                s.get('lblRefundToWallet')),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _StatusPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(label, style: const TextStyle(fontSize: 12)),
        selected: selected,
        selectedColor: AppColors.darkBlue,
        labelStyle: TextStyle(color: selected ? Colors.white : AppColors.black),
        onSelected: (_) => onTap(),
      ),
    );
  }
}
