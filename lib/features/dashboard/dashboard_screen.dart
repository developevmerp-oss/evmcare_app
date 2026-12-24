import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/services/chime_service.dart';
import '../../core/services/profile_sync_service.dart';
import '../../core/storage/app_preferences.dart';
import '../../core/utils/date_time_utils.dart';
import '../../core/widgets/circular_loader.dart';
import '../../core/widgets/common_widgets.dart';

/// Exact port of Android `Fragment_Dashboard_New.java` & `fragment_dashboard_testing.xml`.
class DashboardScreen extends StatefulWidget {
  final VoidCallback onMenuPressed;
  final void Function(String destination, {Map<String, dynamic>? args})
      onNavigateDestination;

  const DashboardScreen({
    super.key,
    required this.onMenuPressed,
    required this.onNavigateDestination,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with WidgetsBindingObserver {
  Map<String, dynamic>? _nextAppointment;
  Map<String, dynamic>? _preferredPharmacy;
  Map<String, dynamic>? _latestMembership;
  List<Map<String, dynamic>> _wallets = [];

  Timer? _waitingTimer;
  Timer? _autoRefreshTimer;
  DateTime? _waitingEndAt;
  int _remainingSeconds = 0;
  bool _loadingNext = true;
  bool _loadingPharmacy = true;
  bool _loadingMembership = true;

  void _onProfileSynced() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ProfileSyncService.instance.version.addListener(_onProfileSynced);
    _hydrateCachedDashboardData();
    _clearFilterPrefs();
    _refreshAll();
    _autoRefreshTimer = Timer.periodic(const Duration(minutes: 6), (_) {
      if (mounted) _refreshAll();
    });
  }

  void _hydrateCachedDashboardData() {
    final pid = AppPreferences.instance.id;
    if (pid <= 0) return;

    final rawPharm = AppPreferences.instance.getString('cached_pref_pharmacy_$pid');
    if (rawPharm.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawPharm);
        if (decoded is Map && decoded.isNotEmpty) {
          _preferredPharmacy = Map<String, dynamic>.from(decoded);
          _loadingPharmacy = false;
        }
      } catch (_) {}
    }

    final rawMem = AppPreferences.instance.getString('cached_latest_membership_$pid');
    if (rawMem.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawMem);
        if (decoded is Map && decoded.isNotEmpty) {
          _latestMembership = Map<String, dynamic>.from(decoded);
          _loadingMembership = false;
        }
      } catch (_) {}
    }

    final rawWallets = AppPreferences.instance.getString('cached_wallets_$pid');
    if (rawWallets.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawWallets);
        if (decoded is List) {
          _wallets = decoded
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
      } catch (_) {}
    }
  }

  Future<void> _clearFilterPrefs() async {
    await AppPreferences.instance.remove('SelectedRadioButtonId');
    await AppPreferences.instance.remove('professional_data');
  }

  @override
  void dispose() {
    ProfileSyncService.instance.version.removeListener(_onProfileSynced);
    WidgetsBinding.instance.removeObserver(this);
    _waitingTimer?.cancel();
    _autoRefreshTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshAll();
    }
  }

  Future<void> _refreshAll() async {
    await Future.wait([
      ProfileSyncService.instance.syncNow(forceImage: true),
      _callNextAppointmentApi(),
      _loadPreferredPharmacy(),
      _loadLatestMembership(),
      _loadWallets(),
    ]);
  }

  Future<void> _callNextAppointmentApi() async {
    setState(() => _loadingNext = true);
    _waitingTimer?.cancel();
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.slotsBookingNext,
        body: {'approved': 1, 'status': 0},
      );
      if (!mounted) return;
      if (res is Map<String, dynamic>) {
        final code = int.tryParse(res['response_code']?.toString() ?? '0') ?? 0;
        if (code == 200 && res['obj'] is Map) {
          final obj = Map<String, dynamic>.from(res['obj'] as Map);
          setState(() {
            _nextAppointment = obj;
            _loadingNext = false;
          });
          _startWaitingTimerIfNeeded(obj);
          return;
        }
      }
      setState(() {
        _nextAppointment = null;
        _loadingNext = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _nextAppointment = null;
          _loadingNext = false;
        });
      }
    }
  }

  void _startWaitingTimerIfNeeded(Map<String, dynamic> obj) {
    final waitingTime =
        int.tryParse(obj['waiting_time']?.toString() ?? '0') ?? 0;
    if (waitingTime <= 0) {
      _waitingEndAt = null;
      setState(() => _remainingSeconds = 0);
      return;
    }
    _waitingEndAt = DateTime.now().add(Duration(seconds: waitingTime));
    setState(() => _remainingSeconds = waitingTime);
    _waitingTimer?.cancel();
    _waitingTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      final endAt = _waitingEndAt;
      final rem = endAt != null ? endAt.difference(DateTime.now()).inSeconds : 0;
      if (rem <= 0) {
        t.cancel();
        _waitingEndAt = null;
        setState(() => _remainingSeconds = 0);
        _callNextAppointmentApi();
      } else {
        setState(() => _remainingSeconds = rem);
      }
    });
  }

  Future<void> _loadPreferredPharmacy() async {
    final pid = AppPreferences.instance.id;
    if (_preferredPharmacy == null && mounted) {
      setState(() => _loadingPharmacy = true);
    }
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.pharmacyPreferred,
        body: {'param': 'docType=ProfilePic'},
      );
      if (!mounted) return;
      if (res is Map && res.isNotEmpty) {
        final map = Map<String, dynamic>.from(res);
        setState(() => _preferredPharmacy = map);
        if (pid > 0) {
          await AppPreferences.instance.setString(
            'cached_pref_pharmacy_$pid',
            jsonEncode(map),
          );
        }
      } else {
        setState(() => _preferredPharmacy = null);
        if (pid > 0) {
          await AppPreferences.instance.remove('cached_pref_pharmacy_$pid');
        }
      }
    } catch (_) {
      if (mounted && _preferredPharmacy == null) {
        setState(() => _preferredPharmacy = null);
      }
    } finally {
      if (mounted) setState(() => _loadingPharmacy = false);
    }
  }

  Future<void> _loadLatestMembership() async {
    final pid = AppPreferences.instance.id;
    if (_latestMembership == null && mounted) {
      setState(() => _loadingMembership = true);
    }
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.membershipPurchased,
        body: {'param': 'docType=ProfilePic'},
      );
      if (!mounted) return;
      if (res is Map && res.isNotEmpty) {
        final map = Map<String, dynamic>.from(res);
        setState(() => _latestMembership = map);
        if (pid > 0) {
          await AppPreferences.instance.setString(
            'cached_latest_membership_$pid',
            jsonEncode(map),
          );
        }
      } else {
        setState(() => _latestMembership = null);
        if (pid > 0) {
          await AppPreferences.instance.remove('cached_latest_membership_$pid');
        }
      }
    } catch (_) {
      if (mounted && _latestMembership == null) {
        setState(() => _latestMembership = null);
      }
    } finally {
      if (mounted) setState(() => _loadingMembership = false);
    }
  }

  Widget _buildDashboardCardShimmer(BuildContext context, {double height = 115}) {
    return Shimmer.fromColors(
      baseColor: AppColors.greyShimmer,
      highlightColor: Colors.white,
      child: Container(
        height: height,
        width: double.infinity,
        decoration: BoxDecoration(
          color: AppColors.greyShimmer,
          borderRadius: BorderRadius.circular(14),
        ),
      ),
    );
  }

  Future<void> _loadWallets() async {
    final pid = AppPreferences.instance.id;
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.walletListFilter,
        body: {'patient_id': pid},
      );
      if (!mounted) return;
      if (res is List) {
        final list =
            res.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        setState(() => _wallets = list);
        if (pid > 0) {
          await AppPreferences.instance.setString(
            'cached_wallets_$pid',
            jsonEncode(list),
          );
        }
      }
    } catch (_) {}
  }

  Future<void> _joinChimeSession(Map<String, dynamic> appt) async {
    final s = AppStrings.of(context);
    final id = int.tryParse(appt['id']?.toString() ?? '0') ?? 0;
    final doctorName = appt['provider_name']?.toString() ?? '';
    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.videoJoinPatient(id),
        body: {},
      );
      if (!mounted) return;
      LoadingDialog.hide(context);
      if (res is Map && res['obj'] is Map && res['obj']['sessionMetadata'] is Map) {
        final meta =
            Map<String, dynamic>.from(res['obj']['sessionMetadata'] as Map);
        await ChimeService.instance.startVideoCallFromSessionMetadata(
          context: context,
          sessionMetadata: meta,
          doctorName: doctorName,
        );
        if (mounted) {
          _refreshAll();
        }
      }
    } catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.toString());
    }
  }

  Future<void> _markAsMissed(Map<String, dynamic> appt) async {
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
        body: {
          'id': appt['id'],
          'slot_id': appt['slot_id'],
        },
      );
      if (!mounted) return;
      LoadingDialog.hide(context);
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          content: Text(s.get('lblVisitAppointmentScheduleRefund')),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                _callNextAppointmentApi();
              },
              child: Text(s.get('lblCancel')),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                _callNextAppointmentApi();
              },
              child: Text(s.get('lblYes')),
            ),
          ],
        ),
      );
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
    } catch (e) {
      if (mounted) {
        LoadingDialog.hide(context);
        showToast(context, e.toString());
      }
      return;
    }
    if (!mounted) return;
    LoadingDialog.hide(context);

    String selectedReason = s.get('lblSelectReason');
    final seenReasons = <String>{selectedReason};
    final reasonItems = <String>[selectedReason];
    for (final r in reasons) {
      final t = r['text']?.toString().trim() ?? '';
      if (t.isNotEmpty && seenReasons.add(t)) {
        reasonItems.add(t);
      }
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(s.get('lblCancelAppointment')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s.get('lblAreYouSureToCancelAppointment')),
              const SizedBox(height: 12),
              if (reasons.isNotEmpty)
                DropdownButtonFormField<String>(
                  value: selectedReason,
                  isExpanded: true,
                  items: reasonItems
                      .map((r) => DropdownMenuItem<String>(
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
      if (res is Map && res['response_code']?.toString() == '200') {
        showToast(context, s.get('lblAppointmentCancelledSuccessfully'));
        _callNextAppointmentApi();
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.jsonBody?['msg']?.toString() ?? e.message);
    }
  }

  Future<void> _showBookAppointmentSheet() async {
    final s = AppStrings.of(context);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Search for In-Person Appointment',
                    style: const TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppColors.lblBlue,
                    ),
                  ),
                ),
                InkWell(
                  onTap: () => Navigator.of(ctx).pop(),
                  child: const Icon(Icons.close, color: AppColors.lblBlue, size: 22),
                ),
              ],
            ),
            const SizedBox(height: 18),
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () {
                Navigator.of(ctx).pop();
                widget.onNavigateDestination(
                  'ProfessionalList',
                  args: {'videoOrPersonSelected': 1},
                );
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.blueLightStroke),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        s.get('lblProfessionals'),
                        style: const TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.arrow_forward_ios,
                      size: 16,
                      color: AppColors.greyDark,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () {
                Navigator.of(ctx).pop();
                widget.onNavigateDestination('HospitalList');
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.blueLightStroke),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        s.get('lblHospitalsClinics'),
                        style: const TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.arrow_forward_ios,
                      size: 16,
                      color: AppColors.greyDark,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _profilePicEndpoint(int providerType) {
    switch (providerType) {
      case 1:
        return ApiEndpoints.doctorProfilePic;
      case 2:
        return ApiEndpoints.physicianProfilePic;
      case 3:
        return ApiEndpoints.nursingProfilePic;
      case 4:
        return ApiEndpoints.laboratoryProfilePic;
      case 5:
        return ApiEndpoints.imagingProfilePic;
      case 6:
        return ApiEndpoints.homeCareProfilePic;
      default:
        return ApiEndpoints.doctorProfilePic;
    }
  }

  String _nullSafe(dynamic v) {
    final str = v?.toString() ?? '';
    return (str.isEmpty || str == 'null') ? '-' : str;
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final prefs = AppPreferences.instance;
    final fullName = '${prefs.firstName} ${prefs.lastName}'.trim();
    final isAmharic = prefs.preferredLanguageCode == 'am';

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF064E89), Color(0xFF2196BD)],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(20),
                bottomRight: Radius.circular(20),
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Stack(
                children: [
                  Positioned(
                    left: 0,
                    top: 0,
                    child: IgnorePointer(
                      child: Opacity(
                        opacity: 0.28,
                        child: Image.asset(
                          'assets/images/plus.png',
                          width: 52,
                          height: 52,
                          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(
                      top: 4,
                      left: 6,
                      right: 12,
                      bottom: 10,
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Row(
                        children: [
                          IconButton(
                            icon: Image.asset(
                              'assets/images/ic_menu_icon.png',
                              width: 24,
                              height: 24,
                              color: Colors.white,
                              errorBuilder: (_, __, ___) =>
                                  const Icon(Icons.menu, color: Colors.white),
                            ),
                            onPressed: widget.onMenuPressed,
                          ),
                          Expanded(
                            child: Text(
                              '${s.get('lblDashboardHi')} ${fullName.isEmpty ? 'User' : fullName}',
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.all(1),
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                            ),
                            child: AuthNetworkImage(
                              endpoint: ApiEndpoints.getPatientProfile,
                              queryParams: const {'docType': 'ProfilePic'},
                              placeholderAsset: 'assets/images/user_image.jpeg',
                              width: 38,
                              height: 38,
                              circular: true,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _refreshAll,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(15, 14, 15, 16),
                children: [
                  // Top Two Hero Cards (Instant Video Consultation & Book Home Care Services)
                  SizedBox(
                    height: 256,
                    child: Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(18),
                            onTap: () => widget.onNavigateDestination(
                              'InstantConsultation',
                            ),
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFF064E89),
                                    Color(0xFF8D98AD),
                                  ],
                                  begin: Alignment.centerLeft,
                                  end: Alignment.centerRight,
                                ),
                                borderRadius: BorderRadius.circular(15),
                              ),
                              padding: const EdgeInsets.fromLTRB(14, 14, 10, 0),
                              child: Stack(
                                children: [
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        s.get('lblDashboardGet'),
                                        style: const TextStyle(
                                          fontFamily: 'Montserrat',
                                          fontSize: 15,
                                          fontWeight: FontWeight.w500,
                                          color: Colors.white,
                                        ),
                                      ),
                                      Text(
                                        s.get('lblDashboardInstant'),
                                        style: const TextStyle(
                                          fontFamily: 'Montserrat',
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                        ),
                                      ),
                                      Text(
                                        s.get('lblDashboardConsultation'),
                                        style: const TextStyle(
                                          fontFamily: 'Montserrat',
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                          letterSpacing: 0.4,
                                          color: Colors.white,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        s.get('lblDashboardWithWVMCare'),
                                        style: const TextStyle(
                                          fontFamily: 'Montserrat',
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w500,
                                          color: Colors.white,
                                        ),
                                      ),
                                      Expanded(
                                        child: Align(
                                          alignment: Alignment.bottomCenter,
                                          child: Image.asset(
                                            'assets/images/dashboard_main_doctor.png',
                                            fit: BoxFit.contain,
                                            errorBuilder: (_, __, ___) =>
                                                const Icon(
                                              Icons.medical_services,
                                              color: Colors.white,
                                              size: 64,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  Positioned(
                                    top: 0,
                                    right: 0,
                                    child: CircleAvatar(
                                      radius: 12.5,
                                      backgroundColor: Colors.white,
                                      child: const Icon(
                                        Icons.arrow_forward_ios,
                                        size: 12,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(18),
                            onTap: () => widget.onNavigateDestination(
                              'HomeCareList',
                            ),
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [Color(0xFFA3D6EF), Colors.white],
                                  begin: Alignment.centerLeft,
                                  end: Alignment.centerRight,
                                ),
                                borderRadius: BorderRadius.circular(15),
                              ),
                              clipBehavior: Clip.antiAlias,
                              padding: const EdgeInsets.fromLTRB(12, 14, 10, 0),
                              child: Stack(
                                children: [
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        s.get('lblBook'),
                                        style: const TextStyle(
                                          fontFamily: 'Montserrat',
                                          fontSize: 15,
                                          fontWeight: FontWeight.w500,
                                          color: AppColors.lblBlue,
                                        ),
                                      ),
                                      SizedBox(
                                        width: 112,
                                        child: Text(
                                          s.get('lblHomeCareService'),
                                          style: const TextStyle(
                                            fontFamily: 'Montserrat',
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.bold,
                                            color: AppColors.lblBlue,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        s.get('lblDashboardWithWVMCare'),
                                        style: const TextStyle(
                                          fontFamily: 'Montserrat',
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w500,
                                          color: AppColors.greyDark,
                                        ),
                                      ),
                                      Expanded(
                                        child: Align(
                                          alignment: Alignment.bottomCenter,
                                          child: Image.asset(
                                            'assets/images/family_image_dashboard.png',
                                            fit: BoxFit.contain,
                                            errorBuilder: (_, __, ___) =>
                                                const Icon(
                                              Icons.home_repair_service,
                                              color: AppColors.lblBlue,
                                              size: 64,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  Positioned(
                                    top: 0,
                                    right: 0,
                                    child: CircleAvatar(
                                      radius: 12.5,
                                      backgroundColor: AppColors.lblBlue,
                                      child: const Icon(
                                        Icons.arrow_forward_ios,
                                        size: 12,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 15),
                  // Booked Appointments
                  Text(
                    s.get('lblBookedAppointments'),
                    style: const TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 98,
                    child: Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => widget.onNavigateDestination(
                              'ProfessionalList',
                              args: {'videoOrPersonSelected': 2},
                            ),
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: AppColors.blueLightStroke,
                                ),
                              ),
                              padding: const EdgeInsets.all(8),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Image.asset(
                                    'assets/images/dashboard_video.png',
                                    width: 30,
                                    height: 30,
                                    color: AppColors.lblBlue,
                                    errorBuilder: (_, __, ___) => const Icon(
                                      Icons.videocam,
                                      color: AppColors.lblBlue,
                                      size: 30,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    s.get('lblVideoConsultations'),
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontFamily: 'Montserrat',
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.lblBlue,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: _showBookAppointmentSheet,
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: AppColors.blueLightStroke,
                                ),
                              ),
                              padding: const EdgeInsets.all(8),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Image.asset(
                                    'assets/images/dashboard_lab.png',
                                    width: 30,
                                    height: 30,
                                    color: AppColors.lblBlue,
                                    errorBuilder: (_, __, ___) => const Icon(
                                      Icons.local_hospital,
                                      color: AppColors.lblBlue,
                                      size: 30,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    s.get('lblInPersonAppointments'),
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontFamily: 'Montserrat',
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.lblBlue,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 15),
                  // Book Diagnostics Appointments Dark Blue Card
                  Container(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF064E89), Color(0xFF2196BD)],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      ),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    padding: const EdgeInsets.fromLTRB(15, 12, 15, 14),
                    child: Column(
                      children: [
                        Text(
                          s.get('lblBookDiagnosticsAppointments'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () => widget.onNavigateDestination(
                                  'LaboratoryFilter',
                                ),
                                child: Column(
                                  children: [
                                    Container(
                                      width: 86,
                                      height: 86,
                                      decoration: const BoxDecoration(
                                        color: Color(0xFFEAF3FA),
                                        shape: BoxShape.circle,
                                      ),
                                      padding: const EdgeInsets.all(10),
                                      child: Image.asset(
                                        'assets/images/laboratory_profile_transparent.png',
                                        fit: BoxFit.contain,
                                        errorBuilder: (_, __, ___) =>
                                            const Icon(
                                          Icons.science,
                                          color: AppColors.darkBlue,
                                          size: 40,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      s.get('lblLaboratoryCentersNewLine'),
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontFamily: 'Montserrat',
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            Expanded(
                              child: InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () => widget.onNavigateDestination(
                                  'ImagineCenterFilter',
                                ),
                                child: Column(
                                  children: [
                                    Container(
                                      width: 86,
                                      height: 86,
                                      decoration: const BoxDecoration(
                                        color: Color(0xFFEAF3FA),
                                        shape: BoxShape.circle,
                                      ),
                                      padding: const EdgeInsets.all(10),
                                      child: Image.asset(
                                        'assets/images/imaging_profile_transparent.png',
                                        fit: BoxFit.contain,
                                        errorBuilder: (_, __, ___) =>
                                            const Icon(
                                          Icons.biotech,
                                          color: AppColors.darkBlue,
                                          size: 40,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      s.get('lblImagingCentersNewLine'),
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontFamily: 'Montserrat',
                                        fontWeight: FontWeight.w600,
                                        fontSize: 12,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 15),
                  // Preferred Pharmacy Card
                  if (_loadingPharmacy && _preferredPharmacy == null)
                    _buildDashboardCardShimmer(
                      context,
                      height: MediaQuery.sizeOf(context).width < 360 ? 110 : 120,
                    )
                  else if (_preferredPharmacy == null)
                    InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () =>
                          widget.onNavigateDestination('FindPharmacy'),
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.blueLightStroke),
                        ),
                        padding: const EdgeInsets.all(15),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    s.get('lblSearchAndMarkPreferredPharmacy'),
                                    style: const TextStyle(
                                      fontFamily: 'Montserrat',
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.lblBlue,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.background,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: AppColors.greyLight,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.search,
                                          size: 16,
                                          color: AppColors.greyLight,
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          s.get('lblSearch'),
                                          style: const TextStyle(
                                            fontFamily: 'Montserrat',
                                            fontSize: 13,
                                            color: AppColors.greyLight,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Image.asset(
                              'assets/images/search_pharmacy.png',
                              width: 86,
                              height: 92,
                              fit: BoxFit.contain,
                              errorBuilder: (_, __, ___) => const Icon(
                                Icons.local_pharmacy,
                                size: 64,
                                color: AppColors.darkBlue,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () =>
                          widget.onNavigateDestination('FindPharmacy'),
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.blueLightStroke),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Row(
                          children: [
                            Container(
                              width: 3,
                              height: 54,
                              color: AppColors.red,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    s.get('lblYourSelectedPharmacyStore'),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontFamily: 'Montserrat',
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.lblBlue,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(10),
                                        child: Image.asset(
                                          'assets/images/pharmacy_store_default_pic.png',
                                          width: 68,
                                          height: 68,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) =>
                                              const Icon(
                                            Icons.local_pharmacy,
                                            size: 48,
                                            color: AppColors.darkBlue,
                                          ),
                                        ),
                                      ),
                                      Container(
                                        width: 1,
                                        height: 64,
                                        margin: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                        ),
                                        color: AppColors.greyLight.withValues(
                                          alpha: 0.4,
                                        ),
                                      ),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              _preferredPharmacy![
                                                          'store_name']
                                                      ?.toString() ??
                                                  '',
                                              style: const TextStyle(
                                                fontFamily: 'Montserrat',
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                                color: AppColors.primary,
                                              ),
                                            ),
                                            if ((_preferredPharmacy!['mobile']
                                                        ?.toString() ??
                                                    '')
                                                .isNotEmpty)
                                              Text(
                                                _preferredPharmacy!['mobile']
                                                    .toString(),
                                                style: const TextStyle(
                                                  fontFamily: 'Montserrat',
                                                  fontSize: 13,
                                                  color: AppColors.lightBlue,
                                                ),
                                              ),
                                            const SizedBox(height: 4),
                                            Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                const Icon(
                                                  Icons.place,
                                                  size: 16,
                                                  color: AppColors.greyDark,
                                                ),
                                                const SizedBox(width: 4),
                                                Expanded(
                                                  child: Text(
                                                    '${_nullSafe(_preferredPharmacy!['shop_no'])}, '
                                                    '${_nullSafe(_preferredPharmacy!['street'])}, '
                                                    '${_nullSafe(_preferredPharmacy!['city'])}, '
                                                    '${_nullSafe(_preferredPharmacy!['region'])}, '
                                                    '${_nullSafe(_preferredPharmacy!['country'])}',
                                                    style: const TextStyle(
                                                      fontFamily: 'Montserrat',
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: AppColors.greyDark,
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
                                  const SizedBox(height: 8),
                                  Padding(
                                    padding: const EdgeInsets.only(right: 12),
                                    child: Align(
                                      alignment: Alignment.centerRight,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 8,
                                        ),
                                        decoration: BoxDecoration(
                                          gradient: const LinearGradient(
                                            colors: [
                                              Color(0xFF064E89),
                                              Color(0xFF2196BD),
                                            ],
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        child: Text(
                                          s.get('lblChangePreference'),
                                          style: const TextStyle(
                                            fontFamily: 'Montserrat',
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 15),
                  // Your Healthcare Plan Card
                  if (_loadingMembership && _latestMembership == null)
                    _buildDashboardCardShimmer(
                      context,
                      height: MediaQuery.sizeOf(context).width < 360 ? 110 : 120,
                    )
                  else if (_latestMembership == null)
                    InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => widget.onNavigateDestination(
                        'MembershipPlanList',
                      ),
                      child: Container(
                        height: 120,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.blueLightStroke,
                            width: 0.8,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Image.asset(
                          isAmharic
                              ? 'assets/images/dashboard_membership_amharic.png'
                              : 'assets/images/dashboard_membership.png',
                          width: double.infinity,
                          height: 120,
                          fit: BoxFit.fill,
                          errorBuilder: (_, __, ___) => Center(
                            child: Text(s.get('lblMembershipPlanListTitle')),
                          ),
                        ),
                      ),
                    )
                  else
                    InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => widget.onNavigateDestination(
                        'MembershipPlanPurchasedList',
                      ),
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.blueLightStroke),
                        ),
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                        child: Column(
                          children: [
                            Text(
                              s.get('lblYourHealthcarePlan'),
                              style: const TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: AppColors.lblBlue,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: Image.asset(
                                    'assets/images/dashboard_purchased_plan.jpg',
                                    width: 75,
                                    height: 75,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => const Icon(
                                      Icons.card_membership,
                                      color: AppColors.darkBlue,
                                      size: 48,
                                    ),
                                  ),
                                ),
                                Container(
                                  width: 1,
                                  height: 60,
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  color: AppColors.greyLight.withValues(
                                    alpha: 0.4,
                                  ),
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _latestMembership!['title']
                                                ?.toString() ??
                                            '',
                                        style: const TextStyle(
                                          fontFamily: 'Montserrat',
                                          fontSize: 17,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 9,
                                        ),
                                        decoration: BoxDecoration(
                                          gradient: const LinearGradient(
                                            colors: [
                                              Color(0xFF064E89),
                                              Color(0xFF2196BD),
                                            ],
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          s.get(
                                            'lblCheckHealthcarePlanDetails',
                                          ),
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            fontFamily: 'Montserrat',
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 15),
                  // Upload Medical Records Card
                  InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => widget.onNavigateDestination('MedicalHistory'),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.blueLightStroke),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 18,
                      ),
                      child: Row(
                        children: [
                          Image.asset(
                            'assets/images/medical_history_dashboard.png',
                            width: 40,
                            height: 40,
                            errorBuilder: (_, __, ___) => const Icon(
                              Icons.folder_shared,
                              color: AppColors.darkBlue,
                              size: 36,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              s.get('lblUploadMedicalRecords').replaceAll(
                                    '\n',
                                    ' ',
                                  ),
                              style: const TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                          const CircleAvatar(
                            radius: 15,
                            backgroundColor: Color(0xFF064E89),
                            child: Icon(
                              Icons.arrow_forward_ios,
                              size: 13,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 15),
                  // Your Wallets 3-Column Card
                  if (_wallets.isNotEmpty)
                    InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () =>
                          widget.onNavigateDestination('EVMWalletList'),
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.blueLightStroke),
                        ),
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          children: [
                            Text(
                              s.get('lblYourWallets'),
                              style: const TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: AppColors.lblBlue,
                              ),
                            ),
                            const SizedBox(height: 10),
                            GridView.builder(
                              padding: EdgeInsets.zero,
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: _wallets.length,
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 3,
                                crossAxisSpacing: 8,
                                mainAxisSpacing: 8,
                                childAspectRatio: 1.45,
                              ),
                              itemBuilder: (_, idx) {
                                final w = _wallets[idx];
                                final cid = int.tryParse(
                                      w['country_id']?.toString() ?? '1',
                                    ) ??
                                    1;
                                final country = w['country']?.toString() ?? '';
                                final formattedVal =
                                    DateTimeUtils.formatAmount(w['amount'] ?? 0);
                                final amountStr =
                                    cid == 1
                                        ? '${s.get('lblETB')} $formattedVal'
                                        : (cid == 62 || cid == 63)
                                            ? 'USD $formattedVal'
                                            : formattedVal;
                                return Container(
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(13),
                                    border: Border.all(
                                      color: AppColors.cardStroke,
                                    ),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 8,
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        country,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontFamily: 'Montserrat',
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: AppColors.lblBlue,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        amountStr,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontFamily: 'Montserrat',
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: AppColors.lblBlue,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  SizedBox(height: MediaQuery.of(context).padding.bottom),
                ],
              ),
            ),
          ),
          // Pinned Bottom Next Appointment Card matching Android `rl_main_doctor`
          if (!_loadingNext && _nextAppointment != null)
            SafeArea(
              top: false,
              child: _buildNextAppointmentCard(context, _nextAppointment!),
            ),
        ],
      ),
    );
  }

  Widget _buildNextAppointmentCard(
      BuildContext context, Map<String, dynamic> appt) {
    final s = AppStrings.of(context);
    final providerType =
        int.tryParse(appt['provider_type']?.toString() ?? '1') ?? 1;
    final providerId =
        int.tryParse(appt['provider_id']?.toString() ?? '0') ?? 0;
    final type = int.tryParse(appt['type']?.toString() ?? '1') ?? 1;
    final status = int.tryParse(appt['status']?.toString() ?? '0') ?? 0;
    final approved = int.tryParse(appt['approved']?.toString() ?? '0') ?? 0;
    final slotStatus =
        int.tryParse(appt['slot_status']?.toString() ?? '0') ?? 0;
    final zoomStatus =
        int.tryParse(appt['zoom_status']?.toString() ?? '0') ?? 0;
    final isInstant =
        int.tryParse(appt['is_instant_consultation']?.toString() ?? '0') ?? 0;
    final zoomSessionId = appt['zoom_session_id']?.toString() ?? '';

    final startSlot = int.tryParse(appt['start_time']?.toString() ?? '0') ?? 0;
    final endSlot = int.tryParse(appt['end_time']?.toString() ?? '0') ?? 0;
    final timeRange =
        '${DateTimeUtils.slotIndexTo12Hour(startSlot)} To ${DateTimeUtils.slotIndexTo12Hour(endSlot)}';

    final formattedDate = isInstant == 1
        ? DateTimeUtils.addThreeHoursFormatted(
            appt['created_timestamp']?.toString())
        : DateTimeUtils.formatAppointmentDateTime(appt['slot_date']?.toString());

    final geoLocation = (providerType < 4
            ? appt['linked_institute_geo_location']
            : appt['geo_location'])
        ?.toString() ??
        '';

    final showGrantAccess = status == 0 &&
        approved == 1 &&
        (providerType < 4 || providerType == 6) &&
        slotStatus >= 0 &&
        slotStatus <= 2;
    final showJoin = status == 0 &&
        approved == 1 &&
        type == 1 &&
        (zoomStatus == 1 || zoomStatus == 2 || zoomStatus == 3) &&
        ((slotStatus == 1 || slotStatus == 2 || isInstant == 1) &&
            slotStatus != 4) &&
        zoomSessionId.isNotEmpty &&
        zoomSessionId != 'null';
    final showMarkMissed = status == 0 &&
        approved == 1 &&
        type == 1 &&
        slotStatus == 2 &&
        (zoomStatus == 0 || zoomStatus == 2);
    final showCancel = (providerType == 1 ||
            providerType == 2 ||
            providerType == 3 ||
            providerType == 6)
        ? (status == 0 &&
            (approved == 0 ||
                (type == 2 ||
                    (type == 1 && approved == 1 && slotStatus == -1))) &&
            zoomStatus == 0)
        : (status == 0 &&
            (approved == 0 || approved == 1) &&
            slotStatus == 0 &&
            zoomStatus == 0);

    final mins = (_remainingSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (_remainingSeconds % 60).toString().padLeft(2, '0');
    final rawTitle = appt['provider_type_title']?.toString() ?? 'null';
    String providerTitle = '';
    if (rawTitle == 'null' || rawTitle.isEmpty) {
      if (providerType == 1) {
        providerTitle = 'Doctor';
      } else if (providerType == 2) {
        providerTitle = 'Physician';
      } else if (providerType == 3) {
        providerTitle = 'Nursing';
      }
    } else {
      providerTitle =
          rawTitle[0].toUpperCase() + rawTitle.substring(1);
    }

    String? timerBannerText;
    var showHeaderTimerDigits = false;
    var showInsideInstantBanner = false;
    if (_remainingSeconds > 0 && status == 0 && (approved == 0 || approved == 1)) {
      if (slotStatus == 0 && isInstant == 0) {
        timerBannerText = approved == 1
            ? s.get('lblYourAppointmentWillStartIn')
            : '${s.get('lblWaitingFor')} $rawTitle ${s.get('lblToApproveIn')}';
        showHeaderTimerDigits = true;
      } else if (slotStatus == 1 && zoomStatus == 0 && type == 1) {
        timerBannerText =
            '${s.get('lblWaitingFor')} $rawTitle ${s.get('lblToInitiateVideoCall')}';
        showHeaderTimerDigits = true;
      } else if (slotStatus == 1 && zoomStatus == 1) {
        timerBannerText = '$rawTitle ${s.get('lblHasInitiatedVideoCall')}';
        showHeaderTimerDigits = true;
      } else if (slotStatus == 2 && (zoomStatus == 0 || zoomStatus == 2)) {
        timerBannerText = '$providerTitle ${s.get('lblMissedAppointmentRefund')}';
        showHeaderTimerDigits = true;
      } else if (isInstant == 1 && zoomStatus < 3) {
        showInsideInstantBanner = true;
      }
    }

    final qualification = appt['provider_qualification']?.toString() ?? 'null';
    final speciality = appt['provider_speciality']?.toString() ?? 'null';
    final linkedInstituteName =
        appt['linked_institute_name']?.toString() ?? '';
    final linkedInstituteAddress =
        appt['linked_institute_full_address']?.toString() ?? '';
    final providerAddress = appt['provider_address']?.toString() ?? '';
    final providerCity = appt['provider_city']?.toString() ?? '';
    final providerRegion = appt['provider_region']?.toString() ?? '';
    final providerCountry = appt['provider_country']?.toString() ?? '';

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Color(0x22000000),
            blurRadius: 8,
            offset: Offset(0, -2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (timerBannerText != null)
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF064E89), Color(0xFF2196BD)],
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      timerBannerText,
                      style: const TextStyle(
                        fontFamily: 'Roboto',
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  if (showHeaderTimerDigits)
                    Text(
                      '$mins:$secs',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(15, 10, 15, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (showInsideInstantBanner) ...[
                  Text(
                    '${s.get('lblYourAppointmentWillStartInApprox')} $mins:$secs ${s.get('lblMins')}',
                    style: const TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                if (providerType == 6)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AuthNetworkImage(
                        endpoint: _profilePicEndpoint(providerType),
                        queryParams: {
                          'userId': providerId,
                          'docType': 'InstitutePic',
                        },
                        placeholderAsset:
                            'assets/images/homecare_default_profile_image.png',
                        width: 96,
                        height: 90,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              appt['provider_name']?.toString() ?? '',
                              style: const TextStyle(
                                fontFamily: 'Roboto',
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CircleAvatar(
                                  radius: 10,
                                  backgroundColor: const Color(0xFFEAF3FA),
                                  child: Image.asset(
                                    'assets/images/ic_location_blue.png',
                                    width: 13,
                                    height: 13,
                                    errorBuilder: (_, __, ___) => const Icon(
                                      Icons.location_on,
                                      size: 13,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    '$providerCity, $providerRegion',
                                    style: const TextStyle(
                                      fontFamily: 'Montserrat',
                                      fontWeight: FontWeight.w600,
                                      fontSize: 12,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                CircleAvatar(
                                  radius: 10,
                                  backgroundColor: const Color(0xFFEAF3FA),
                                  child: Image.asset(
                                    'assets/images/ic_calendar_tool.png',
                                    width: 13,
                                    height: 13,
                                    errorBuilder: (_, __, ___) => const Icon(
                                      Icons.calendar_today,
                                      size: 12,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    formattedDate,
                                    style: const TextStyle(
                                      fontFamily: 'Montserrat',
                                      fontWeight: FontWeight.w600,
                                      fontSize: 12,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  )
                else
                  Row(
                    children: [
                      AuthNetworkImage(
                        endpoint: _profilePicEndpoint(providerType),
                        queryParams: {
                          'userId': providerId,
                          'docType': providerType >= 4
                              ? (providerType == 6 ? 'InstitutePic' : 'StorePic')
                              : 'ProfilePic',
                        },
                        placeholderAsset: providerType == 2
                            ? 'assets/images/physician_profile.png'
                            : providerType == 3
                                ? 'assets/images/nursing_profile.png'
                                : 'assets/images/doctor_profile.png',
                        width: 95,
                        height: 100,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      const SizedBox(width: 8),
                      const DashedDividerVertical(height: 92),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              providerId != 0
                                  ? (providerType < 4
                                      ? '${appt['provider_type_initial'] ?? ''} ${appt['provider_name'] ?? ''}'
                                          .trim()
                                      : (appt['provider_name']?.toString() ??
                                          ''))
                                  : '${s.get('lblAwaiting')} $providerTitle ${s.get('lblAllocation')}',
                              style: const TextStyle(
                                fontFamily: 'Montserrat',
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: AppColors.primary,
                              ),
                            ),
                            if (providerId != 0 &&
                                providerType < 4 &&
                                qualification != 'null' &&
                                qualification.isNotEmpty)
                              Text(
                                speciality != 'null' && speciality.isNotEmpty
                                    ? '$qualification - $speciality'
                                    : qualification,
                                style: const TextStyle(
                                  fontFamily: 'Montserrat',
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.lightBlue,
                                ),
                              ),
                            Text(
                              type == 1
                                  ? s.get('lblVideoConsultation')
                                  : s.get('lblInPersonAppointment'),
                              style: const TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: AppColors.lightBlue,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Row(
                              children: [
                                CircleAvatar(
                                  radius: 10,
                                  backgroundColor: const Color(0xFFEAF3FA),
                                  child: Image.asset(
                                    'assets/images/ic_calendar_tool.png',
                                    width: 13,
                                    height: 13,
                                    errorBuilder: (_, __, ___) => const Icon(
                                      Icons.calendar_today,
                                      size: 12,
                                      color: AppColors.primary,
                                    ),
                                  ),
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
                          ],
                        ),
                      ),
                    ],
                  ),
                if (type == 2 && providerType < 6) ...[
                  const Divider(height: 14, color: AppColors.greyLight),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        radius: 10,
                        backgroundColor: const Color(0xFFEAF3FA),
                        child: Image.asset(
                          'assets/images/ic_location_blue.png',
                          width: 13,
                          height: 13,
                          errorBuilder: (_, __, ___) => const Icon(
                            Icons.location_on,
                            size: 13,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              providerType < 4
                                  ? (linkedInstituteName != 'null'
                                      ? linkedInstituteName
                                      : '')
                                  : '$providerAddress, $providerCity, $providerRegion, $providerCountry',
                              style: const TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primary,
                              ),
                            ),
                            if (providerType < 4 &&
                                linkedInstituteAddress.isNotEmpty &&
                                linkedInstituteAddress != 'null')
                              Text(
                                linkedInstituteAddress,
                                style: const TextStyle(
                                  fontFamily: 'Montserrat',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.primary,
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (geoLocation.isNotEmpty && geoLocation != 'null')
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          icon: const Icon(
                            Icons.location_on,
                            color: AppColors.red,
                            size: 20,
                          ),
                          onPressed: () async {
                            final parts = geoLocation.split(',');
                            if (parts.length == 2) {
                              final lat = double.tryParse(parts[0].trim());
                              final lng = double.tryParse(parts[1].trim());
                              if (lat != null && lng != null) {
                                await launchUrl(
                                  Uri.parse(
                                    'https://maps.google.com/?q=$lat,$lng',
                                  ),
                                  mode: LaunchMode.externalApplication,
                                );
                                return;
                              }
                            }
                            showToast(context, s.get('lblInvalidLocation'));
                          },
                        ),
                    ],
                  ),
                  const Divider(height: 12, color: AppColors.greyLight),
                ],
                if (showGrantAccess || showJoin || showMarkMissed || showCancel)
                  const SizedBox(height: 8),
                if (showGrantAccess || showJoin)
                  Row(
                    children: [
                      if (showGrantAccess)
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () {
                              widget.onNavigateDestination(
                                'GrantAccess',
                                args: {
                                  'doctor_id': appt['doctor_id'],
                                  'list_id': appt['id'],
                                  'provider_id': appt['provider_id'],
                                  'DoctorName': appt['provider_name'],
                                  'qualification':
                                      appt['provider_qualification'],
                                  'speciality': appt['provider_speciality'],
                                  'city': appt['provider_city'],
                                  'region': appt['provider_region'],
                                  'home_care_date': formattedDate,
                                  'Time': timeRange,
                                  'slot_date': formattedDate,
                                  'type': providerType,
                                  'provider_type_title':
                                      appt['provider_type_title'],
                                  'provider_type_initial':
                                      appt['provider_type_initial'],
                                },
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFF064E89),
                                    Color(0xFF2196BD),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                s.get('lblgrantMedicalRecord'),
                                style: const TextStyle(
                                  fontFamily: 'Roboto',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (showGrantAccess && showJoin)
                        const SizedBox(width: 10),
                      if (showJoin)
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: AppColors.lightBlue),
                              foregroundColor: AppColors.lightBlue,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            onPressed: () => _joinChimeSession(appt),
                            child: Text(
                              s.get('lblJoinSession'),
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ),
                    ],
                  ),
                if ((showGrantAccess || showJoin) &&
                    (showMarkMissed || showCancel))
                  const SizedBox(height: 8),
                if (showMarkMissed || showCancel)
                  Row(
                    children: [
                      if (showMarkMissed)
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: AppColors.lightBlue),
                              foregroundColor: AppColors.lightBlue,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            onPressed: () => _markAsMissed(appt),
                            child: Text(
                              '${s.get('lblMarkAsMissedBy')} $providerTitle',
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ),
                      if (showMarkMissed && showCancel)
                        const SizedBox(width: 10),
                      if (showCancel)
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.red,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            onPressed: () => _cancelAppointment(appt),
                            child: Text(
                              s.get('lblCancelAppointment'),
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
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
    );
  }
}
