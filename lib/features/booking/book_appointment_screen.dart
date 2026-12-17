import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/utils/date_time_utils.dart';
import '../../core/widgets/circular_loader.dart';
import '../../core/widgets/common_widgets.dart';
import '../home_care/home_care_booking_screen.dart';
import 'book_appointment_option_screen.dart';

/// Exact port of Android `Fragment_Book_Appointment.java`.
class BookAppointmentScreen extends StatefulWidget {
  final Map<String, dynamic>? detailsBundle;
  final Map<String, dynamic>? homeCareDetailsBundle;
  final Map<String, dynamic>? appointmentDetailsBundle;
  final void Function(String destination, {Map<String, dynamic>? args})
      onNavigateDestination;

  const BookAppointmentScreen({
    super.key,
    this.detailsBundle,
    this.homeCareDetailsBundle,
    this.appointmentDetailsBundle,
    required this.onNavigateDestination,
  });

  @override
  State<BookAppointmentScreen> createState() => _BookAppointmentScreenState();
}

class _BookAppointmentScreenState extends State<BookAppointmentScreen> {
  late int _type;
  late int _providerId;
  late int _providerTypeId;
  late int _videoInPersonType;
  late String _bookingDate;
  DateTime _selectedDay = DateTimeUtils.currentEatNow();

  List<Map<String, dynamic>> _slots = [];
  List<Map<String, dynamic>> _institutes = [];
  bool _loadingSlots = true;

  @override
  void initState() {
    super.initState();
    final d = widget.detailsBundle;
    final h = widget.homeCareDetailsBundle;
    final a = widget.appointmentDetailsBundle;

    if (h != null) {
      _type = int.tryParse(h['type']?.toString() ?? '7') ?? 7;
      _providerId = int.tryParse(h['id']?.toString() ?? '0') ?? 0;
      _providerTypeId = 7;
      _videoInPersonType = 1;
    } else if (a != null) {
      _type = int.tryParse(a['type']?.toString() ?? '1') ?? 1;
      _providerId = int.tryParse(a['id']?.toString() ?? '0') ?? 0;
      _providerTypeId = _type;
      _videoInPersonType = 1;
    } else {
      _type = int.tryParse(d?['type']?.toString() ?? '1') ?? 1;
      _providerId = int.tryParse(d?['list_id']?.toString() ?? '0') ?? 0;
      _providerTypeId =
          int.tryParse(d?['provider_type_id']?.toString() ?? '$_type') ?? _type;
      final vp =
          int.tryParse(d?['videoOrPersonSelected']?.toString() ?? '0') ?? 0;
      _videoInPersonType = (vp == 2 || vp == 0) ? 1 : 2;
    }

    _bookingDate = '${_selectedDay.month}/${_selectedDay.day}/${_selectedDay.year}';
    _loadInstitutes();
    _loadSlots();
  }

  Future<void> _loadInstitutes() async {
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.homeCareList,
        body: {
          'provider_type': _providerTypeId,
          'institute_type_id': 6,
          'provider_id': _providerId,
          'status ': 1,
        },
      );
      if (!mounted) return;
      if (res is Map && res['obj'] is List) {
        setState(() {
          _institutes = (res['obj'] as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
        });
      }
    } catch (_) {}
  }

  Future<void> _loadSlots() async {
    setState(() => _loadingSlots = true);
    final body = <String, dynamic>{
      'provider_id': _providerId,
      'slot_date': _bookingDate,
      'locked': 0,
    };
    if (_type == 1 || _type == 2 || _type == 3) {
      body['provider_type'] = _type;
    } else if (_type == 7) {
      body['type'] = 1;
    } else {
      body['provider_type'] = _providerTypeId;
      if (_type == 4) {
        body['type'] = _videoInPersonType;
      }
    }

    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.doctorAppointmentSlot,
        body: body,
      );
      if (!mounted) return;
      final list = res is List
          ? res.map((e) => Map<String, dynamic>.from(e as Map)).toList()
          : <Map<String, dynamic>>[];
      setState(() {
        _slots = list;
        _loadingSlots = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingSlots = false);
    }
  }

  int _resolveStartSlot(Map<String, dynamic> slot) {
    final dtStr = slot['slot_datetime']?.toString() ?? '';
    if (dtStr.isNotEmpty && dtStr != 'null') {
      try {
        final dt = DateFormat('MM/dd/yyyy HH:mm:ss', 'en_US').parse(dtStr);
        return (dt.hour * 4) + (dt.minute ~/ 15);
      } catch (_) {}
    }
    return int.tryParse(slot['start_time']?.toString() ?? '0') ?? 0;
  }

  Future<void> _onSlotTapped(Map<String, dynamic> slot) async {
    final s = AppStrings.of(context);
    final slotIdx = _resolveStartSlot(slot);
    final timeStr = DateTimeUtils.slotIndexTo12Hour(slotIdx);

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text('${s.get('lblAreYouSureYouWantToBookSlotOf')} $timeStr?'),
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

    Map<String, dynamic>? matchedInstitute;
    for (final inst in _institutes) {
      final st = int.tryParse(inst['start_time']?.toString() ?? '0') ?? 0;
      final et = int.tryParse(inst['end_time']?.toString() ?? '0') ?? 0;
      if (slotIdx >= st && slotIdx <= et) {
        matchedInstitute = inst;
        break;
      }
    }

    final instAddr = matchedInstitute == null
        ? 'N/A'
        : [
            matchedInstitute['street'],
            matchedInstitute['city'],
            matchedInstitute['region'],
            'Ethiopia',
          ]
            .where((e) =>
                e != null && e.toString().isNotEmpty && e.toString() != 'null')
            .join(', ');

    if (_type == 7) {
      final h = widget.homeCareDetailsBundle ?? {};
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => HomeCareBookingScreen(
            detailsBundle: {
              ...h,
              'id': _providerId,
              'package_id': slot['id'],
              'isComeFromSlotListPage': true,
              'slot_datetime': timeStr,
              'slot_datetimeBoth': slot['slot_datetime'],
            },
            onNavigateDestination: widget.onNavigateDestination,
          ),
        ),
      );
      return;
    }

    final d = widget.detailsBundle ?? widget.appointmentDetailsBundle ?? {};
    final slotFeeRaw = slot['consultation_fees']?.toString().trim() ?? '';
    final fallbackFeeRaw = (_type == 4
            ? (_videoInPersonType == 2
                ? (d['in_person_consultation_fees'] ?? d['consulting_fees'])
                : (d['video_consultation_fees'] ?? d['consulting_fees']))
            : d['consulting_fees'])
        ?.toString()
        .trim();
    final chosenFeeRaw = (slotFeeRaw.isNotEmpty && slotFeeRaw != 'null')
        ? slotFeeRaw
        : (fallbackFeeRaw ?? '');
    final fee = (chosenFeeRaw.isNotEmpty && chosenFeeRaw != 'null')
        ? DateTimeUtils.formatAmount(chosenFeeRaw)
        : '';
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BookAppointmentOptionScreen(
          detailsBundle: {
            ...d,
            'id': slot['id'],
            'list_id': _providerId,
            'provider_id': slot['provider_id'] ?? _providerId,
            'provider_type_id': _providerTypeId,
            'type': _type,
            'videoInPersonType': _videoInPersonType,
            'time': timeStr,
            'slot_datetime': slot['slot_datetime'],
            if (fee.isNotEmpty && fee != 'null') 'consulting_fees': fee,
            if (_type == 4) ...{
              'institute_name': matchedInstitute?['institute_name'] ?? '',
              'institute_address': instAddr,
            },
          },
          onNavigateDestination: widget.onNavigateDestination,
        ),
      ),
    );
  }

  void _showWorksAtSheet(BuildContext context) {
    final s = AppStrings.of(context);
    final d = widget.detailsBundle ?? {};
    final docName = d['name']?.toString() ??
        '${d['first_name'] ?? ''} ${d['last_name'] ?? ''}'.trim();
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$docName ${s.get('lblWorksAt')}',
              style: const TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: _institutes.length,
                separatorBuilder: (_, __) => const Divider(height: 12),
                itemBuilder: (_, idx) {
                  final inst = _institutes[idx];
                  final st =
                      int.tryParse(inst['start_time']?.toString() ?? '0') ?? 0;
                  final et =
                      int.tryParse(inst['end_time']?.toString() ?? '0') ?? 0;
                  final addr = [
                    inst['street'],
                    inst['city'],
                    inst['region'],
                    'Ethiopia',
                  ]
                      .where((e) =>
                          e != null &&
                          e.toString().isNotEmpty &&
                          e.toString() != 'null')
                      .join(', ');
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        inst['institute_name']?.toString() ?? '',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppColors.darkBlue),
                      ),
                      if (addr.isNotEmpty)
                        Text(addr,
                            style: const TextStyle(
                                fontSize: 12, color: AppColors.greyDark)),
                      Text(
                        '${DateTimeUtils.slotIndexTo12Hour(st)} - ${DateTimeUtils.slotIndexTo12Hour(et)}',
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.lightBlue),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final d = widget.detailsBundle ??
        widget.homeCareDetailsBundle ??
        widget.appointmentDetailsBundle ??
        {};
    final rawName = d['name']?.toString() ??
        d['DoctorName']?.toString() ??
        '${d['first_name'] ?? ''} ${d['last_name'] ?? ''}'.trim();
    final prefix = _providerTypeId == 1
        ? 'Dr. '
        : (_providerTypeId == 2
            ? 'P.A. '
            : (_providerTypeId == 3 ? 'N.P. ' : ''));
    final displayName = _type == 7 || rawName.startsWith(prefix)
        ? rawName
        : '$prefix$rawName';
    final natId = int.tryParse(
            (d['nationality_id'] ?? d['country_id'])?.toString() ?? '1') ??
        1;
    final curr = DateTimeUtils.currencyForCountryId(natId);
    final fee = d['consulting_fees'] ??
        d['video_consultation_fees'] ??
        d['in_person_consultation_fees'] ??
        d['fees'];
    final exp = d['years_of_experience']?.toString() ?? '';
    final gender = d['gender']?.toString() ?? '';
    final addr = _type == 7
        ? [d['street'], d['city'], d['region'], 'Ethiopia']
            .where((e) =>
                e != null && e.toString().isNotEmpty && e.toString() != 'null')
            .join(', ')
        : [d['city'], d['region'], d['country']]
            .where((e) =>
                e != null && e.toString().isNotEmpty && e.toString() != 'null')
            .join(', ');

    final earlyMorning = <Map<String, dynamic>>[];
    final morning = <Map<String, dynamic>>[];
    final afternoon = <Map<String, dynamic>>[];
    final evening = <Map<String, dynamic>>[];
    final night = <Map<String, dynamic>>[];

    for (final slot in _slots) {
      final st = _resolveStartSlot(slot);
      if (st < 32) {
        earlyMorning.add(slot);
      } else if (st <= 47) {
        morning.add(slot);
      } else if (st <= 63) {
        afternoon.add(slot);
      } else if (st <= 79) {
        evening.add(slot);
      } else {
        night.add(slot);
      }
    }

    final today = DateTimeUtils.currentEatNow();

    final genderLabel = gender == '1'
        ? s.get('lblMale')
        : (gender == '2' ? s.get('lblFemale') : gender);
    final screenW = MediaQuery.of(context).size.width;
    final firstInst = _institutes.isNotEmpty ? _institutes.first : null;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          const EvmPlusRedWatermark(),
          Column(
            children: [
              EvmAppHeader(
                title: s.get('lblMakeAppointment'),
                onBack: () => Navigator.of(context).pop(),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.only(bottom: 16),
                  children: [
                    if (_type == 7)
                      EvmCard(
                        margin: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                        borderRadius: 13,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Stack(
                              children: [
                                ClipRRect(
                                  borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(13)),
                                  child: AuthNetworkImage(
                                    endpoint: ApiEndpoints.homeCareProfilePic,
                                    queryParams: {
                                      'userId': _providerId,
                                      'docType': 'InstitutePic',
                                    },
                                    placeholderAsset:
                                        'assets/images/homecare_default_profile_image.png',
                                    width: double.infinity,
                                    height: (screenW - 24) / 1.66,
                                  ),
                                ),
                                const Positioned(
                                  top: 10,
                                  right: 10,
                                  child: VerifiedProfileBadge(),
                                ),
                              ],
                            ),
                            const Divider(height: 1, color: AppColors.greyBorder),
                            Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    displayName,
                                    style: const TextStyle(
                                      fontFamily: 'Montserrat',
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                  if ((d['institute_subtype_name'] ?? '')
                                      .toString()
                                      .isNotEmpty)
                                    Text(
                                      d['institute_subtype_name'].toString(),
                                      style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.lightBlue),
                                    ),
                                  if ((d['speciality'] ?? '')
                                      .toString()
                                      .isNotEmpty)
                                    Text(
                                      d['speciality'].toString(),
                                      style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.greyDark),
                                    ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      if ((d['mobile'] ??
                                              d['public_contact_no'] ??
                                              '')
                                          .toString()
                                          .isNotEmpty)
                                        Expanded(
                                          child: Row(
                                            children: [
                                              const CircleIconBadge(
                                                asset:
                                                    'assets/images/ic_phone_call.png',
                                                fallbackIcon: Icons.call,
                                              ),
                                              const SizedBox(width: 6),
                                              Expanded(
                                                child: Text(
                                                  (d['mobile'] ??
                                                          d['public_contact_no'])
                                                      .toString(),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                      fontSize: 12),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      if ((d['email'] ?? '')
                                          .toString()
                                          .isNotEmpty)
                                        Expanded(
                                          child: Row(
                                            children: [
                                              const CircleIconBadge(
                                                asset:
                                                    'assets/images/ic_email_24.png',
                                                fallbackIcon: Icons.email,
                                              ),
                                              const SizedBox(width: 6),
                                              Expanded(
                                                child: Text(
                                                  d['email'].toString(),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                      fontSize: 12),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                    ],
                                  ),
                                  if (addr.isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const CircleIconBadge(
                                          asset:
                                              'assets/images/ic_location_blue.png',
                                          fallbackIcon: Icons.location_on,
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            addr,
                                            style: const TextStyle(
                                                fontSize: 12,
                                                color: AppColors.greyDark),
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
                      )
                    else
                      EvmCard(
                        margin: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (_type != 4)
                              Container(
                                  width: 3, height: 50, color: AppColors.red),
                            SizedBox(width: _type != 4 ? 10 : 12),
                            Stack(
                              alignment: Alignment.bottomCenter,
                              children: [
                                AuthNetworkImage(
                                  endpoint: _providerTypeId == 2
                                      ? ApiEndpoints.physicianProfilePic
                                      : (_providerTypeId == 3
                                          ? ApiEndpoints.nursingProfilePic
                                          : ApiEndpoints.doctorProfilePic),
                                  queryParams: {
                                    'userId': _providerId,
                                    'docType': 'ProfilePic',
                                  },
                                  placeholderAsset: _providerTypeId == 2
                                      ? 'assets/images/physician_profile.png'
                                      : (_providerTypeId == 3
                                          ? 'assets/images/nursing_profile.png'
                                          : 'assets/images/doctor_profile.png'),
                                  width: 100,
                                  height: 100,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                if (_type == 4 &&
                                    genderLabel.isNotEmpty &&
                                    genderLabel != 'null')
                                  Positioned(
                                    bottom: 4,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                            color: AppColors.cardStroke),
                                      ),
                                      child: Text(
                                        genderLabel,
                                        style: const TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.black,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(width: 10),
                            const DashedDividerVertical(height: 100),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(right: 12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      displayName,
                                      style: const TextStyle(
                                        fontFamily: 'Montserrat',
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                    if ((d['speciality'] ??
                                            d['qualification'] ??
                                            '')
                                        .toString()
                                        .isNotEmpty)
                                      Text(
                                        [
                                          d['qualification'],
                                          d['speciality'] ??
                                              d['speciality_name'],
                                        ]
                                            .where((e) =>
                                                e != null &&
                                                e.toString().isNotEmpty &&
                                                e.toString() != 'null')
                                            .join(' - '),
                                        style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.lightBlue),
                                      ),
                                    if (exp.isNotEmpty && exp != 'null')
                                      Text(
                                        '$exp ${s.get('lblExYearDesc')}',
                                        style: const TextStyle(
                                            fontSize: 11,
                                            color: AppColors.greyDark),
                                      ),
                                    if (_type != 4 &&
                                        fee != null &&
                                        fee.toString().isNotEmpty &&
                                        fee.toString() != 'null') ...[
                                      const SizedBox(height: 6),
                                      Row(
                                        children: [
                                          const CircleIconBadge(
                                            asset: 'assets/images/ic_dollar.png',
                                            fallbackIcon: Icons.attach_money,
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              '${s.get('lblConsultationFees')}: $curr ${DateTimeUtils.formatAmount(fee)}',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: AppColors.lblBlue,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                    if (addr.isNotEmpty) ...[
                                      const SizedBox(height: 6),
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const CircleIconBadge(
                                            asset:
                                                'assets/images/ic_location_blue.png',
                                            fallbackIcon: Icons.location_on,
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              addr,
                                              style: const TextStyle(
                                                  fontSize: 11,
                                                  color: AppColors.greyDark),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (_type == 4 && firstInst != null) ...[
                      Builder(builder: (_) {
                        final st = int.tryParse(
                                firstInst['start_time']?.toString() ?? '0') ??
                            0;
                        final et = int.tryParse(
                                firstInst['end_time']?.toString() ?? '0') ??
                            0;
                        final iAddr = [
                          firstInst['street'],
                          firstInst['city'],
                          firstInst['region'],
                          'Ethiopia',
                        ]
                            .where((e) =>
                                e != null &&
                                e.toString().isNotEmpty &&
                                e.toString() != 'null')
                            .join(', ');
                        final vf = firstInst['video_consultation_fees'];
                        final ipf = firstInst['in_person_consultation_fees'];
                        return EvmCard(
                          margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${DateTimeUtils.slotIndexTo12Hour(st)} - ${DateTimeUtils.slotIndexTo12Hour(et)}  ${firstInst['institute_name'] ?? ''}',
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.lblBlue,
                                      ),
                                    ),
                                  ),
                                  if (_institutes.length > 1)
                                    InkWell(
                                      onTap: () => _showWorksAtSheet(context),
                                      child: Text(
                                        s.get('lblViewMore'),
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: AppColors.lightBlue,
                                          decoration: TextDecoration.underline,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              if (iAddr.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  iAddr,
                                  style: const TextStyle(
                                      fontSize: 11.5, color: AppColors.greyDark),
                                ),
                              ],
                              const DashedDividerHorizontal(marginVertical: 8),
                              Row(
                                children: [
                                  if (vf != null && vf.toString() != 'null')
                                    Expanded(
                                      child: Text(
                                        '${s.get('lblVideoConsultation')}: $curr ${DateTimeUtils.formatAmount(vf)}',
                                        style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.lblBlue),
                                      ),
                                    ),
                                  if (ipf != null && ipf.toString() != 'null')
                                    Expanded(
                                      child: Text(
                                        '${s.get('lblInPerson')}: $curr ${DateTimeUtils.formatAmount(ipf)}',
                                        style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.lblBlue),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                    // Full-width gradient horizontal calendar bar
                    Container(
                      height: 82,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xFF064E89), Color(0xFF2196BD)],
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                        ),
                      ),
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 6),
                        itemCount: 365,
                        itemBuilder: (_, idx) {
                          final day = today.add(Duration(days: idx));
                          final isSelected = day.year == _selectedDay.year &&
                              day.month == _selectedDay.month &&
                              day.day == _selectedDay.day;
                          return GestureDetector(
                            onTap: () {
                              setState(() {
                                _selectedDay = day;
                                _bookingDate =
                                    '${day.month}/${day.day}/${day.year}';
                              });
                              _loadSlots();
                            },
                            child: Container(
                              width: 58,
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? Colors.white.withValues(alpha: 0.22)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                                border: isSelected
                                    ? Border.all(color: Colors.white, width: 1.5)
                                    : null,
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    DateFormat('MMM').format(day),
                                    style: const TextStyle(
                                        fontSize: 11, color: Colors.white70),
                                  ),
                                  Text(
                                    DateFormat('EE').format(day),
                                    style: const TextStyle(
                                        fontSize: 11, color: Colors.white),
                                  ),
                                  Text(
                                    '${day.day}',
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    if (_type == 4)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
                        child: SegmentedControlRow(
                          labels: [
                            s.get('lblVideoConsultation'),
                            s.get('lblInPerson'),
                          ],
                          selectedIndex: _videoInPersonType == 2 ? 1 : 0,
                          onChanged: (idx) {
                            setState(
                                () => _videoInPersonType = idx == 1 ? 2 : 1);
                            _loadSlots();
                          },
                        ),
                      ),
                    const SizedBox(height: 10),
                    if (_loadingSlots)
                      const Padding(
                        padding: EdgeInsets.all(32),
                        child: Center(child: CircularLoader()),
                      )
                    else if (_slots.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(32),
                        child: Center(
                          child: Text(
                            s.get('lblSlotNotAvailable'),
                            style: const TextStyle(color: AppColors.greyLight),
                          ),
                        ),
                      )
                    else
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Column(
                          children: [
                            if (earlyMorning.isNotEmpty)
                              _buildSlotBucket('Early Morning', earlyMorning),
                            if (morning.isNotEmpty)
                              _buildSlotBucket(s.get('lblMorning'), morning),
                            if (afternoon.isNotEmpty)
                              _buildSlotBucket(
                                  s.get('lblAfternoon'), afternoon),
                            if (evening.isNotEmpty)
                              _buildSlotBucket(s.get('lblEvening'), evening),
                            if (night.isNotEmpty)
                              _buildSlotBucket('Night', night),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSlotBucket(String title, List<Map<String, dynamic>> list) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        children: [
          Center(
            child: Text(
              title,
              style: const TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.lblBlue,
              ),
            ),
          ),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: 2.0,
            ),
            itemCount: list.length,
            itemBuilder: (_, i) {
              final slot = list[i];
              final st = _resolveStartSlot(slot);
              final timeLabel = DateTimeUtils.slotIndexTo12Hour(st);
              final rawSlotFee = slot['consultation_fees']?.toString().trim() ?? '';
              final fee = (rawSlotFee.isNotEmpty && rawSlotFee != 'null')
                  ? DateTimeUtils.formatAmount(rawSlotFee)
                  : '';
              return InkWell(
                onTap: () => _onSlotTapped(slot),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.cardStroke),
                  ),
                  padding: const EdgeInsets.all(4),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        timeLabel,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.lightBlue,
                        ),
                      ),
                      if (fee.isNotEmpty && fee != 'null')
                        Text(
                          'ETB $fee',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.lightBlue,
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
