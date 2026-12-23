import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/utils/date_time_utils.dart';
import '../../core/widgets/circular_loader.dart';
import '../../core/widgets/common_widgets.dart';
import 'diagnostic_booking_option_screen.dart';

/// Exact port of Android `Fragment_Book_Appointment_Laboratory.java` (handles both Lab and Imaging).
class DiagnosticBookSlotScreen extends StatefulWidget {
  final Map<String, dynamic> detailsBundle;
  final void Function(String destination, {Map<String, dynamic>? args})
      onNavigateDestination;

  const DiagnosticBookSlotScreen({
    super.key,
    required this.detailsBundle,
    required this.onNavigateDestination,
  });

  @override
  State<DiagnosticBookSlotScreen> createState() =>
      _DiagnosticBookSlotScreenState();
}

class _DiagnosticBookSlotScreenState extends State<DiagnosticBookSlotScreen> {
  late int _labId;
  late int _imagingId;
  late String _testCategoryIds;
  late String _bookingDate;
  DateTime _selectedDay = DateTimeUtils.currentEatNow();
  bool _testsExpanded = true;

  List<Map<String, dynamic>> _slots = [];
  List<Map<String, dynamic>> _tests = [];
  bool _loadingSlots = true;

  bool get _isImaging => _imagingId != 0;
  int get _centerId => _isImaging ? _imagingId : _labId;

  @override
  void initState() {
    super.initState();
    final b = widget.detailsBundle;
    _labId = int.tryParse(b['lab_id']?.toString() ?? '0') ?? 0;
    _imagingId = int.tryParse(b['imaging_id']?.toString() ?? '0') ?? 0;
    _testCategoryIds = b['test_category_ids']?.toString() ?? '';
    _selectedDay = DateTimeUtils.currentEatNow();
    _bookingDate = '${_selectedDay.month}/${_selectedDay.day}/${_selectedDay.year}';
    _loadTests();
    _loadSlots();
  }

  Future<void> _loadTests() async {
    if (_testCategoryIds.isEmpty) return;
    try {
      final endpoint = _isImaging
          ? ApiEndpoints.imagingTestCategoriesListById
          : ApiEndpoints.labTestCategoriesListById;
      final param = _isImaging
          ? 'imagingcenter_id=$_imagingId&test_category_ids=$_testCategoryIds'
          : 'laboratory_id=$_labId&test_category_ids=$_testCategoryIds';
      final res = await ApiClient.instance.get(endpoint, paramString: param);
      if (!mounted) return;
      if (res is List) {
        setState(() {
          _tests = res.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        });
      }
    } catch (_) {}
  }

  Future<void> _loadSlots() async {
    setState(() => _loadingSlots = true);
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.doctorAppointmentSlot,
        body: {
          'slot_date': _bookingDate,
          'type': 2,
          'provider_id': _centerId,
          'provider_type': _isImaging ? 5 : 4,
          'locked': 0,
        },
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

  Future<void> _onSlotTap(Map<String, dynamic> slot) async {
    final s = AppStrings.of(context);
    final st = int.tryParse(slot['start_time']?.toString() ?? '0') ?? 0;
    final et = int.tryParse(slot['end_time']?.toString() ?? '${st + 1}') ??
        (st + 1);
    final startStr = DateTimeUtils.slotIndexTo12Hour(st);
    final endStr = DateTimeUtils.slotIndexTo12Hour(et);
    final timeRange = '$startStr - $endStr';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text('${s.get('lblAreYouSureYouWantToBookSlotOf')} $startStr?'),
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

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DiagnosticBookingOptionScreen(
          detailsBundle: {
            ...widget.detailsBundle,
            'id': slot['id'],
            'provider_id': slot['provider_id'] ?? _centerId,
            'lab_id': _labId,
            'imaging_id': _imagingId,
            'laboratoryId': _centerId,
            'slot_datetime': slot['slot_datetime'],
            'time': timeRange,
          },
          onNavigateDestination: widget.onNavigateDestination,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final b = widget.detailsBundle;
    final earlyMorning = <Map<String, dynamic>>[];
    final morning = <Map<String, dynamic>>[];
    final afternoon = <Map<String, dynamic>>[];
    final evening = <Map<String, dynamic>>[];
    final night = <Map<String, dynamic>>[];

    for (final slot in _slots) {
      final st = int.tryParse(slot['start_time']?.toString() ?? '0') ?? 0;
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
    final centerAddr = [
      b['shop_no'],
      b['street'],
      b['city'],
      b['region'],
      b['country'],
    ]
        .where((e) =>
            e != null && e.toString().isNotEmpty && e.toString() != 'null')
        .join(', ');
    final contactNo = b['public_contact_no']?.toString() ?? '';

    return Scaffold(
      backgroundColor: AppColors.white,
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
                    EvmCard(
                      margin: const EdgeInsets.all(12),
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: AuthNetworkImage(
                                  endpoint: _isImaging
                                      ? ApiEndpoints.imagingProfilePic
                                      : ApiEndpoints.laboratoryProfilePic,
                                  queryParams: {
                                    'userId': _centerId,
                                    'docType': 'StorePic',
                                  },
                                  placeholderAsset: _isImaging
                                      ? 'assets/images/imaging_profile.png'
                                      : 'assets/images/laboratory_profile.png',
                                  width: 80,
                                  height: 80,
                                  circular: false,
                                ),
                              ),
                              const SizedBox(width: 10),
                              const DashedDividerVertical(height: 80),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      b['store_name']?.toString() ?? '',
                                      style: const TextStyle(
                                        fontFamily: 'Montserrat',
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                        color: AppColors.blue,
                                      ),
                                    ),
                                    if (contactNo.isNotEmpty &&
                                        contactNo != 'null') ...[
                                      const SizedBox(height: 3),
                                      Text(
                                        'M : $contactNo',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.lightBlue,
                                        ),
                                      ),
                                    ],
                                    if (centerAddr.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const CircleIconBadge(
                                            icon: Icons.location_on,
                                            size: 18,
                                            iconSize: 11,
                                          ),
                                          const SizedBox(width: 5),
                                          Expanded(
                                            child: Text(
                                              centerAddr,
                                              style: const TextStyle(
                                                fontSize: 11.5,
                                                color: AppColors.greyDark,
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
                          if (_tests.isNotEmpty) ...[
                            const DashedDividerHorizontal(marginVertical: 10),
                            InkWell(
                              onTap: () => setState(
                                  () => _testsExpanded = !_testsExpanded),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    _isImaging
                                        ? s.get(
                                            'lblShowSelectedImageScansPrice')
                                        : s.get('lblShowSelectedTestsPrice'),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12.5,
                                      color: AppColors.blue,
                                    ),
                                  ),
                                  Text(
                                    _testsExpanded
                                        ? s.get('lblHide')
                                        : s.get('lblShow'),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12.5,
                                      color: AppColors.lightBlue,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (_testsExpanded) ...[
                              const SizedBox(height: 6),
                              ..._tests.map((t) {
                                final p = double.tryParse(
                                        t['pricing']?.toString() ?? '0') ??
                                    0;
                                final disc = double.tryParse(
                                        t['discount_percentage']?.toString() ??
                                            '0') ??
                                    0;
                                final pay = p - (disc / 100) * p;
                                final name = (t[_isImaging
                                            ? 'imaging_test_category_name'
                                            : 'lab_test_category_name'] ??
                                        '')
                                    .toString();
                                return Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 2),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                          child: Text(name,
                                              style: const TextStyle(
                                                  fontSize: 12))),
                                      Text('ETB ${pay.toStringAsFixed(2)}',
                                          style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.blue)),
                                    ],
                                  ),
                                );
                              }),
                            ],
                          ],
                        ],
                      ),
                    ),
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
                          final sel = day.year == _selectedDay.year &&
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
                                color: sel
                                    ? Colors.white.withValues(alpha: 0.22)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                                border: sel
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
                    const SizedBox(height: 12),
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
                              _bucket('Early Morning', earlyMorning),
                            if (morning.isNotEmpty)
                              _bucket(s.get('lblMorning'), morning),
                            if (afternoon.isNotEmpty)
                              _bucket(s.get('lblAfternoon'), afternoon),
                            if (evening.isNotEmpty)
                              _bucket(s.get('lblEvening'), evening),
                            if (night.isNotEmpty) _bucket('Night', night),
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

  Widget _bucket(String title, List<Map<String, dynamic>> list) {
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
            padding: EdgeInsets.zero,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio:
                  MediaQuery.sizeOf(context).width < 360 ? 2.05 : 2.3,
            ),
            itemCount: list.length,
            itemBuilder: (_, i) {
              final slot = list[i];
              final st = int.tryParse(slot['start_time']?.toString() ?? '0') ?? 0;
              return InkWell(
                onTap: () => _onSlotTap(slot),
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.lightBlue),
                  ),
                  child: Text(
                    DateTimeUtils.slotIndexTo12Hour(st),
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.lightBlue,
                    ),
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
