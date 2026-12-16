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
  DateTime _selectedDay = DateTime.now();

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
    final int bodyProviderType;
    if (_type == 1 || _type == 2 || _type == 3) {
      bodyProviderType = _type;
    } else if (_type == 7) {
      bodyProviderType = 7;
    } else {
      bodyProviderType = _providerTypeId;
    }

    final body = <String, dynamic>{
      'provider_id': _providerId,
      'slot_date': _bookingDate,
      'provider_type': bodyProviderType,
      'locked': 0,
    };
    if (_type == 7) {
      body['type'] = 1;
    } else if (_type == 4) {
      body['type'] = _videoInPersonType;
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
        ? ''
        : [
            matchedInstitute['street'],
            matchedInstitute['city'],
            matchedInstitute['region'],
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
              'id': slot['id'],
              'package_id': _providerId,
              'isComeFromSlotListPage': true,
              'slot_datetime': slot['slot_datetime'],
              'slot_datetimeBoth': slot['slot_datetime'],
            },
            onNavigateDestination: widget.onNavigateDestination,
          ),
        ),
      );
      return;
    }

    final d = widget.detailsBundle ?? widget.appointmentDetailsBundle ?? {};
    final fee = (slot['consultation_fees']?.toString() ?? '')
        .replaceAll('.0', '');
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

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final d = widget.detailsBundle ??
        widget.homeCareDetailsBundle ??
        widget.appointmentDetailsBundle ??
        {};
    final displayName = d['name']?.toString() ??
        d['DoctorName']?.toString() ??
        '${d['first_name'] ?? ''} ${d['last_name'] ?? ''}'.trim();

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

    final today = DateTime.now();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          EvmAppHeader(
            title: s.get('lblBookAppointment'),
            onBack: () => Navigator.of(context).pop(),
          ),
          Card(
            margin: const EdgeInsets.all(12),
            color: Colors.white,
            child: ListTile(
              title: Text(
                displayName,
                style: const TextStyle(
                  fontFamily: 'Montserrat',
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
              ),
              subtitle: Text(
                (d['speciality'] ?? d['qualification'] ?? '').toString(),
              ),
            ),
          ),
          if (_type == 4)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Expanded(
                    child: RadioListTile<int>(
                      value: 1,
                      groupValue: _videoInPersonType,
                      title: Text(s.get('lblVideoConsultation')),
                      onChanged: (v) {
                        setState(() => _videoInPersonType = v ?? 1);
                        _loadSlots();
                      },
                    ),
                  ),
                  Expanded(
                    child: RadioListTile<int>(
                      value: 2,
                      groupValue: _videoInPersonType,
                      title: Text(s.get('lblInPerson')),
                      onChanged: (v) {
                        setState(() => _videoInPersonType = v ?? 2);
                        _loadSlots();
                      },
                    ),
                  ),
                ],
              ),
            ),
          SizedBox(
            height: 78,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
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
                      _bookingDate = '${day.month}/${day.day}/${day.year}';
                    });
                    _loadSlots();
                  },
                  child: Container(
                    width: 62,
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(
                      color: isSelected ? AppColors.darkBlue : Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.blueLightStroke),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          DateFormat('MMM').format(day),
                          style: TextStyle(
                            fontSize: 11,
                            color: isSelected ? Colors.white70 : AppColors.greyDark,
                          ),
                        ),
                        Text(
                          '${day.day}',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: isSelected ? Colors.white : AppColors.primary,
                          ),
                        ),
                        Text(
                          DateFormat('E').format(day),
                          style: TextStyle(
                            fontSize: 11,
                            color: isSelected ? Colors.white70 : AppColors.greyDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _loadingSlots
                ? const Center(child: CircularLoader())
                : _slots.isEmpty
                    ? Center(child: Text(s.get('lblSlotNotAvailable')))
                    : ListView(
                        padding: const EdgeInsets.all(12),
                        children: [
                          if (earlyMorning.isNotEmpty)
                            _buildSlotBucket('Early Morning', earlyMorning),
                          if (morning.isNotEmpty)
                            _buildSlotBucket(s.get('lblMorning'), morning),
                          if (afternoon.isNotEmpty)
                            _buildSlotBucket(s.get('lblAfternoon'), afternoon),
                          if (evening.isNotEmpty)
                            _buildSlotBucket(s.get('lblEvening'), evening),
                          if (night.isNotEmpty)
                            _buildSlotBucket('Night', night),
                        ],
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildSlotBucket(String title, List<Map<String, dynamic>> list) {
    return Card(
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontFamily: 'Montserrat',
                fontWeight: FontWeight.bold,
                color: AppColors.primary,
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
                final fee = (slot['consultation_fees']?.toString() ?? '')
                    .replaceAll('.0', '');
                return InkWell(
                  onTap: () => _onSlotTapped(slot),
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.darkBlue),
                    ),
                    padding: const EdgeInsets.all(4),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          timeLabel,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: AppColors.darkBlue,
                          ),
                        ),
                        if (fee.isNotEmpty && fee != 'null')
                          Text(
                            'ETB $fee',
                            style: const TextStyle(
                              fontSize: 10,
                              color: AppColors.green,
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
      ),
    );
  }
}
