import 'package:flutter/material.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/app_preferences.dart';
import '../../core/utils/date_time_utils.dart';
import '../../core/widgets/common_widgets.dart';

/// Exact port of Android `Fragment_Purchased_Plan_Details.java`.
class PurchasedPlanDetailsScreen extends StatefulWidget {
  final Map<String, dynamic> planBundle;
  final void Function(String destination, {Map<String, dynamic>? args})
      onNavigateDestination;

  const PurchasedPlanDetailsScreen({
    super.key,
    required this.planBundle,
    required this.onNavigateDestination,
  });

  @override
  State<PurchasedPlanDetailsScreen> createState() =>
      _PurchasedPlanDetailsScreenState();
}

class _PurchasedPlanDetailsScreenState
    extends State<PurchasedPlanDetailsScreen> {
  List<Map<String, dynamic>> _labTests = [];
  List<Map<String, dynamic>> _imagingTests = [];
  bool _loading = true;
  final Map<int, String> _selectedLab = {};
  final Map<int, String> _selectedImaging = {};

  List<Map<String, dynamic>> _regions = [];
  List<Map<String, dynamic>> _labCities = [];
  List<Map<String, dynamic>> _imagingCities = [];
  int _selectedRegionLab = 0;
  int _selectedCityLab = 0;
  int _selectedRegionImaging = 0;
  int _selectedCityImaging = 0;

  int get _purchasedId =>
      int.tryParse(widget.planBundle['id']?.toString() ?? '0') ?? 0;
  int get _membershipPlanId =>
      int.tryParse(
          widget.planBundle['membership_plan_id']?.toString() ?? '0') ??
      0;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final results = await Future.wait([
        ApiClient.instance.post(ApiEndpoints.getPurchasedMembershipPlanLab,
            body: {'membership_plan_purchased_id': _purchasedId}),
        ApiClient.instance.post(ApiEndpoints.getPurchasedMembershipPlanImaging,
            body: {'membership_plan_purchased_id': _purchasedId}),
        ApiClient.instance
            .get(ApiEndpoints.regionList, paramString: 'country_id=1'),
      ]);
      if (!mounted) return;
      setState(() {
        if (results[0] is List) {
          _labTests = (results[0] as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
        }
        if (results[1] is List) {
          _imagingTests = (results[1] as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
        }
        if (results[2] is List) {
          _regions = (results[2] as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
        }
      });
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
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

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final b = widget.planBundle;
    final pendingAppts = int.tryParse(
            b['no_of_appointments_pending']?.toString() ?? '0') ??
        0;
    final anyLabUsed = _labTests.any((t) =>
        (int.tryParse(t['available_count']?.toString() ?? '0') ?? 0) ==
        (int.tryParse(t['used_count']?.toString() ?? '0') ?? 0));
    final anyImagingUsed = _imagingTests.any((t) =>
        (int.tryParse(t['available_count']?.toString() ?? '0') ?? 0) ==
        (int.tryParse(t['used_count']?.toString() ?? '0') ?? 0));

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          const EvmPlusRedWatermark(),
          Column(
            children: [
              EvmAppHeader(
                title: s.get('lblPurchasedPlanDetails'),
                onBack: () => Navigator.of(context).pop(),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(14),
                  children: [
                    EvmCard(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'UID : ${b['uid'] ?? b['id'] ?? ''}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.lblBlue,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  'Order ID : ${b['order_id'] ?? ''}',
                                  textAlign: TextAlign.end,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.lblBlue,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Plan Name : ${b['title'] ?? ''}',
                            style: const TextStyle(
                              fontFamily: 'Montserrat',
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Amount : ${s.get('lblETB')} ${DateTimeUtils.formatAmount(b['amount'] ?? 0)}',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.lblBlue,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Date of purchase : ${b['date'] ?? ''}',
                            style: const TextStyle(
                                fontSize: 12, color: AppColors.greyDark),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Date of expiry : ${b['expiry'] ?? ''}',
                            style: const TextStyle(
                                fontSize: 12, color: AppColors.greyDark),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    EvmCard(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          RichText(
                            text: TextSpan(
                              children: [
                                TextSpan(
                                  text:
                                      '${s.get('lblTotalAvailableInstantConsultation')} : ',
                                  style: const TextStyle(
                                    fontFamily: 'Montserrat',
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.red,
                                  ),
                                ),
                                TextSpan(
                                  text: '$pendingAppts',
                                  style: const TextStyle(
                                    fontFamily: 'Montserrat',
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.lblBlue,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (pendingAppts > 0) ...[
                            const SizedBox(height: 10),
                            EvmGradientButton(
                              text: s.get('lblBookInstantConsultation'),
                              uppercase: true,
                              onPressed: () {
                                widget.onNavigateDestination(
                                  'InstantConsultation',
                                  args: {
                                    'purchasedPlanLabId': _purchasedId,
                                    'membership_plan_id': _membershipPlanId,
                                    'amount': 0,
                                  },
                                );
                              },
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (_loading) ...[
                      const SizedBox(height: 12),
                      EvmShimmerList(
                        count: 3,
                        height: MediaQuery.sizeOf(context).width < 360
                            ? 84
                            : 96,
                      ),
                    ],
                    if (!_loading && _labTests.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _buildTestSection(
                        title: s.get('lblLabTestIncluded'),
                        items: _labTests,
                        isImaging: false,
                        anyUsed: anyLabUsed,
                        usedMessage: s.get('lblLabTestsAreAlreadyUsed'),
                        selected: _selectedLab,
                        regionId: _selectedRegionLab,
                        cityId: _selectedCityLab,
                        cities: _labCities,
                        onRegion: (r) {
                          setState(() {
                            _selectedRegionLab = r;
                            _selectedCityLab = 0;
                            _labCities = [];
                          });
                          if (r != 0) _loadCities(r, isImaging: false);
                        },
                        onCity: (c) => setState(() => _selectedCityLab = c),
                      ),
                    ],
                    if (_imagingTests.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _buildTestSection(
                        title: s.get('lblImagingScansIncluded'),
                        items: _imagingTests,
                        isImaging: true,
                        anyUsed: anyImagingUsed,
                        usedMessage: s.get('lblImageScansAreAlreadyUsed'),
                        selected: _selectedImaging,
                        regionId: _selectedRegionImaging,
                        cityId: _selectedCityImaging,
                        cities: _imagingCities,
                        onRegion: (r) {
                          setState(() {
                            _selectedRegionImaging = r;
                            _selectedCityImaging = 0;
                            _imagingCities = [];
                          });
                          if (r != 0) _loadCities(r, isImaging: true);
                        },
                        onCity: (c) =>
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

  Widget _buildTestSection({
    required String title,
    required List<Map<String, dynamic>> items,
    required bool isImaging,
    required bool anyUsed,
    required String usedMessage,
    required Map<int, String> selected,
    required int regionId,
    required int cityId,
    required List<Map<String, dynamic>> cities,
    required ValueChanged<int> onRegion,
    required ValueChanged<int> onCity,
  }) {
    final s = AppStrings.of(context);
    return EvmCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (selected.isNotEmpty) ...[
            Text(
              s.get('lblSelectRegion'),
              style: const TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: AppColors.red,
              ),
            ),
            const SizedBox(height: 4),
            DropdownButtonFormField<int>(
              value: _regions.any((r) =>
                      int.tryParse(r['id']?.toString() ?? '0') == regionId)
                  ? regionId
                  : 0,
              isExpanded: true,
              decoration: evmRoundedInputDecoration(),
              items: [
                DropdownMenuItem(
                    value: 0, child: Text(s.get('lblSelectRegion'))),
                ..._regions.map((r) => DropdownMenuItem(
                      value: int.tryParse(r['id']?.toString() ?? '0') ?? 0,
                      child: Text(r['name']?.toString() ?? ''),
                    )),
              ],
              onChanged: (v) => onRegion(v ?? 0),
            ),
            const SizedBox(height: 8),
            Text(
              s.get('lblSelectCity'),
              style: const TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: AppColors.red,
              ),
            ),
            const SizedBox(height: 4),
            DropdownButtonFormField<int>(
              value: cities.any(
                      (c) => int.tryParse(c['id']?.toString() ?? '0') == cityId)
                  ? cityId
                  : 0,
              isExpanded: true,
              decoration: evmRoundedInputDecoration(),
              items: [
                DropdownMenuItem(value: 0, child: Text(s.get('lblSelectCity'))),
                ...cities.map((c) => DropdownMenuItem(
                      value: int.tryParse(c['id']?.toString() ?? '0') ?? 0,
                      child: Text(c['name']?.toString() ?? ''),
                    )),
              ],
              onChanged: (v) => onCity(v ?? 0),
            ),
            const SizedBox(height: 12),
          ],
          Text(
            title,
            style: const TextStyle(
              fontFamily: 'Montserrat',
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 8),
          ...items.map((t) {
            final id = int.tryParse(t[isImaging
                        ? 'imaging_test_category_id'
                        : 'lab_test_category_id']
                    ?.toString() ??
                '0') ??
                0;
            final name = (t[isImaging
                        ? 'imaging_test_category_name'
                        : 'lab_test_category_name'] ??
                    '')
                .toString();
            final avail =
                int.tryParse(t['available_count']?.toString() ?? '0') ?? 0;
            final used = int.tryParse(t['used_count']?.toString() ?? '0') ?? 0;
            final isExhausted = avail == used;

            return EvmCard(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: InkWell(
                onTap: isExhausted
                    ? null
                    : () {
                        setState(() {
                          if (selected.containsKey(id)) {
                            selected.remove(id);
                          } else {
                            selected[id] = name;
                          }
                        });
                      },
                child: Row(
                  children: [
                    if (isExhausted)
                      const Padding(
                        padding: EdgeInsets.all(6),
                        child: Icon(Icons.check_circle,
                            color: AppColors.lightBlue, size: 22),
                      )
                    else
                      Checkbox(
                        value: selected.containsKey(id),
                        activeColor: AppColors.darkBlue,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.compact,
                        onChanged: (v) {
                          setState(() {
                            if (v == true) {
                              selected[id] = name;
                            } else {
                              selected.remove(id);
                            }
                          });
                        },
                      ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        name,
                        style: const TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.lblBlue,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
          if (anyUsed)
            Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 4),
              child: Row(
                children: [
                  const Icon(Icons.check_circle,
                      size: 16, color: AppColors.lightBlue),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      usedMessage,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.greyDark,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (selected.isNotEmpty) ...[
            const SizedBox(height: 10),
            EvmGradientButton(
              text: s.get('lblBookAppointment'),
              uppercase: true,
              onPressed: () async {
                if (selected.isEmpty) {
                  showToast(context, s.get('lblSelectAtLeastOneTestCategory'));
                  return;
                }
                if (cityId == 0) {
                  showToast(context, s.get('lblPleaseSelectCity'));
                  return;
                }
                final prefix = isImaging ? 'imaging' : 'laboratory';
                await AppPreferences.instance
                    .setInt('${prefix}_filter_selected_city_id', cityId);
                await AppPreferences.instance
                    .setInt('${prefix}_filter_selected_region_id', regionId);
                widget.onNavigateDestination(
                  isImaging ? 'ImagingList' : 'LaboratoryList',
                  args: {
                    'selectedKeysList': selected.keys.toList(),
                    'selectedValuesList': selected.values.toList(),
                    'isFromPurchasedPlan': true,
                    'purchasedPlanLabId': _purchasedId,
                    'membership_plan_id': _membershipPlanId,
                  },
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}
