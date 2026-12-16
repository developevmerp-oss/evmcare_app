import 'dart:async';
import 'package:flutter/material.dart';
import 'package:html/parser.dart' as html_parser;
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

/// Exact port of Android `Fragment_Dashboard_New.java`.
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

class _DashboardScreenState extends State<DashboardScreen> {
  Map<String, dynamic>? _nextAppointment;
  int _followUpCount = 0;
  Map<String, dynamic>? _preferredPharmacy;
  Map<String, dynamic>? _latestMembership;
  List<Map<String, dynamic>> _wallets = [];

  Timer? _waitingTimer;
  int _remainingSeconds = 0;
  bool _loadingNext = true;

  @override
  void initState() {
    super.initState();
    _clearFilterPrefs();
    _refreshAll();
  }

  Future<void> _clearFilterPrefs() async {
    await AppPreferences.instance.remove('SelectedRadioButtonId');
    await AppPreferences.instance.remove('professional_data');
  }

  @override
  void dispose() {
    _waitingTimer?.cancel();
    super.dispose();
  }

  Future<void> _refreshAll() async {
    await Future.wait([
      _callNextAppointmentApi(),
      _loadDashboardStats(),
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
      setState(() => _remainingSeconds = 0);
      return;
    }
    setState(() => _remainingSeconds = waitingTime);
    _waitingTimer?.cancel();
    _waitingTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_remainingSeconds <= 1) {
        t.cancel();
        setState(() => _remainingSeconds = 0);
        _callNextAppointmentApi();
      } else {
        setState(() => _remainingSeconds--);
      }
    });
  }

  Future<void> _loadDashboardStats() async {
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.dashboardStats,
        body: {'param': 'docType=ProfilePic'},
      );
      if (!mounted) return;
      if (res is Map) {
        setState(() {
          _followUpCount =
              int.tryParse(res['follow_up_count']?.toString() ?? '0') ?? 0;
          // Note: Android checks video_consultation_cunt & institute_appointment_count
          // and keeps both badge views GONE in active code; only follow_up_count shows.
        });
      }
    } catch (_) {}
  }

  Future<void> _loadPreferredPharmacy() async {
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.pharmacyPreferred,
        body: {'param': 'docType=ProfilePic'},
      );
      if (!mounted) return;
      if (res is Map && res.isNotEmpty) {
        setState(
            () => _preferredPharmacy = Map<String, dynamic>.from(res));
      } else {
        setState(() => _preferredPharmacy = null);
      }
    } catch (_) {
      if (mounted) setState(() => _preferredPharmacy = null);
    }
  }

  Future<void> _loadLatestMembership() async {
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.membershipPurchased,
        body: {'param': 'docType=ProfilePic'},
      );
      if (!mounted) return;
      if (res is Map && res.isNotEmpty) {
        setState(
            () => _latestMembership = Map<String, dynamic>.from(res));
      } else {
        setState(() => _latestMembership = null);
      }
    } catch (_) {
      if (mounted) setState(() => _latestMembership = null);
    }
  }

  Future<void> _loadWallets() async {
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.walletListFilter,
        body: {'patient_id': AppPreferences.instance.id},
      );
      if (!mounted) return;
      if (res is List) {
        setState(() {
          _wallets =
              res.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        });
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

    String? selectedReason =
        reasons.isNotEmpty ? reasons.first['text']?.toString() : null;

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
                  items: reasons
                      .map((r) => DropdownMenuItem<String>(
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
      final res = await ApiClient.instance.post(
        ApiEndpoints.appointmentCancelForAll,
        body: {
          'id': appt['id'],
          'slot_id': appt['slot_id'],
          'reason_for_cancellation': selectedReason ?? '',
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
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              s.get('lblBookAppointment'),
              style: const TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 16),
            ListTile(
              leading: const Icon(Icons.medical_services, color: AppColors.darkBlue),
              title: Text(s.get('lblSearchProfessionals')),
              onTap: () {
                Navigator.of(ctx).pop();
                widget.onNavigateDestination(
                  'ProfessionalList',
                  args: {'videoOrPersonSelected': 1},
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.local_hospital, color: AppColors.darkBlue),
              title: Text(s.get('lblHospitalsClinics')),
              onTap: () {
                Navigator.of(ctx).pop();
                widget.onNavigateDestination('HospitalList');
              },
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

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final prefs = AppPreferences.instance;
    final fullName = '${prefs.firstName} ${prefs.lastName}'.trim();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          Container(
            decoration: const BoxDecoration(
              color: AppColors.darkBlue,
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(22),
                bottomRight: Radius.circular(22),
              ),
            ),
            padding: EdgeInsets.only(
              top: MediaQuery.of(context).padding.top + 10,
              left: 14,
              right: 14,
              bottom: 16,
            ),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.menu, color: Colors.white),
                  onPressed: widget.onMenuPressed,
                ),
                AuthNetworkImage(
                  endpoint: ApiEndpoints.getPatientProfile,
                  queryParams: const {'docType': 'ProfilePic'},
                  placeholderAsset: 'assets/images/user_image.png',
                  width: 44,
                  height: 44,
                  circular: true,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${s.get('lblDashboardHi')}, ${fullName.isEmpty ? 'User' : fullName}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        s.get('lblDashboard'),
                        style: const TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 12,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _refreshAll,
              child: ListView(
                padding: const EdgeInsets.all(14),
                children: [
                  if (!_loadingNext && _nextAppointment != null)
                    _buildNextAppointmentCard(context, _nextAppointment!),
                  const SizedBox(height: 8),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: 1.35,
                    children: [
                      _DashboardActionTile(
                        title: s.get('lblInstantConsultation'),
                        imageAsset: 'assets/images/dashboard_video.png',
                        color: const Color(0xFF064E89),
                        onTap: () => widget.onNavigateDestination('InstantConsultation'),
                      ),
                      _DashboardActionTile(
                        title: s.get('lblVideoConsultation'),
                        imageAsset: 'assets/images/dashboard_main_doctor.png',
                        color: const Color(0xFF1F3257),
                        onTap: () => widget.onNavigateDestination(
                          'ProfessionalList',
                          args: {'videoOrPersonSelected': 2},
                        ),
                      ),
                      _DashboardActionTile(
                        title: s.get('lblBookAppointment'),
                        imageAsset: 'assets/images/dashboarf_calender.png',
                        color: const Color(0xFF2196BD),
                        onTap: _showBookAppointmentSheet,
                      ),
                      _DashboardActionTile(
                        title: s.get('lblHomeCares'),
                        imageAsset: 'assets/images/dashboard_lab.png',
                        color: const Color(0xFF233861),
                        onTap: () => widget.onNavigateDestination('HomeCareList'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Follow-up Appointments Banner
                  Card(
                    color: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: ListTile(
                      leading: Image.asset(
                        'assets/images/dashboard_follow_up.png',
                        width: 40,
                        height: 40,
                        errorBuilder: (_, __, ___) =>
                            const Icon(Icons.event_repeat, color: AppColors.darkBlue),
                      ),
                      title: Text(
                        s.get('lblFollowUpAppointments'),
                        style: const TextStyle(
                          fontFamily: 'Montserrat',
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      trailing: _followUpCount > 0
                          ? CircleAvatar(
                              radius: 13,
                              backgroundColor: AppColors.red,
                              child: Text(
                                '$_followUpCount',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            )
                          : const Icon(Icons.chevron_right),
                      onTap: () {
                        if (_followUpCount > 0) {
                          widget.onNavigateDestination(
                            'ProfessionalAppointmentList',
                          );
                        } else {
                          showDialog<void>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              content: Text(
                                  s.get('lblNoFollowUpAppointmentRequested')),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.of(ctx).pop(),
                                  child: Text(s.get('lblOk')),
                                ),
                              ],
                            ),
                          );
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Specialists & Diagnostics Horizontal Strip
                  Text(
                    s.get('lblServices'),
                    style: const TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 112,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        _ServiceChip(
                          title: s.get('lblDoctors'),
                          asset: 'assets/images/dashboard_doctor.jpg',
                          onTap: () => widget.onNavigateDestination('DoctorList'),
                        ),
                        _ServiceChip(
                          title: s.get('lblDashboardPhysicianAssistance'),
                          asset: 'assets/images/dashboard_physician.jpg',
                          onTap: () => widget.onNavigateDestination('PhysicianList'),
                        ),
                        _ServiceChip(
                          title: s.get('lblDashboardNursingPractioners'),
                          asset: 'assets/images/dashboard_nursing.jpg',
                          onTap: () => widget.onNavigateDestination('NursingList'),
                        ),
                        _ServiceChip(
                          title: s.get('lblDashboardLaboratoryCenters'),
                          asset: 'assets/images/dashboard_laboratory.jpg',
                          onTap: () =>
                              widget.onNavigateDestination('LaboratoryFilter'),
                        ),
                        _ServiceChip(
                          title: s.get('lblDashboardImagingCenters'),
                          asset: 'assets/images/dashboard_imaging.jpg',
                          onTap: () =>
                              widget.onNavigateDestination('ImagineCenterFilter'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Wallet summary
                  if (_wallets.isNotEmpty) ...[
                    Card(
                      color: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => widget.onNavigateDestination('EVMWalletList'),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              const Icon(Icons.account_balance_wallet,
                                  color: AppColors.darkBlue, size: 32),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      s.get('lblSearchWallet'),
                                      style: const TextStyle(
                                        fontFamily: 'Montserrat',
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Wrap(
                                      spacing: 12,
                                      children: _wallets.map((w) {
                                        final cid = int.tryParse(
                                                w['country_id']?.toString() ??
                                                    '1') ??
                                            1;
                                        final curr =
                                            DateTimeUtils.currencyForCountryId(
                                                cid);
                                        return Text(
                                          '$curr ${w['amount'] ?? 0}',
                                          style: const TextStyle(
                                            color: AppColors.green,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(Icons.chevron_right),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  // Membership Plan Card
                  Card(
                    color: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => widget.onNavigateDestination(
                        _latestMembership != null
                            ? 'MembershipPlanPurchasedList'
                            : 'MembershipPlanList',
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Image.asset(
                              'assets/images/dashboard_membership.png',
                              width: 48,
                              height: 48,
                              errorBuilder: (_, __, ___) => const Icon(
                                Icons.card_membership,
                                color: AppColors.darkBlue,
                                size: 36,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _latestMembership != null
                                  ? Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _latestMembership!['title']
                                                  ?.toString() ??
                                              '',
                                          style: const TextStyle(
                                            fontFamily: 'Montserrat',
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          html_parser.parse(_latestMembership![
                                                      'description']
                                                  ?.toString() ??
                                              '')
                                              .body
                                              ?.text ??
                                              '',
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.greyDark,
                                          ),
                                        ),
                                      ],
                                    )
                                  : Text(
                                      s.get('lblMembershipPlanListTitle'),
                                      style: const TextStyle(
                                        fontFamily: 'Montserrat',
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                            ),
                            const Icon(Icons.chevron_right),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  // Preferred Pharmacy Card
                  Card(
                    color: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: ListTile(
                      leading: Image.asset(
                        'assets/images/dashboard_pharmacy.jpg',
                        width: 48,
                        height: 48,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const Icon(
                          Icons.local_pharmacy,
                          color: AppColors.darkBlue,
                        ),
                      ),
                      title: Text(
                        _preferredPharmacy != null
                            ? (_preferredPharmacy!['store_name']?.toString() ??
                                s.get('lblSearchPharmacy'))
                            : s.get('lblSearchPharmacy'),
                        style: const TextStyle(
                          fontFamily: 'Montserrat',
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: _preferredPharmacy != null
                          ? Text(
                              [
                                _preferredPharmacy!['shop_no'],
                                _preferredPharmacy!['street'],
                                _preferredPharmacy!['city'],
                                _preferredPharmacy!['region'],
                              ]
                                  .where((e) =>
                                      e != null &&
                                      e.toString().isNotEmpty &&
                                      e.toString() != 'null')
                                  .join(', '),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
                            )
                          : Text(
                              s.get('lblSearchPreferredPharmacy'),
                              style: const TextStyle(fontSize: 12),
                            ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => widget.onNavigateDestination('FindPharmacy'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  // Medical History Card
                  Card(
                    color: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: ListTile(
                      leading: const Icon(
                        Icons.folder_shared,
                        color: AppColors.darkBlue,
                        size: 34,
                      ),
                      title: Text(
                        s.get('lblMedicalHistoryListTitle'),
                        style: const TextStyle(
                          fontFamily: 'Montserrat',
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () =>
                          widget.onNavigateDestination('MedicalHistory'),
                    ),
                  ),
                ],
              ),
            ),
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
        ((type == 1 && slotStatus >= 0 && slotStatus <= 2) || type == 2);
    final showJoin = status == 0 &&
        approved == 1 &&
        type == 1 &&
        (zoomStatus >= 1 && zoomStatus <= 3) &&
        ((slotStatus >= 1 && slotStatus <= 2) ||
            (slotStatus == 3 && zoomStatus == 3)) &&
        zoomSessionId.isNotEmpty &&
        zoomSessionId != 'null';
    final showMarkMissed = status == 0 &&
        approved == 1 &&
        type == 1 &&
        slotStatus == 2 &&
        (zoomStatus == 0 || zoomStatus == 2);
    final showCancel = (type == 1 &&
            status == 0 &&
            (approved == 0 || (approved == 1 && slotStatus == -1))) ||
        (type == 2 && status == 0);

    final mins = (_remainingSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (_remainingSeconds % 60).toString().padLeft(2, '0');
    final providerTypeTitle = appt['provider_type_title']?.toString() ?? '';
    String? timerBannerText;
    if (_remainingSeconds > 0 && status == 0 && (approved == 0 || approved == 1)) {
      if (slotStatus == 0 && isInstant == 0) {
        timerBannerText = approved == 1
            ? s.get('lblYourAppointmentWillStartIn')
            : '${s.get('lblWaitingFor')} $providerTypeTitle ${s.get('lblToApproveIn')}';
      } else if (slotStatus == 1 && zoomStatus == 0 && type == 1) {
        timerBannerText =
            '${s.get('lblWaitingFor')} $providerTypeTitle ${s.get('lblToInitiateVideoCall')}';
      } else if (slotStatus == 1 && zoomStatus == 1) {
        timerBannerText =
            '$providerTypeTitle ${s.get('lblHasInitiatedVideoCall')}';
      } else if (slotStatus == 2 && zoomStatus == 0) {
        timerBannerText =
            '$providerTypeTitle ${s.get('lblMissedAppointmentRefund')}';
      } else if (isInstant == 1 && zoomStatus < 3) {
        timerBannerText =
            '${s.get('lblYourAppointmentWillStartInApprox')} $mins:$secs ${s.get('lblMins')}';
      }
    }

    return Card(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.blueLightStroke),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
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
                  placeholderAsset: 'assets/images/doctor_profile.png',
                  width: 54,
                  height: 54,
                  circular: true,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${appt['provider_type_initial'] ?? ''} ${appt['provider_name'] ?? ''}'
                            .trim(),
                        style: const TextStyle(
                          fontFamily: 'Montserrat',
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: AppColors.primary,
                        ),
                      ),
                      if ((appt['provider_speciality']?.toString() ?? '')
                          .isNotEmpty)
                        Text(
                          appt['provider_speciality'].toString(),
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.lightBlue,
                          ),
                        ),
                      Text(
                        formattedDate,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.greyDark,
                        ),
                      ),
                    ],
                  ),
                ),
                if (type == 2 && geoLocation.isNotEmpty && geoLocation != 'null')
                  IconButton(
                    icon: const Icon(Icons.location_on, color: AppColors.red),
                    onPressed: () async {
                      final parts = geoLocation.split(',');
                      if (parts.length == 2) {
                        final lat = double.tryParse(parts[0].trim());
                        final lng = double.tryParse(parts[1].trim());
                        if (lat != null && lng != null) {
                          await launchUrl(
                            Uri.parse('https://maps.google.com/?q=$lat,$lng'),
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
            if (_remainingSeconds > 0 && timerBannerText != null) ...[
              const SizedBox(height: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFE3F2FD),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        timerBannerText,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.darkBlue,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '$mins:$secs',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: AppColors.red,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),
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
                    icon: const Icon(Icons.videocam, size: 18),
                    label: Text(s.get('lblJoinSession')),
                    onPressed: () => _joinChimeSession(appt),
                  ),
                if (showGrantAccess)
                  OutlinedButton(
                    onPressed: () {
                      widget.onNavigateDestination(
                        'GrantAccess',
                        args: {
                          'doctor_id': appt['doctor_id'],
                          'list_id': appt['id'],
                          'provider_id': appt['provider_id'],
                          'DoctorName': appt['provider_name'],
                          'qualification': appt['provider_qualification'],
                          'speciality': appt['provider_speciality'],
                          'city': appt['provider_city'],
                          'region': appt['provider_region'],
                          'home_care_date': appt['slot_date'],
                          'Time': timeRange,
                          'slot_date': formattedDate,
                          'type': providerType,
                          'provider_type_title': appt['provider_type_title'],
                          'provider_type_initial':
                              appt['provider_type_initial'],
                        },
                      );
                    },
                    child: Text(s.get('lblgrantMedicalRecord')),
                  ),
                if (showMarkMissed)
                  OutlinedButton(
                    onPressed: () => _markAsMissed(appt),
                    child: Text(s.get('lblMarkAsMissed')),
                  ),
                if (showCancel)
                  TextButton(
                    style: TextButton.styleFrom(foregroundColor: AppColors.red),
                    onPressed: () => _cancelAppointment(appt),
                    child: Text(s.get('lblCancel')),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DashboardActionTile extends StatelessWidget {
  final String title;
  final String imageAsset;
  final Color color;
  final VoidCallback onTap;

  const _DashboardActionTile({
    required this.title,
    required this.imageAsset,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset(
                imageAsset,
                height: 44,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) =>
                    const Icon(Icons.medical_services, color: Colors.white, size: 36),
              ),
              const SizedBox(height: 8),
              Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Montserrat',
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ServiceChip extends StatelessWidget {
  final String title;
  final String asset;
  final VoidCallback onTap;

  const _ServiceChip({
    required this.title,
    required this.asset,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 112,
        margin: const EdgeInsets.only(right: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.blueLightStroke),
        ),
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(
                asset,
                width: 48,
                height: 48,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) =>
                    const Icon(Icons.local_hospital, color: AppColors.darkBlue),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              title,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
