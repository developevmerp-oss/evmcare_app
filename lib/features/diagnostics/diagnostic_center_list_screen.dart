import 'package:flutter/material.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/app_preferences.dart';
import '../../core/utils/date_time_utils.dart';
import '../../core/widgets/circular_loader.dart';
import '../../core/widgets/common_widgets.dart';
import 'diagnostic_book_slot_screen.dart';
import 'diagnostic_filter_screen.dart';
import 'diagnostic_test_selection_screen.dart';

/// Exact port of `Fragment_Laboratory_List` and `Fragment_Imagine_Center`.
class DiagnosticCenterListScreen extends StatefulWidget {
  final bool isImaging;
  final List<int>? selectedKeys;
  final List<String>? selectedValues;
  final int purchasedPlanLabId;
  final int membershipPlanId;
  final bool isFromPurchasedPlan;
  final bool fromAppointmentDetail;
  final VoidCallback onMenuPressed;
  final VoidCallback? onBack;
  final void Function(String destination, {Map<String, dynamic>? args})
      onNavigateDestination;

  const DiagnosticCenterListScreen({
    super.key,
    required this.isImaging,
    this.selectedKeys,
    this.selectedValues,
    this.purchasedPlanLabId = 0,
    this.membershipPlanId = 0,
    this.isFromPurchasedPlan = false,
    this.fromAppointmentDetail = false,
    required this.onMenuPressed,
    this.onBack,
    required this.onNavigateDestination,
  });

  @override
  State<DiagnosticCenterListScreen> createState() =>
      _DiagnosticCenterListScreenState();
}

class _DiagnosticCenterListScreenState
    extends State<DiagnosticCenterListScreen> {
  final List<Map<String, dynamic>> _items = [];
  final Map<int, List<Map<String, dynamic>>> _centerTestsCache = {};
  final Set<int> _expandedCenters = {};

  late List<int> _activeKeys;
  late List<String> _activeValues;
  int _selectedRadius = 0;
  bool _loading = true;
  bool _hasMore = false;
  int _currentPage = 1;
  bool _testsExpanded = false;

  String get _prefix => widget.isImaging ? 'imaging' : 'laboratory';
  String get _keysCsv => _activeKeys.join(',');

  @override
  void initState() {
    super.initState();
    _activeKeys = List<int>.from(widget.selectedKeys ?? []);
    _activeValues = List<String>.from(widget.selectedValues ?? []);
    _selectedRadius =
        AppPreferences.instance.getInt('${_prefix}_selected_radius', 0);
    _loadCenters(isFirstLoad: true);
  }

  Future<void> _loadCenters({required bool isFirstLoad}) async {
    if (isFirstLoad) {
      setState(() {
        _loading = true;
        _currentPage = 1;
        _items.clear();
      });
    }

    final prefs = AppPreferences.instance;
    final cityId = prefs.getInt('${_prefix}_filter_selected_city_id', 0);
    final regionId = prefs.getInt('${_prefix}_filter_selected_region_id', 0);
    final currentDate = DateTimeUtils.currentEatDateMDY();
    final savedDate = prefs.getString('${_prefix}_selected_date', '');
    final effectiveDate = savedDate.isEmpty ? currentDate : savedDate;
    final startTime = (savedDate.isEmpty || savedDate == currentDate)
        ? DateTimeUtils.currentSlotIndex()
        : 0;

    final body = <String, dynamic>{
      'status': 1,
      'approved': 1,
      'store_name': '',
      if (!widget.isImaging) 'country_id': null,
      if (!widget.isImaging) 'testcategoryid': null,
      'region_id': regionId,
      'city_id': cityId,
      'page_no': _currentPage,
      'start_time': startTime,
      'filter_slot_date': effectiveDate,
    };

    if (widget.isFromPurchasedPlan && widget.purchasedPlanLabId != 0) {
      body['membership_access_status'] = 1;
      body['membership_plan_purchased_id'] = widget.purchasedPlanLabId;
    }

    if (_keysCsv.isNotEmpty) {
      body['test_category_ids'] = _keysCsv;
    }

    if (_selectedRadius != 0) {
      body['radius'] = _selectedRadius;
      body['latitude'] = prefs.getString('${_prefix}_selected_latitude', '');
      body['longitude'] = prefs.getString('${_prefix}_selected_longitude', '');
    }

    try {
      final res = await ApiClient.instance.post(
        widget.isImaging
            ? ApiEndpoints.imagineCenterList
            : ApiEndpoints.laboratoryList,
        body: body,
      );
      if (!mounted) return;
      final list = res is List
          ? res.map((e) => Map<String, dynamic>.from(e as Map)).toList()
          : <Map<String, dynamic>>[];
      setState(() {
        _items.addAll(list);
        _hasMore = list.length >= 10;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleTestsForCenter(int centerId) async {
    if (_expandedCenters.contains(centerId)) {
      setState(() => _expandedCenters.remove(centerId));
      return;
    }
    if (_centerTestsCache.containsKey(centerId)) {
      setState(() => _expandedCenters.add(centerId));
      return;
    }

    LoadingDialog.show(context, AppStrings.of(context).get('lblPleaseWait'));
    try {
      final endpoint = widget.isImaging
          ? ApiEndpoints.imagingTestCategoriesListById
          : ApiEndpoints.labTestCategoriesListById;
      final param = widget.isImaging
          ? 'imagingcenter_id=$centerId&test_category_ids=$_keysCsv'
          : 'laboratory_id=$centerId&test_category_ids=$_keysCsv';
      final res = await ApiClient.instance.get(endpoint, paramString: param);
      if (!mounted) return;
      LoadingDialog.hide(context);
      final list = res is List
          ? res.map((e) => Map<String, dynamic>.from(e as Map)).toList()
          : <Map<String, dynamic>>[];
      setState(() {
        _centerTestsCache[centerId] = list;
        _expandedCenters.add(centerId);
      });
    } catch (_) {
      if (mounted) LoadingDialog.hide(context);
    }
  }

  Future<void> _openFilters() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => DiagnosticFilterScreen(
          isImaging: widget.isImaging,
          initialKeys: _activeKeys,
          initialValues: _activeValues,
          fromCenterList: true,
          onMenuPressed: widget.onMenuPressed,
          onBack: () => Navigator.of(context).pop(false),
          onNavigateDestination: widget.onNavigateDestination,
        ),
      ),
    );
    if (changed == true) {
      setState(() {
        _selectedRadius =
            AppPreferences.instance.getInt('${_prefix}_selected_radius', 0);
      });
      _loadCenters(isFirstLoad: true);
    }
  }

  Future<void> _resetAllFilters() async {
    setState(() {
      _selectedRadius = 0;
      _activeKeys = [];
      _activeValues = [];
    });
    final prefs = AppPreferences.instance;
    await prefs.setInt('${_prefix}_filter_selected_region_id', 0);
    await prefs.setInt('${_prefix}_filter_selected_city_id', 0);
    await prefs.remove('${_prefix}_selected_radius');
    _loadCenters(isFirstLoad: true);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final selectedNames = _activeValues;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          EvmAppHeader(
            title: widget.isImaging
                ? s.get('lblImagineCenterListTitle')
                : s.get('lblLaboratoryListTitle'),
            onMenu: widget.onMenuPressed,
            onBack: widget.onBack ?? () => Navigator.of(context).pop(),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if ((widget.isFromPurchasedPlan &&
                        widget.purchasedPlanLabId != 0) ||
                    widget.fromAppointmentDetail)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.blueLightStroke,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      widget.fromAppointmentDetail
                          ? (widget.isImaging
                              ? s.get(
                                  'lblSearchingImagingForImageScansAppointmentDetails')
                              : s.get(
                                  'lblSearchingLabForImageScansFromAppointmentDetails'))
                          : (widget.isImaging
                              ? s.get('lblSearchingImagingForImageScans')
                              : s.get('lblSearchingLabForImageScans')),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.blue,
                      ),
                    ),
                  ),
                if (selectedNames.isNotEmpty) ...[
                  EvmCard(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: InkWell(
                                onTap: () => setState(
                                    () => _testsExpanded = !_testsExpanded),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${widget.isImaging ? s.get('lblSelectedImageScans') : s.get('lblShowSelectedTests')} (${selectedNames.length})',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                          color: AppColors.blue,
                                        ),
                                      ),
                                    ),
                                    Icon(
                                      _testsExpanded
                                          ? Icons.expand_less
                                          : Icons.expand_more,
                                      color: AppColors.blue,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (!widget.isFromPurchasedPlan &&
                                !widget.fromAppointmentDetail) ...[
                              const SizedBox(width: 8),
                              InkWell(
                                onTap: () {
                                  Navigator.of(context).pushReplacement(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          DiagnosticTestSelectionScreen(
                                        isImaging: widget.isImaging,
                                        initialKeys: _activeKeys,
                                        initialValues: _activeValues,
                                        onMenuPressed: widget.onMenuPressed,
                                        onNavigateDestination:
                                            widget.onNavigateDestination,
                                      ),
                                    ),
                                  );
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(14),
                                    border:
                                        Border.all(color: AppColors.cardStroke),
                                  ),
                                  child: Text(
                                    s.get('lblChange'),
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.blue,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (_testsExpanded) ...[
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children:
                                selectedNames.map((n) => Chip(label: Text(n))).toList(),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (widget.isFromPurchasedPlan || widget.fromAppointmentDetail)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: SizedBox(
                        height: 36,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: AppColors.red),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          onPressed: _resetAllFilters,
                          child: Text(
                            widget.isImaging
                                ? s.get(
                                    'lblRemoveAndSearchImagingCenterNormally')
                                : s.get(
                                    'lblRemoveAndSearchImageScansNormally'),
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.red,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
                Row(
                  children: [
                    Expanded(
                      flex: 8,
                      child: Container(
                        height: 42,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.cardStroke),
                        ),
                        child: Row(
                          children: [
                            Text(
                              '${s.get('lblSearchWithin')}: ',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.blue,
                              ),
                            ),
                            Expanded(
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<int>(
                                  isExpanded: true,
                                  value: _selectedRadius,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.black,
                                  ),
                                  items: const [
                                    DropdownMenuItem(
                                        value: 0,
                                        child: Text('Select Radius')),
                                    DropdownMenuItem(
                                        value: 1, child: Text('1 Km')),
                                    DropdownMenuItem(
                                        value: 2, child: Text('2 Km')),
                                    DropdownMenuItem(
                                        value: 3, child: Text('3 Km')),
                                    DropdownMenuItem(
                                        value: 4, child: Text('4 Km')),
                                    DropdownMenuItem(
                                        value: 5, child: Text('5 Km')),
                                  ],
                                  onChanged: (v) async {
                                    _selectedRadius = v ?? 0;
                                    await AppPreferences.instance.setInt(
                                        '${_prefix}_selected_radius',
                                        _selectedRadius);
                                    _loadCenters(isFirstLoad: true);
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: InkWell(
                        onTap: _openFilters,
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          height: 42,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.cardStroke),
                          ),
                          child: const Center(
                            child: Icon(
                              Icons.tune,
                              size: 20,
                              color: AppColors.blue,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (!_loading)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      '${widget.isImaging ? s.get('lblAvailableImagingCenters') : s.get('lblAvailableLaboratories')} (${_items.length})',
                      style: const TextStyle(
                        fontFamily: 'Montserrat',
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: AppColors.blue,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => _loadCenters(isFirstLoad: true),
              child: _loading
                  ? const EvmShimmerList(count: 6, height: 140)
                  : _items.isEmpty
                      ? ListView(
                          children: [
                            const SizedBox(height: 100),
                            Center(
                              child: Column(
                                children: [
                                  Text(s.get('lblNoDataFound')),
                                  const SizedBox(height: 10),
                                  ElevatedButton(
                                    onPressed: _resetAllFilters,
                                    child: Text(s.get('lblResetFilter')),
                                  ),
                                ],
                              ),
                            ),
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
                                  _loadCenters(isFirstLoad: false);
                                },
                                child: Text(s.get('lblLoadMore')),
                              );
                            }

                            final item = _items[i];
                            final id =
                                int.tryParse(item['id']?.toString() ?? '0') ??
                                    0;
                            final addr = [
                              item['shop_no'],
                              item['street'],
                              item['city'],
                              item['region'],
                              item['country'],
                            ]
                                .where((e) =>
                                    e != null &&
                                    e.toString().isNotEmpty &&
                                    e.toString() != 'null')
                                .join(', ');
                            final expanded = _expandedCenters.contains(id);
                            final tests = _centerTestsCache[id] ?? [];
                            final ratio = double.tryParse(
                                    item['completion_ratio']?.toString() ??
                                        '0') ??
                                0;
                            final slotCount = int.tryParse(
                                    item['slot_count']?.toString() ?? '0') ??
                                0;

                            return EvmCard(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        width: 3,
                                        height: 50,
                                        margin: const EdgeInsets.only(
                                            right: 8, top: 24),
                                        color: AppColors.red,
                                      ),
                                      Column(
                                        children: [
                                          ClipRRect(
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            child: AuthNetworkImage(
                                              endpoint: widget.isImaging
                                                  ? ApiEndpoints.imagingProfilePic
                                                  : ApiEndpoints
                                                      .laboratoryProfilePic,
                                              queryParams: {
                                                'userId': id,
                                                'docType': 'StorePic',
                                              },
                                              placeholderAsset: widget.isImaging
                                                  ? 'assets/images/imaging_profile.png'
                                                  : 'assets/images/laboratory_profile.png',
                                              width: 100,
                                              height: 100,
                                              circular: false,
                                            ),
                                          ),
                                          if (ratio > 0) ...[
                                            const SizedBox(height: 5),
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(Icons.thumb_up,
                                                    size: 13,
                                                    color: AppColors.green),
                                                const SizedBox(width: 4),
                                                Text(
                                                  '${item['completion_ratio']}%',
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w600,
                                                    color: AppColors.green,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ],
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
                                              item['store_name']?.toString() ??
                                                  '',
                                              style: const TextStyle(
                                                fontFamily: 'Montserrat',
                                                fontWeight: FontWeight.bold,
                                                fontSize: 15,
                                                color: AppColors.blue,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            if ((item['public_contact_no']
                                                            ?.toString() ??
                                                        '')
                                                    .isNotEmpty &&
                                                item['public_contact_no']
                                                        .toString() !=
                                                    'null')
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                    bottom: 5),
                                                child: Text(
                                                  'M : ${item['public_contact_no']}',
                                                  style: const TextStyle(
                                                    fontSize: 12.5,
                                                    fontWeight: FontWeight.w600,
                                                    color: AppColors.lightBlue,
                                                  ),
                                                ),
                                              ),
                                            Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                const CircleIconBadge(
                                                  icon: Icons.location_on,
                                                  size: 20,
                                                  iconSize: 12,
                                                ),
                                                const SizedBox(width: 5),
                                                Expanded(
                                                  child: Text(
                                                    addr,
                                                    style: const TextStyle(
                                                      fontSize: 12,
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
                                  const SizedBox(height: 12),
                                  EvmGradientButton(
                                    text: s.get('lblBookAppointment'),
                                    height: 40,
                                    onPressed: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              DiagnosticBookSlotScreen(
                                            detailsBundle: {
                                              'id': id,
                                              if (!widget.isImaging) 'lab_id': id,
                                              if (widget.isImaging)
                                                'imaging_id': id,
                                              'store_name': item['store_name'],
                                              'geoLocation':
                                                  item['geoLocation'],
                                              'public_contact_no':
                                                  item['public_contact_no'],
                                              'public_contact_email':
                                                  item['public_contact_email'],
                                              'completion_ratio':
                                                  item['completion_ratio'],
                                              'shop_no': item['shop_no'],
                                              'street': item['street'],
                                              'city': item['city'],
                                              'region': item['region'],
                                              'country': item['country'],
                                              'selectedKeysList': _activeKeys,
                                              'selectedValuesList':
                                                  _activeValues,
                                              'test_category_ids': _keysCsv,
                                              'purchasedPlanLabId':
                                                  widget.purchasedPlanLabId,
                                              'membership_plan_id':
                                                  widget.membershipPlanId,
                                              'fromAppointmentDetail':
                                                  widget.fromAppointmentDetail,
                                            },
                                            onNavigateDestination:
                                                widget.onNavigateDestination,
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    '$slotCount ${s.get('lblSlotsAvailable')}',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: slotCount > 0
                                          ? AppColors.blue
                                          : AppColors.red,
                                    ),
                                  ),
                                  if (_keysCsv.isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    const DashedDividerHorizontal(),
                                    const SizedBox(height: 6),
                                    InkWell(
                                      onTap: () => _toggleTestsForCenter(id),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            widget.isImaging
                                                ? s.get(
                                                    'lblShowSelectedImageScansPrice')
                                                : s.get(
                                                    'lblShowSelectedTestsPrice'),
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.blue,
                                            ),
                                          ),
                                          Text(
                                            expanded
                                                ? s.get('lblHide')
                                                : s.get('lblShow'),
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.bold,
                                              color: AppColors.lightBlue,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (expanded) ...[
                                      const SizedBox(height: 6),
                                      ...tests.map((t) {
                                        final p = double.tryParse(
                                                t['pricing']?.toString() ??
                                                    '0') ??
                                            0;
                                        final disc = double.tryParse(
                                                t['discount_percentage']
                                                        ?.toString() ??
                                                    '0') ??
                                            0;
                                        final payable = p - (disc / 100) * p;
                                        final name = (t[widget.isImaging
                                                    ? 'imaging_test_category_name'
                                                    : 'lab_test_category_name'] ??
                                                '')
                                            .toString();
                                        return Padding(
                                          padding: const EdgeInsets.symmetric(
                                              vertical: 2, horizontal: 4),
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              Expanded(child: Text(name)),
                                              Text(
                                                'ETB ${p.toStringAsFixed(0)} - ${disc.toStringAsFixed(0)}% = ETB ${payable.toStringAsFixed(2)}',
                                                style: const TextStyle(
                                                    fontSize: 11.5,
                                                    fontWeight:
                                                        FontWeight.w600),
                                              ),
                                            ],
                                          ),
                                        );
                                      }),
                                    ],
                                  ],
                                ],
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
