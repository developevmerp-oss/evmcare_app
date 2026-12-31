import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/app_preferences.dart';
import '../../core/utils/date_time_utils.dart';
import '../../core/widgets/circular_loader.dart';
import '../../core/widgets/common_widgets.dart';
import 'pharmacy_filter_screen.dart';

/// Exact port of Android `Fragment_Pharmacy_Find.java`.
class PharmacyFindScreen extends StatefulWidget {
  final VoidCallback onMenuPressed;
  const PharmacyFindScreen({super.key, required this.onMenuPressed});

  @override
  State<PharmacyFindScreen> createState() => _PharmacyFindScreenState();
}

class _PharmacyFindScreenState extends State<PharmacyFindScreen> {
  final List<Map<String, dynamic>> _items = [];
  int _selectedRadius = 0;
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = false;
  int _currentPage = 1;

  @override
  void initState() {
    super.initState();
    final saved = AppPreferences.instance.getJsonMap('pharmacy_data');
    _selectedRadius =
        int.tryParse(saved?['pharmacy_selected_radius']?.toString() ?? '0') ??
            0;
    _loadPharmacies(isFirstLoad: true);
  }

  Future<void> _loadPharmacies({required bool isFirstLoad}) async {
    if (!isFirstLoad && (_loadingMore || !_hasMore || _loading)) return;
    if (isFirstLoad) {
      setState(() {
        _loading = true;
        _loadingMore = false;
        _currentPage = 1;
        _items.clear();
      });
    } else {
      setState(() {
        _loadingMore = true;
        _currentPage++;
      });
    }

    final saved = AppPreferences.instance.getJsonMap('pharmacy_data');
    final now = DateTimeUtils.currentEatNow();
    final currentDate = '${now.month}/${now.day}/${now.year}';
    final savedDate = saved?['date']?.toString() ?? '';
    final effectiveDate = savedDate.isEmpty ? currentDate : savedDate;
    final startTime = (effectiveDate == currentDate)
        ? DateTimeUtils.currentSlotIndex()
        : 0;

    final body = <String, dynamic>{
      'status': 1,
      'approved': 1,
      'country_id': 1,
      'page_no': _currentPage,
      'start_time': startTime,
      'filter_slot_date': effectiveDate,
    };

    if (saved != null) {
      final storeName = saved['store_name']?.toString() ?? '';
      if (storeName.isNotEmpty) body['store_name'] = storeName;
      final regId = int.tryParse(saved['region_id']?.toString() ?? '0') ?? 0;
      if (regId != 0) body['region_id'] = regId;
      final cityId = int.tryParse(saved['city_id']?.toString() ?? '0') ?? 0;
      if (cityId != 0) body['city_id'] = cityId;
      final lat = saved['latitude']?.toString() ?? '';
      final lng = saved['longitude']?.toString() ?? '';
      if (lat.isNotEmpty) {
        body['attribute_11_value'] = lat;
        body['attribute_12_value'] = lng;
      }
      final sigRadius = int.tryParse(saved['radius']?.toString() ?? '0') ?? 0;
      if (sigRadius != 0) body['signature_status'] = sigRadius;
      if (_selectedRadius != 0) body['radius'] = _selectedRadius;
    } else if (_selectedRadius != 0) {
      body['radius'] = _selectedRadius;
    }

    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.pharmacyList,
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
        _loadingMore = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  Future<void> _markPreferred(int pharmacyId) async {
    final s = AppStrings.of(context);
    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.pharmacySave,
        body: {'pharmacy_id': pharmacyId, 'sequence': 1},
      );
      if (!mounted) return;
      LoadingDialog.hide(context);
      if (res is Map && res.containsKey('msg')) {
        showToast(context, res['msg'].toString());
      }
      _loadPharmacies(isFirstLoad: true);
    } catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.toString());
    }
  }

  Future<void> _deletePreferred(int pharmacyId) async {
    final s = AppStrings.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(s.get('lblWantToDeletePharmacy')),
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
      final res = await ApiClient.instance.post(
        ApiEndpoints.pharmacyDelete,
        body: {'pharmacy_id': pharmacyId},
      );
      if (!mounted) return;
      LoadingDialog.hide(context);
      if (res is Map && res.containsKey('obj')) {
        showToast(context, res['obj'].toString());
      }
      _loadPharmacies(isFirstLoad: true);
    } catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.toString());
    }
  }

  Future<void> _openMap(String geoLocation) async {
    if (geoLocation.isEmpty || geoLocation == 'null') return;
    final parts = geoLocation.split(',');
    if (parts.length == 2) {
      final lat = double.tryParse(parts[0].trim());
      final lng = double.tryParse(parts[1].trim());
      if (lat != null && lng != null) {
        await launchUrl(
          Uri.parse('http://maps.google.com/maps?q=loc:$lat,$lng'),
          mode: LaunchMode.externalApplication,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          EvmAppHeader(
            title: s.get('lblSearchPharmacy'),
            onMenu: widget.onMenuPressed,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: Row(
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
                                    value: 0, child: Text('Select Radius')),
                                DropdownMenuItem(value: 1, child: Text('1 Km')),
                                DropdownMenuItem(value: 2, child: Text('2 Km')),
                                DropdownMenuItem(value: 3, child: Text('3 Km')),
                                DropdownMenuItem(value: 4, child: Text('4 Km')),
                                DropdownMenuItem(value: 5, child: Text('5 Km')),
                              ],
                              onChanged: (v) async {
                                _selectedRadius = v ?? 0;
                                final saved = AppPreferences.instance
                                        .getJsonMap('pharmacy_data') ??
                                    {};
                                saved['pharmacy_selected_radius'] =
                                    _selectedRadius;
                                await AppPreferences.instance
                                    .setJsonMap('pharmacy_data', saved);
                                _loadPharmacies(isFirstLoad: true);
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
                    onTap: () async {
                      final changed = await Navigator.of(context).push<bool>(
                        MaterialPageRoute(
                          builder: (_) => const PharmacyFilterScreen(),
                        ),
                      );
                      if (changed == true) {
                        final saved = AppPreferences.instance
                            .getJsonMap('pharmacy_data');
                        setState(() {
                          _selectedRadius = int.tryParse(
                                  saved?['pharmacy_selected_radius']
                                          ?.toString() ??
                                      '0') ??
                              0;
                        });
                        _loadPharmacies(isFirstLoad: true);
                      }
                    },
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
                          Icons.filter_alt_outlined,
                          size: 20,
                          color: AppColors.blue,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                setState(() => _selectedRadius = 0);
                await AppPreferences.instance.remove('pharmacy_data');
                await _loadPharmacies(isFirstLoad: true);
              },
              child: _loading
                  ? const EvmShimmerList(count: 6, height: 140)
                  : _items.isEmpty
                      ? ListView(
                          children: [
                            const SizedBox(height: 100),
                            Center(
                              child: Column(
                                children: [
                                  Text(s.get('lblRecordNotFound')),
                                  const SizedBox(height: 10),
                                  ElevatedButton(
                                    onPressed: () async {
                                      setState(() => _selectedRadius = 0);
                                      await AppPreferences.instance
                                          .remove('pharmacy_data');
                                      _loadPharmacies(isFirstLoad: true);
                                    },
                                    child: Text(s.get('lblResetFilter')),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        )
                      : EvmInfiniteScrollListener(
                          hasMore: _hasMore,
                          isLoading: _loadingMore,
                          onLoadMore: () => _loadPharmacies(isFirstLoad: false),
                          child: ListView.builder(
                            padding: const EdgeInsets.all(12),
                            itemCount: _items.length + (_loadingMore ? 1 : 0),
                            itemBuilder: (_, i) {
                              if (i == _items.length) {
                                return const EvmLoadMoreShimmer();
                              }

                            final item = _items[i];
                            final id =
                                int.tryParse(item['id']?.toString() ?? '0') ??
                                    0;
                            final isPreferred =
                                item['pharmacyPreference1'] == true;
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
                            final geo = item['geoLocation']?.toString() ?? '';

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
                                      ClipRRect(
                                        borderRadius:
                                            BorderRadius.circular(12),
                                        child: AuthNetworkImage(
                                          endpoint: ApiEndpoints.pharmacyProfile,
                                          queryParams: {
                                            'userId': id,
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
                                            Text(
                                              (item['public_contact_no']
                                                              ?.toString() ??
                                                          '')
                                                      .isNotEmpty &&
                                                  item['public_contact_no']
                                                          .toString() !=
                                                      'null'
                                                  ? 'M : ${item['public_contact_no']}'
                                                  : 'M : -',
                                              style: const TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w600,
                                                color: AppColors.lightBlue,
                                              ),
                                            ),
                                            const SizedBox(height: 6),
                                            InkWell(
                                              onTap: () => _openMap(geo),
                                              child: Row(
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
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        color: geo.isNotEmpty &&
                                                                geo != 'null'
                                                            ? AppColors
                                                                .lightBlue
                                                            : AppColors
                                                                .greyDark,
                                                      ),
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
                                  const SizedBox(height: 12),
                                  if (isPreferred) ...[
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        const Icon(Icons.check_circle,
                                            color: AppColors.green, size: 18),
                                        const SizedBox(width: 6),
                                        Text(
                                          s.get('lblSelectedPreferredPharmacy'),
                                          style: const TextStyle(
                                            color: AppColors.green,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    SizedBox(
                                      height: 40,
                                      child: ElevatedButton.icon(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppColors.red,
                                          foregroundColor: Colors.white,
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                        ),
                                        icon: const Icon(Icons.delete,
                                            size: 18, color: Colors.white),
                                        label: Text(
                                          s.get('lblDeletePreference'),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        onPressed: () => _deletePreferred(id),
                                      ),
                                    ),
                                  ] else
                                    EvmGradientButton(
                                      text: s.get('lblMarkAsPreferredPharmacy')
                                          .toUpperCase(),
                                      height: 40,
                                      onPressed: () => _markPreferred(id),
                                    ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
            ),
          ),
        ],
      ),
    );
  }
}
