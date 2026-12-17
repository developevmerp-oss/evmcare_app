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
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      AuthNetworkImage(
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
                        width: 48,
                        height: 48,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              b['store_name']?.toString() ?? '',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                color: AppColors.primary,
                              ),
                            ),
                            if (centerAddr.isNotEmpty)
                              Text(
                                centerAddr,
                                style: const TextStyle(
                                    fontSize: 11.5, color: AppColors.greyDark),
                              ),
                            if (contactNo.isNotEmpty && contactNo != 'null')
                              Text(
                                contactNo,
                                style: const TextStyle(
                                    fontSize: 12, color: AppColors.lightBlue),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (_tests.isNotEmpty) ...[
                    const Divider(),
                    InkWell(
                      onTap: () =>
                          setState(() => _testsExpanded = !_testsExpanded),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _isImaging
                                ? s.get('lblSearchSelectedImageScans')
                                : s.get('lblSearchSelectedTests'),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12.5,
                              color: AppColors.primary,
                            ),
                          ),
                          Icon(
                            _testsExpanded
                                ? Icons.expand_less
                                : Icons.expand_more,
                            color: AppColors.primary,
                          ),
                        ],
                      ),
                    ),
                    if (_testsExpanded) ...[
                      const SizedBox(height: 4),
                      ..._tests.map((t) {
                        final p =
                            double.tryParse(t['pricing']?.toString() ?? '0') ??
                                0;
                        final disc = double.tryParse(
                                t['discount_percentage']?.toString() ?? '0') ??
                            0;
                        final pay = p - (disc / 100) * p;
                        final name = (t[_isImaging
                                    ? 'imaging_test_category_name'
                                    : 'lab_test_category_name'] ??
                                '')
                            .toString();
                        return Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                                child: Text(name,
                                    style: const TextStyle(fontSize: 12))),
                            Text('ETB ${pay.toStringAsFixed(2)}',
                                style: const TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.w600)),
                          ],
                        );
                      }),
                    ],
                  ],
                ],
              ),
            ),
          ),
          SizedBox(
            height: 76,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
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
                      _bookingDate = '${day.month}/${day.day}/${day.year}';
                    });
                    _loadSlots();
                  },
                  child: Container(
                    width: 60,
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(
                      color: sel ? AppColors.darkBlue : Colors.white,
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
                              color: sel ? Colors.white70 : AppColors.greyDark),
                        ),
                        Text(
                          '${day.day}',
                          style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: sel ? Colors.white : AppColors.primary),
                        ),
                        Text(
                          DateFormat('E').format(day),
                          style: TextStyle(
                              fontSize: 11,
                              color: sel ? Colors.white70 : AppColors.greyDark),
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
    );
  }

  Widget _bucket(String title, List<Map<String, dynamic>> list) {
    return Card(
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: const TextStyle(
                    fontWeight: FontWeight.bold, color: AppColors.primary)),
            const SizedBox(height: 8),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
                childAspectRatio: 2.3,
              ),
              itemCount: list.length,
              itemBuilder: (_, i) {
                final slot = list[i];
                final st =
                    int.tryParse(slot['start_time']?.toString() ?? '0') ?? 0;
                return InkWell(
                  onTap: () => _onSlotTap(slot),
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.darkBlue),
                    ),
                    child: Text(
                      DateTimeUtils.slotIndexTo12Hour(st),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: AppColors.darkBlue,
                      ),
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
