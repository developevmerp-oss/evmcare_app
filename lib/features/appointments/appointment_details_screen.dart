import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:open_filex/open_filex.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/app_preferences.dart';
import '../../core/utils/date_time_utils.dart';
import '../../core/widgets/circular_loader.dart';
import '../../core/widgets/common_widgets.dart';
import '../booking/book_appointment_option_screen.dart';
import 'pharmacy_map_screen.dart';

/// Exact port of Android `Fragment_Appointment_Details.java`.
class AppointmentDetailsScreen extends StatefulWidget {
  final Map<String, dynamic> appointmentDetailsBundle;
  final void Function(String destination, {Map<String, dynamic>? args})
      onNavigateDestination;

  const AppointmentDetailsScreen({
    super.key,
    required this.appointmentDetailsBundle,
    required this.onNavigateDestination,
  });

  @override
  State<AppointmentDetailsScreen> createState() =>
      _AppointmentDetailsScreenState();
}

class _AppointmentDetailsScreenState extends State<AppointmentDetailsScreen> {
  Map<String, dynamic>? _detail;
  Map<String, dynamic>? _pharmacy;
  List<Map<String, dynamic>> _followUpSlots = [];
  String _bookedFollowUpDate = '';
  int _selectedFollowUpSlotId = 0;
  String _selectedFollowUpTime = '';

  List<Map<String, dynamic>> _labPrescriptions = [];
  List<Map<String, dynamic>> _imagingPrescriptions = [];
  final Map<int, String> _selectedLabItems = {};
  final Map<int, String> _selectedImagingItems = {};

  List<Map<String, dynamic>> _regions = [];
  List<Map<String, dynamic>> _labCities = [];
  List<Map<String, dynamic>> _imagingCities = [];
  int _selectedRegionLab = 0;
  int _selectedCityLab = 0;
  int _selectedRegionImaging = 0;
  int _selectedCityImaging = 0;

  bool _loading = true;

  int get _detailsId =>
      int.tryParse(
          widget.appointmentDetailsBundle['list_id']?.toString() ?? '0') ??
      0;
  int get _providerId =>
      int.tryParse(
          widget.appointmentDetailsBundle['provider_id']?.toString() ?? '0') ??
      0;
  int get _type =>
      int.tryParse(widget.appointmentDetailsBundle['type']?.toString() ?? '1') ??
      1;
  int get _nationalityId =>
      int.tryParse(
          widget.appointmentDetailsBundle['nationality_id']?.toString() ??
              '1') ??
      1;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() => _loading = true);
    await Future.wait([
      _loadAppointmentDetail(),
      _loadRegions(),
    ]);
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _loadAppointmentDetail() async {
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.getAppointmentDetail,
        body: {'slot_booking_id': _detailsId},
      );
      if (!mounted) return;
      if (res is Map && res['obj'] is Map) {
        final obj = Map<String, dynamic>.from(res['obj'] as Map);
        setState(() => _detail = obj);

        final apptId = int.tryParse(obj['id']?.toString() ?? '0') ?? 0;
        final followUpNeeded = obj['follow_up_needed'] == true;
        final followUpEnd = obj['follow_up_end_date']?.toString() ?? '';
        final followUpBookingId = int.tryParse(
                obj['follow_up_slot_booking_id']?.toString() ?? '0') ??
            0;
        final followUpSlotId =
            int.tryParse(obj['follow_up_slot_id']?.toString() ?? '0') ?? 0;
        final noMedReq = obj['no_medication_required'] == true;
        final pharmacyId =
            int.tryParse(obj['pharmacy_id']?.toString() ?? '0') ?? 0;

        if (followUpNeeded && followUpBookingId == 0) {
          if (followUpEnd.isNotEmpty && followUpEnd != 'null') {
            bool isMissed = false;
            try {
              final endDt = DateFormat('MM/dd/yyyy', 'en_US').parse(followUpEnd);
              final now = DateTime.now();
              final today = DateTime(now.year, now.month, now.day);
              if (endDt.isBefore(today)) isMissed = true;
            } catch (_) {}
            if (!isMissed) {
              await _loadFollowUpSlots(apptId, followUpEnd, followUpSlotId);
            }
          }
        } else if (followUpNeeded && followUpBookingId > 0) {
          await _loadBookedFollowUpDetail(followUpBookingId);
        }

        if (!noMedReq && pharmacyId != 0) {
          await _loadPharmacy(pharmacyId);
        } else if (mounted) {
          setState(() => _pharmacy = null);
        }
        await Future.wait([
          _loadLabPrescriptions(apptId),
          _loadImagingPrescriptions(apptId),
        ]);
      }
    } catch (_) {}
  }

  Future<void> _loadFollowUpSlots(
      int apptId, String followUpEnd, int preselectSlotId) async {
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.doctorAppointmentSlot,
        body: {
          'provider_id': _providerId,
          'appointment_id': apptId,
          'slot_date': followUpEnd,
          'type': 1,
          'provider_type': _type,
          'locked': 0,
        },
      );
      if (!mounted) return;
      if (res is List) {
        final list =
            res.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        setState(() {
          _followUpSlots = list;
          for (final s in list) {
            final sid = int.tryParse(s['id']?.toString() ?? '0') ?? 0;
            if (sid == preselectSlotId) {
              _selectedFollowUpSlotId = sid;
              final st = int.tryParse(s['start_time']?.toString() ?? '0') ?? 0;
              _selectedFollowUpTime = DateTimeUtils.slotIndexTo12Hour(st);
            }
          }
        });
      }
    } catch (_) {}
  }

  Future<void> _loadBookedFollowUpDetail(int bookingId) async {
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.slotsBookingListDetails,
        body: {'id': bookingId},
      );
      if (!mounted) return;
      if (res is Map) {
        setState(() {
          _bookedFollowUpDate = DateTimeUtils.formatAppointmentDateTime(
              res['slot_date']?.toString());
        });
      }
    } catch (_) {}
  }

  Future<void> _loadPharmacy(int pharmacyId) async {
    try {
      final res = await ApiClient.instance.get(
        ApiEndpoints.pharmacyByDocId,
        paramString: 'Id=$pharmacyId',
      );
      if (!mounted) return;
      if (res is Map) {
        setState(() => _pharmacy = Map<String, dynamic>.from(res));
      }
    } catch (_) {}
  }

  Future<void> _loadRegions() async {
    try {
      final res = await ApiClient.instance
          .get(ApiEndpoints.regionList, paramString: 'country_id=1');
      if (!mounted) return;
      if (res is List) {
        setState(() {
          _regions = res.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        });
      }
    } catch (_) {}
  }

  Future<void> _loadCities(int regionId, {required bool isImaging}) async {
    try {
      final res = await ApiClient.instance
          .get(ApiEndpoints.cityList, paramString: 'region_id=$regionId');
      if (!mounted) return;
      if (res is List) {
        final list =
            res.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        setState(() {
          if (isImaging) {
            _imagingCities = list;
          } else {
            _labCities = list;
          }
        });
      }
    } catch (_) {}
  }

  Future<void> _loadLabPrescriptions(int apptId) async {
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.getAppointmentLabPrescriptionList,
        body: {'appointment_id': apptId},
      );
      if (!mounted) return;
      if (res is List) {
        setState(() {
          _labPrescriptions =
              res.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        });
      }
    } catch (_) {}
  }

  Future<void> _loadImagingPrescriptions(int apptId) async {
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.getAppointmentImagingPrescriptionList,
        body: {'appointment_id': apptId},
      );
      if (!mounted) return;
      if (res is List) {
        setState(() {
          _imagingPrescriptions =
              res.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        });
      }
    } catch (_) {}
  }

  Future<void> _withdrawPharmacyPrescription(int apptId) async {
    final s = AppStrings.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(s.get('lblAreYouSureWithdrawPrescription')),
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
        ApiEndpoints.cancelDoctorAppointmentPharmacy,
        body: {'id': apptId},
      );
      if (!mounted) return;
      LoadingDialog.hide(context);
      _loadAppointmentDetail();
    } catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.toString());
    }
  }

  Future<void> _downloadPrescription(String prescType, int apptId) async {
    final s = AppStrings.of(context);
    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      final file = await ApiClient.instance.downloadAndDetectFile(
        ApiEndpoints.downloadPrescription,
        queryParams: {'type': prescType, 'id': apptId},
        baseFileName: '${_detailsId}_${prescType}_Prescription.pdf',
      );
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, s.get('lblFileDownloadedSuccessfully'));
      await OpenFilex.open(file.path);
    } catch (_) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, s.get('lblDownloadFailed'));
    }
  }

  String _picEndpoint() {
    if (_type == 2) return ApiEndpoints.physicianProfilePic;
    if (_type == 3) return ApiEndpoints.nursingProfilePic;
    if (_type == 6) return ApiEndpoints.homeCareProfilePic;
    return ApiEndpoints.doctorProfilePic;
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final b = widget.appointmentDetailsBundle;
    final curr = DateTimeUtils.currencyForCountryId(_nationalityId);
    final apptId = int.tryParse(_detail?['id']?.toString() ?? '0') ?? 0;

    final followUpNeeded = _detail?['follow_up_needed'] == true;
    final followUpBookingId = int.tryParse(
            _detail?['follow_up_slot_booking_id']?.toString() ?? '0') ??
        0;
    final followUpEnd = _detail?['follow_up_end_date']?.toString() ?? '';
    final pharmStatus = int.tryParse(
            _detail?['pharmacy_accepted_status']?.toString() ?? '-1') ??
        -1;
    final noLabReq = _detail?['no_lab_test_required'] == true;
    final noImgReq = _detail?['no_imaging_test_required'] == true;
    final noMedReq = _detail?['no_medication_required'] == true;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          const EvmPlusRedWatermark(),
          Column(
            children: [
              EvmAppHeader(
                title: s.get('lblAppointmentDetails'),
                onBack: () => Navigator.of(context).pop(),
              ),
              Expanded(
                child: _loading
                    ? const Center(child: CircularLoader())
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(0, 14, 0, 20),
                        children: [
                          // Top appointment summary card matching layout_appointment_list_for_doctor
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                EvmCard(
                                  margin: const EdgeInsets.only(top: 10),
                                  padding:
                                      const EdgeInsets.fromLTRB(14, 20, 14, 14),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      ClipRRect(
                                        borderRadius:
                                            BorderRadius.circular(12),
                                        child: AuthNetworkImage(
                                          endpoint: _picEndpoint(),
                                          queryParams: {
                                            'userId': _providerId,
                                            'docType': _type == 6
                                                ? 'InstitutePic'
                                                : 'ProfilePic',
                                          },
                                          placeholderAsset: _type == 6
                                              ? 'assets/images/homecare_default_profile_image.png'
                                              : (_type == 2
                                                  ? 'assets/images/physician_profile.png'
                                                  : (_type == 3
                                                      ? 'assets/images/nursing_profile.png'
                                                      : 'assets/images/doctor_profile.png')),
                                          width: 95,
                                          height: 100,
                                          circular: false,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      const DashedDividerVertical(height: 100),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              '${b['provider_type_initial'] ?? ''} ${b['DoctorName'] ?? ''}'
                                                  .trim(),
                                              style: const TextStyle(
                                                fontFamily: 'Montserrat',
                                                fontWeight: FontWeight.bold,
                                                fontSize: 15,
                                                color: AppColors.blue,
                                              ),
                                            ),
                                            if (_type != 6 &&
                                                [
                                                  b['qualification'],
                                                  b['speciality']
                                                ]
                                                    .where((e) =>
                                                        e != null &&
                                                        e
                                                            .toString()
                                                            .isNotEmpty &&
                                                        e.toString() != 'null')
                                                    .isNotEmpty)
                                              Text(
                                                [
                                                  b['qualification'],
                                                  b['speciality']
                                                ]
                                                    .where((e) =>
                                                        e != null &&
                                                        e
                                                            .toString()
                                                            .isNotEmpty &&
                                                        e.toString() != 'null')
                                                    .join(' - '),
                                                style: const TextStyle(
                                                    fontSize: 12,
                                                    color: AppColors.lightBlue),
                                              ),
                                            if (_type != 6 &&
                                                (b['experience']?.toString() ??
                                                        '')
                                                    .isNotEmpty &&
                                                b['experience'].toString() !=
                                                    'null')
                                              Text(
                                                '${b['experience']} ${s.get('lblExYearDesc')}',
                                                style: const TextStyle(
                                                    fontSize: 11,
                                                    color: AppColors.greyDark),
                                              ),
                                            const SizedBox(height: 4),
                                            Row(
                                              children: [
                                                const CircleIconBadge(
                                                  icon: Icons.calendar_today,
                                                  size: 18,
                                                  iconSize: 10,
                                                ),
                                                const SizedBox(width: 5),
                                                Expanded(
                                                  child: Text(
                                                    '${(b['date_time']?.toString() ?? '').isNotEmpty ? b['date_time'] : DateTimeUtils.formatAppointmentDateTime(b['slot_date']?.toString())} | $curr ${DateTimeUtils.formatAmount(b['fees'] ?? 0)}',
                                                    style: const TextStyle(
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: AppColors.blue,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            if ([
                                              b['city'],
                                              b['region'],
                                              b['country']
                                            ]
                                                .where((e) =>
                                                    e != null &&
                                                    e.toString().isNotEmpty &&
                                                    e.toString() != 'null')
                                                .isNotEmpty)
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                    top: 4),
                                                child: Row(
                                                  children: [
                                                    const CircleIconBadge(
                                                      icon: Icons.location_on,
                                                      size: 18,
                                                      iconSize: 10,
                                                    ),
                                                    const SizedBox(width: 5),
                                                    Expanded(
                                                      child: Text(
                                                        [
                                                          b['city'],
                                                          b['region'],
                                                          b['country']
                                                        ]
                                                            .where((e) =>
                                                                e != null &&
                                                                e
                                                                    .toString()
                                                                    .isNotEmpty &&
                                                                e.toString() !=
                                                                    'null')
                                                            .join(', '),
                                                        style: const TextStyle(
                                                            fontSize: 11,
                                                            color: AppColors
                                                                .greyDark),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Positioned(
                                  top: -2,
                                  left: 16,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFE7E8EC),
                                      borderRadius: BorderRadius.circular(15),
                                    ),
                                    child: Text(
                                      _type == 6
                                          ? s.get('lblHomeCare')
                                          : s.get('lblDoctorAppointment'),
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.blue,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_detail != null) ...[
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  width: 230,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 8),
                                  decoration: const BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        Color(0xFF064E89),
                                        Color(0xFF2196BD)
                                      ],
                                    ),
                                    borderRadius: BorderRadius.horizontal(
                                      right: Radius.circular(14),
                                    ),
                                  ),
                                  child: Text(
                                    s.get('lblDiaginosis'),
                                    style: const TextStyle(
                                      fontFamily: 'Montserrat',
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                if (!noMedReq && _type != 6)
                                  Padding(
                                    padding: const EdgeInsets.only(right: 14),
                                    child: InkWell(
                                      onTap: () => _downloadPrescription(
                                          'Pharmacy', apptId),
                                      child: Row(
                                        children: [
                                          const Icon(Icons.download,
                                              size: 16,
                                              color: AppColors.lightBlue),
                                          const SizedBox(width: 4),
                                          Text(
                                            s.get('lblDownload'),
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.lightBlue,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            EvmCard(
                              margin:
                                  const EdgeInsets.symmetric(horizontal: 14),
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(_detail!['diagnosis']?.toString() ?? '-'),
                                  if (!noMedReq && _type != 6) ...[
                                    const DashedDividerHorizontal(
                                        marginVertical: 10),
                                    Text(
                                      s.get('lblPrescription'),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.blue,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(_detail!['prescription']?.toString() ??
                                        ''),
                                  ],
                                ],
                              ),
                            ),
                          ],
                          // Follow-up Booking
                          if (followUpNeeded) ...[
                            const SizedBox(height: 14),
                            if (followUpBookingId > 0)
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 14),
                                child: Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    EvmCard(
                                      margin: const EdgeInsets.only(top: 10),
                                      padding: const EdgeInsets.fromLTRB(
                                          14, 20, 14, 14),
                                      child: Row(
                                        children: [
                                          const CircleIconBadge(
                                            icon: Icons.event_repeat,
                                            size: 26,
                                            iconSize: 14,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              '${s.get('lblBooked')}: $_bookedFollowUpDate',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                color: AppColors.blue,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Positioned(
                                      top: -2,
                                      left: 16,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFE7E8EC),
                                          borderRadius:
                                              BorderRadius.circular(15),
                                        ),
                                        child: Text(
                                          s.get('lblNextFollowUp'),
                                          style: const TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.bold,
                                            color: AppColors.blue,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else
                              Container(
                                margin:
                                    const EdgeInsets.symmetric(horizontal: 14),
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [
                                      Color(0xFF064E89),
                                      Color(0xFF2196BD)
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(13),
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      s.get('lblFollowUpAppointments'),
                                      style: const TextStyle(
                                        fontFamily: 'Montserrat',
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    if (_followUpSlots.isEmpty)
                                      Text(
                                        s.get('lblSlotNotAvailable'),
                                        style: const TextStyle(
                                            color: Colors.white70),
                                      )
                                    else ...[
                                      DropdownButtonFormField<int>(
                                        value: _selectedFollowUpSlotId,
                                        decoration: evmRoundedInputDecoration(
                                          hint: s.get('lblSelectSlot'),
                                          fillColor: Colors.white,
                                        ),
                                        items: [
                                          DropdownMenuItem(
                                              value: 0,
                                              child:
                                                  Text(s.get('lblSelectSlot'))),
                                          ..._followUpSlots.map((slot) {
                                            final sid = int.tryParse(
                                                    slot['id']?.toString() ??
                                                        '0') ??
                                                0;
                                            final st = int.tryParse(
                                                    slot['start_time']
                                                            ?.toString() ??
                                                        '0') ??
                                                0;
                                            return DropdownMenuItem(
                                              value: sid,
                                              child: Text(DateTimeUtils
                                                  .slotIndexTo12Hour(st)),
                                            );
                                          }),
                                        ],
                                        onChanged: (v) {
                                          setState(() {
                                            _selectedFollowUpSlotId = v ?? 0;
                                            final match = _followUpSlots
                                                .firstWhere(
                                                    (x) =>
                                                        int.tryParse(x['id']
                                                                ?.toString() ??
                                                            '0') ==
                                                        _selectedFollowUpSlotId,
                                                    orElse: () => {});
                                            if (match.isNotEmpty) {
                                              final st = int.tryParse(
                                                      match['start_time']
                                                              ?.toString() ??
                                                          '0') ??
                                                  0;
                                              _selectedFollowUpTime =
                                                  DateTimeUtils
                                                      .slotIndexTo12Hour(st);
                                            }
                                          });
                                        },
                                      ),
                                      const SizedBox(height: 10),
                                      ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.white,
                                          foregroundColor: AppColors.blue,
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                        ),
                                        onPressed: () {
                                          if (_selectedFollowUpSlotId == 0) {
                                            showToast(context,
                                                s.get('lblPleaseSelectSlot'));
                                            return;
                                          }
                                          final match =
                                              _followUpSlots.firstWhere((x) =>
                                                  int.tryParse(
                                                      x['id']?.toString() ??
                                                          '0') ==
                                                  _selectedFollowUpSlotId);
                                          final st = int.tryParse(
                                                  match['start_time']
                                                          ?.toString() ??
                                                      '0') ??
                                              0;
                                          final hh = (st ~/ 4)
                                              .toString()
                                              .padLeft(2, '0');
                                          final mm = ((st % 4) * 15)
                                              .toString()
                                              .padLeft(2, '0');
                                          final followDatePart =
                                              followUpEnd.split(' ').first;
                                          Navigator.of(context).push(
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  BookAppointmentOptionScreen(
                                                detailsBundle: {
                                                  ...b,
                                                  'selected_slot_id':
                                                      _selectedFollowUpSlotId,
                                                  'fees': match[
                                                          'consultation_fees'] ??
                                                      '0',
                                                  'slot_date':
                                                      '$followDatePart $hh:$mm:00',
                                                  'slot_datetime':
                                                      '$followDatePart $hh:$mm:00',
                                                  'time': _selectedFollowUpTime,
                                                  'follow_up_appointment_no': b[
                                                          'follow_up_appointment_no'] ??
                                                      1,
                                                  'country_id':
                                                      b['country_id'] ??
                                                          b['nationality_id'] ??
                                                          1,
                                                  'date_time': followDatePart,
                                                  'from_appointment_id': apptId,
                                                },
                                                onNavigateDestination: widget
                                                    .onNavigateDestination,
                                              ),
                                            ),
                                          );
                                        },
                                        child: Text(
                                          s.get('lblBookAppointment'),
                                          style: const TextStyle(
                                              fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                          ],
                          // Pharmacy section
                          if (_type != 6 &&
                              (noMedReq || _pharmacy == null)) ...[
                            const SizedBox(height: 12),
                            EvmCard(
                              margin:
                                  const EdgeInsets.symmetric(horizontal: 14),
                              child: ListTile(
                                title: Text(
                                  s.get('lblPrescription'),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.blue,
                                  ),
                                ),
                                subtitle: Text(
                                    s.get('lblNoPharmacyTestPrescriptionNeeded')),
                              ),
                            ),
                          ] else if (_type != 6 &&
                              !noMedReq &&
                              _pharmacy != null) ...[
                            const SizedBox(height: 12),
                            Container(
                              width: 230,
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 8),
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Color(0xFF064E89),
                                    Color(0xFF2196BD)
                                  ],
                                ),
                                borderRadius: BorderRadius.horizontal(
                                  right: Radius.circular(14),
                                ),
                              ),
                              child: Text(
                                s.get('lblPharmacy'),
                                style: const TextStyle(
                                  fontFamily: 'Montserrat',
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            EvmCard(
                              margin:
                                  const EdgeInsets.symmetric(horizontal: 14),
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      ClipRRect(
                                        borderRadius:
                                            BorderRadius.circular(12),
                                        child: AuthNetworkImage(
                                          endpoint:
                                              ApiEndpoints.pharmacyProfile,
                                          queryParams: {
                                            'userId': _pharmacy!['id'] ?? 0,
                                            'docType': 'StorePic',
                                          },
                                          placeholderAsset:
                                              'assets/images/pharmacy_store_default_pic.png',
                                          width: 100,
                                          height: 100,
                                          circular: false,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      const DashedDividerVertical(height: 100),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              _pharmacy!['store_name']
                                                      ?.toString() ??
                                                  '',
                                              style: const TextStyle(
                                                fontFamily: 'Montserrat',
                                                fontWeight: FontWeight.bold,
                                                color: AppColors.blue,
                                              ),
                                            ),
                                            if (pharmStatus >= 0) ...[
                                              const SizedBox(height: 4),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: pharmStatus == 3
                                                      ? AppColors.green
                                                      : AppColors.lightBlue,
                                                  borderRadius:
                                                      BorderRadius.circular(6),
                                                ),
                                                child: Text(
                                                  pharmStatus == 0
                                                      ? s.get('lblPending')
                                                      : pharmStatus == 1
                                                          ? 'Prescription Accepted'
                                                          : pharmStatus == 2
                                                              ? 'Ready For Pickup'
                                                              : 'Delivered',
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                            ],
                                            if ((_pharmacy![
                                                            'public_contact_no']
                                                        ?.toString() ??
                                                    '')
                                                .isNotEmpty) ...[
                                              const SizedBox(height: 4),
                                              Text(
                                                'M : ${_pharmacy!['public_contact_no']}',
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  color: AppColors.lightBlue,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ],
                                            const SizedBox(height: 4),
                                            Text(
                                              [
                                                _pharmacy!['shop_no'],
                                                _pharmacy!['street'],
                                                _pharmacy!['city'],
                                                _pharmacy!['region'],
                                                _pharmacy!['country'],
                                              ]
                                                  .where((e) =>
                                                      e != null &&
                                                      e.toString().isNotEmpty &&
                                                      e.toString() != 'null')
                                                  .join(', '),
                                              style: const TextStyle(
                                                fontSize: 11.5,
                                                color: AppColors.greyDark,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      if (pharmStatus == 0)
                                        OutlinedButton(
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: AppColors.red,
                                            side: const BorderSide(
                                                color: AppColors.red),
                                          ),
                                          onPressed: () =>
                                              _withdrawPharmacyPrescription(
                                                  apptId),
                                          child: Text(
                                              s.get('lblWithdrawPrescription')),
                                        ),
                                      const Spacer(),
                                      TextButton(
                                        onPressed: () {
                                          final geo = (_pharmacy!['geoLocation']
                                                      ?.toString() ??
                                                  '')
                                              .split(',');
                                          final lat = geo.length == 2
                                              ? (double.tryParse(
                                                      geo[0].trim()) ??
                                                  0.0)
                                              : 0.0;
                                          final lng = geo.length == 2
                                              ? (double.tryParse(
                                                      geo[1].trim()) ??
                                                  0.0)
                                              : 0.0;
                                          Navigator.of(context).push(
                                            MaterialPageRoute(
                                              builder: (_) => PharmacyMapScreen(
                                                lat: lat,
                                                lng: lng,
                                                title: _pharmacy!['store_name']
                                                        ?.toString() ??
                                                    'Pharmacy',
                                              ),
                                            ),
                                          );
                                        },
                                        child:
                                            Text(s.get('lblViewPharmacyStore')),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                          // Lab Prescriptions
                          if (_type != 6 &&
                              (noLabReq || _labPrescriptions.isEmpty)) ...[
                            const SizedBox(height: 12),
                            EvmCard(
                              margin:
                                  const EdgeInsets.symmetric(horizontal: 14),
                              child: ListTile(
                                title: Text(
                                  s.get('lblLabPrescription'),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.blue,
                                  ),
                                ),
                                subtitle: Text(
                                    s.get('lblNoLabTestPrescriptionNeeded')),
                              ),
                            ),
                          ] else if (_type != 6 &&
                              !noLabReq &&
                              _labPrescriptions.isNotEmpty) ...[
                            const SizedBox(height: 14),
                            _buildDiagnosticPrescriptionCard(
                              title: s.get('lblLabPrescription'),
                              items: _labPrescriptions,
                              isImaging: false,
                              apptId: apptId,
                              selectedMap: _selectedLabItems,
                              selectedRegion: _selectedRegionLab,
                              selectedCity: _selectedCityLab,
                              cities: _labCities,
                              onRegionChanged: (r) {
                                setState(() {
                                  _selectedRegionLab = r;
                                  _selectedCityLab = 0;
                                  _labCities = [];
                                });
                                if (r != 0) _loadCities(r, isImaging: false);
                              },
                              onCityChanged: (c) =>
                                  setState(() => _selectedCityLab = c),
                            ),
                          ],
                          // Imaging Prescriptions
                          if (_type != 6 &&
                              (noImgReq || _imagingPrescriptions.isEmpty)) ...[
                            const SizedBox(height: 12),
                            EvmCard(
                              margin:
                                  const EdgeInsets.symmetric(horizontal: 14),
                              child: ListTile(
                                title: Text(
                                  s.get('lblImagingPrescription'),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.blue,
                                  ),
                                ),
                                subtitle: Text(s.get(
                                    'lblNoImagingTestPrescriptionNeeded')),
                              ),
                            ),
                          ] else if (_type != 6 &&
                              !noImgReq &&
                              _imagingPrescriptions.isNotEmpty) ...[
                            const SizedBox(height: 14),
                            _buildDiagnosticPrescriptionCard(
                              title: s.get('lblImagingPrescription'),
                              items: _imagingPrescriptions,
                              isImaging: true,
                              apptId: apptId,
                              selectedMap: _selectedImagingItems,
                              selectedRegion: _selectedRegionImaging,
                              selectedCity: _selectedCityImaging,
                              cities: _imagingCities,
                              onRegionChanged: (r) {
                                setState(() {
                                  _selectedRegionImaging = r;
                                  _selectedCityImaging = 0;
                                  _imagingCities = [];
                                });
                                if (r != 0) _loadCities(r, isImaging: true);
                              },
                              onCityChanged: (c) =>
                                  setState(() => _selectedCityImaging = c),
                            ),
                          ],
                        ],
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDiagnosticPrescriptionCard({
    required String title,
    required List<Map<String, dynamic>> items,
    required bool isImaging,
    required int apptId,
    required Map<int, String> selectedMap,
    required int selectedRegion,
    required int selectedCity,
    required List<Map<String, dynamic>> cities,
    required ValueChanged<int> onRegionChanged,
    required ValueChanged<int> onCityChanged,
  }) {
    final s = AppStrings.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              width: 230,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF064E89), Color(0xFF2196BD)],
                ),
                borderRadius: BorderRadius.horizontal(
                  right: Radius.circular(14),
                ),
              ),
              child: Text(
                title,
                style: const TextStyle(
                  fontFamily: 'Montserrat',
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 14),
              child: InkWell(
                onTap: () => _downloadPrescription(
                    isImaging ? 'Imaging' : 'Lab', apptId),
                child: Row(
                  children: [
                    const Icon(Icons.download,
                        size: 16, color: AppColors.lightBlue),
                    const SizedBox(width: 4),
                    Text(
                      s.get('lblDownload'),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.lightBlue,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        EvmCard(
          margin: const EdgeInsets.symmetric(horizontal: 14),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ...items.map((item) {
                final id = int.tryParse(item[isImaging
                            ? 'imaging_test_category_id'
                            : 'lab_test_category_id']
                        ?.toString() ??
                    '0') ??
                    0;
                final name = (item[isImaging
                            ? 'imaging_test_category_name'
                            : 'lab_test_category_name'] ??
                        '')
                    .toString();
                final reportId = (item[isImaging
                            ? 'imagingcenter_report_id'
                            : 'laboratory_report_id'] ??
                        'null')
                    .toString();
                final used = reportId != 'null' && reportId.isNotEmpty;

                if (used) {
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.check_circle,
                        color: AppColors.green),
                    title: Text(name),
                    trailing: Text(s.get('lblCreditUsed'),
                        style: const TextStyle(color: AppColors.green)),
                  );
                }
                return CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: selectedMap.containsKey(id),
                  activeColor: AppColors.blue,
                  title: Text(name),
                  onChanged: (v) {
                    setState(() {
                      if (v == true) {
                        selectedMap[id] = name;
                      } else {
                        selectedMap.remove(id);
                      }
                    });
                  },
                );
              }),
              if (selectedMap.isNotEmpty) ...[
                const SizedBox(height: 8),
                DropdownButtonFormField<int>(
                  value: _regions.any((r) =>
                          int.tryParse(r['id']?.toString() ?? '0') ==
                          selectedRegion)
                      ? selectedRegion
                      : 0,
                  isExpanded: true,
                  decoration:
                      evmRoundedInputDecoration(hint: s.get('lblSelectRegion')),
                  items: [
                    DropdownMenuItem(
                        value: 0, child: Text(s.get('lblSelectRegion'))),
                    ..._regions.map((r) => DropdownMenuItem(
                          value:
                              int.tryParse(r['id']?.toString() ?? '0') ?? 0,
                          child: Text(r['name']?.toString() ?? ''),
                        )),
                  ],
                  onChanged: (v) => onRegionChanged(v ?? 0),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<int>(
                  value: cities.any((c) =>
                          int.tryParse(c['id']?.toString() ?? '0') ==
                          selectedCity)
                      ? selectedCity
                      : 0,
                  isExpanded: true,
                  decoration:
                      evmRoundedInputDecoration(hint: s.get('lblSelectCity')),
                  items: [
                    DropdownMenuItem(
                        value: 0, child: Text(s.get('lblSelectCity'))),
                    ...cities.map((c) => DropdownMenuItem(
                          value:
                              int.tryParse(c['id']?.toString() ?? '0') ?? 0,
                          child: Text(c['name']?.toString() ?? ''),
                        )),
                  ],
                  onChanged: (v) => onCityChanged(v ?? 0),
                ),
                const SizedBox(height: 10),
                EvmGradientButton(
                  text: s.get('lblBookAppointment'),
                  height: 40,
                  onPressed: () async {
                    if (selectedMap.isEmpty) {
                      showToast(
                          context, s.get('lblSelectAtLeastOneTestCategory'));
                      return;
                    }
                    if (isImaging && selectedCity == 0) {
                      showToast(context, s.get('lblPleaseSelectCity'));
                      return;
                    }
                    final prefix = isImaging ? 'imaging' : 'laboratory';
                    await AppPreferences.instance.setInt(
                        '${prefix}_filter_selected_city_id', selectedCity);
                    await AppPreferences.instance.setInt(
                        '${prefix}_filter_selected_region_id', selectedRegion);
                    widget.onNavigateDestination(
                      isImaging ? 'ImagingList' : 'LaboratoryList',
                      args: {
                        'selectedKeysList': selectedMap.keys.toList(),
                        'selectedValuesList': selectedMap.values.toList(),
                        'fromAppointmentDetail': true,
                      },
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
