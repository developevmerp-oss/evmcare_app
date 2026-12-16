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
import 'home_care_details_screen.dart';

/// Exact port of Android `Fragment_Home_Care.java` (`institute_type_id = 7`).
class HomeCareListScreen extends StatefulWidget {
  final VoidCallback onMenuPressed;
  final void Function(String destination, {Map<String, dynamic>? args})
      onNavigateDestination;

  const HomeCareListScreen({
    super.key,
    required this.onMenuPressed,
    required this.onNavigateDestination,
  });

  @override
  State<HomeCareListScreen> createState() => _HomeCareListScreenState();
}

class _HomeCareListScreenState extends State<HomeCareListScreen> {
  static const String _prefKey = 'homeCare_data';
  final _searchCtrl = TextEditingController();
  final List<Map<String, dynamic>> _items = [];
  List<Map<String, dynamic>> _specialities = [];
  int _selectedSpecId = 0;
  bool _loading = true;
  bool _hasMore = false;
  int _currentPage = 1;

  @override
  void initState() {
    super.initState();
    AppPreferences.instance.remove(_prefKey);
    _loadSpecialities();
    _loadHomeCare(isFirstLoad: true);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSpecialities() async {
    try {
      final res = await ApiClient.instance
          .post(ApiEndpoints.instituteSpecialityList, body: {});
      if (!mounted) return;
      if (res is Map && res['obj'] is List) {
        setState(() {
          _specialities = (res['obj'] as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
        });
      }
    } catch (_) {}
  }

  Future<void> _loadHomeCare({required bool isFirstLoad}) async {
    if (isFirstLoad) {
      setState(() {
        _loading = true;
        _currentPage = 1;
        _items.clear();
      });
    }
    await AppPreferences.instance.setString('is_first_homecare_open', 'false');
    final saved = AppPreferences.instance.getJsonMap(_prefKey);

    final body = <String, dynamic>{
      'institute_type_id': 7,
      'approved': 1,
      'status': 1,
      'page_no': _currentPage,
    };

    if (saved != null) {
      final name = saved['doctorName']?.toString() ?? '';
      if (name.isNotEmpty) body['institute_name'] = name;
      final specId =
          int.tryParse(saved['speciality_id']?.toString() ?? '0') ?? 0;
      if (specId != 0) body['institute_speciality_id'] = specId;
      final cid = int.tryParse(saved['country_id']?.toString() ?? '0') ?? 0;
      if (cid != 0) body['country_id'] = cid;
      final cityId = int.tryParse(saved['city_id']?.toString() ?? '0') ?? 0;
      if (cityId != 0) body['city_id'] = cityId;
      final g = int.tryParse(saved['Gender']?.toString() ?? '0') ?? 0;
      if (g != 0) body['gender'] = g;
      body['start_time'] = DateTimeUtils.currentSlotIndex();
      body['filter_slot_date'] =
          saved['date']?.toString() ?? DateTimeUtils.currentEatDateMDY();
    }

    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.homeCareList,
        body: body,
      );
      if (!mounted) return;
      final list = (res is Map && res['obj'] is List)
          ? (res['obj'] as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList()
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

  Future<void> _openFilterBottomSheet() async {
    final s = AppStrings.of(context);
    final saved = AppPreferences.instance.getJsonMap(_prefKey) ?? {};
    int selCity = int.tryParse(saved['city_id']?.toString() ?? '0') ?? 0;
    int selSpec =
        int.tryParse(saved['speciality_id']?.toString() ?? '0') ?? 0;
    final citySearchCtrl = TextEditingController();

    LoadingDialog.show(context, s.get('lblPleaseWait'));
    List<Map<String, dynamic>> cities = [];
    try {
      final res = await ApiClient.instance.get(
        ApiEndpoints.countryListByCity,
        paramString: 'country_id=1',
      );
      if (res is List) {
        cities = res.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      }
    } catch (_) {}
    if (!mounted) return;
    LoadingDialog.hide(context);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final filteredCities = citySearchCtrl.text.trim().isEmpty
              ? cities
              : cities
                  .where((c) => (c['name']?.toString() ?? '')
                      .toLowerCase()
                      .contains(citySearchCtrl.text.trim().toLowerCase()))
                  .toList();
          return SizedBox(
            height: MediaQuery.of(context).size.height * 0.72,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(s.get('lblFilters'),
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 10),
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextField(
                            controller: citySearchCtrl,
                            decoration: InputDecoration(
                              hintText: s.get('lblSelectCity'),
                              prefixIcon: const Icon(Icons.search),
                              isDense: true,
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10)),
                            ),
                            onChanged: (_) => setS(() {}),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: filteredCities.map((c) {
                              final cid =
                                  int.tryParse(c['id']?.toString() ?? '0') ?? 0;
                              return ChoiceChip(
                                label: Text(c['name']?.toString() ?? ''),
                                selected: selCity == cid,
                                onSelected: (_) => setS(() => selCity = cid),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 14),
                          Text(s.get('lblSelectSpeciality'),
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600)),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: _specialities.map((sp) {
                              final sid =
                                  int.tryParse(sp['id']?.toString() ?? '0') ??
                                      0;
                              return ChoiceChip(
                                label: Text(
                                    (sp['display_name'] ?? sp['name'])
                                            ?.toString() ??
                                        ''),
                                selected: selSpec == sid,
                                onSelected: (_) => setS(() => selSpec = sid),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () async {
                            await AppPreferences.instance.remove(_prefKey);
                            if (ctx.mounted) Navigator.of(ctx).pop();
                            _loadHomeCare(isFirstLoad: true);
                          },
                          child: Text(s.get('lblClearFilter')),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.darkBlue,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () async {
                            await AppPreferences.instance.setJsonMap(_prefKey, {
                              'country_id': 1,
                              'city_id': selCity,
                              'speciality_id': selSpec,
                              'Gender': 0,
                              'date': DateTimeUtils.currentEatDateMDY(),
                              if (_searchCtrl.text.trim().isNotEmpty)
                                'doctorName': _searchCtrl.text.trim(),
                            });
                            if (ctx.mounted) Navigator.of(ctx).pop();
                            _loadHomeCare(isFirstLoad: true);
                          },
                          child: Text(s.get('lblApplyFilter')),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _dialPhone(String mobile) async {
    var m = mobile.trim();
    if (m.isEmpty || m == 'null') {
      showToast(context, AppStrings.of(context).get('lblMobileNumberNotAvailable'));
      return;
    }
    if (m.startsWith('0')) m = m.substring(1);
    if (!m.startsWith('+251')) m = '+251$m';
    await launchUrl(Uri.parse('tel:$m'));
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          EvmAppHeader(
            title: s.get('lblHomeCares'),
            onMenu: widget.onMenuPressed,
            actions: [
              IconButton(
                icon: const Icon(Icons.tune, color: Colors.white),
                onPressed: _openFilterBottomSheet,
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchCtrl,
                        decoration: InputDecoration(
                          hintText: s.get('lblSearchByName'),
                          isDense: true,
                          fillColor: Colors.white,
                          filled: true,
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                        onSubmitted: (_) async {
                          final map =
                              AppPreferences.instance.getJsonMap(_prefKey) ??
                                  {};
                          map['doctorName'] = _searchCtrl.text.trim();
                          await AppPreferences.instance
                              .setJsonMap(_prefKey, map);
                          _loadHomeCare(isFirstLoad: true);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.darkBlue,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () async {
                        final map =
                            AppPreferences.instance.getJsonMap(_prefKey) ?? {};
                        map['doctorName'] = _searchCtrl.text.trim();
                        await AppPreferences.instance.setJsonMap(_prefKey, map);
                        _loadHomeCare(isFirstLoad: true);
                      },
                      child: const Icon(Icons.search),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<int>(
                  value: _selectedSpecId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    isDense: true,
                    fillColor: Colors.white,
                    filled: true,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  items: [
                    DropdownMenuItem(
                        value: 0, child: Text(s.get('lblSelectSpeciality'))),
                    ..._specialities.map((sp) => DropdownMenuItem(
                          value:
                              int.tryParse(sp['id']?.toString() ?? '0') ?? 0,
                          child: Text((sp['display_name'] ?? sp['name'])
                                  ?.toString() ??
                              ''),
                        )),
                  ],
                  onChanged: (v) async {
                    _selectedSpecId = v ?? 0;
                    final map =
                        AppPreferences.instance.getJsonMap(_prefKey) ?? {};
                    if (_selectedSpecId == 0) {
                      map.remove('speciality_id');
                    } else {
                      map['speciality_id'] = _selectedSpecId;
                    }
                    await AppPreferences.instance.setJsonMap(_prefKey, map);
                    _loadHomeCare(isFirstLoad: true);
                  },
                ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                _searchCtrl.clear();
                _selectedSpecId = 0;
                await AppPreferences.instance.remove(_prefKey);
                await _loadHomeCare(isFirstLoad: true);
              },
              child: _loading
                  ? const EvmShimmerList(count: 6, height: 145)
                  : _items.isEmpty
                      ? ListView(
                          children: [
                            const SizedBox(height: 100),
                            Center(child: Text(s.get('lblRecordNotFound'))),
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
                                  _loadHomeCare(isFirstLoad: false);
                                },
                                child: Text(s.get('lblLoadMore')),
                              );
                            }

                            final item = _items[i];
                            final id =
                                int.tryParse(item['id']?.toString() ?? '0') ??
                                    0;
                            final addr = [
                              item['street'],
                              item['region'],
                              item['city'],
                              item['country'],
                            ]
                                .where((e) =>
                                    e != null &&
                                    e.toString().isNotEmpty &&
                                    e.toString() != 'null')
                                .join(', ');

                            return Card(
                              color: Colors.white,
                              margin: const EdgeInsets.only(bottom: 12),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14)),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        AuthNetworkImage(
                                          endpoint:
                                              ApiEndpoints.homeCareProfilePic,
                                          queryParams: {
                                            'userId': id,
                                            'docType': 'InstitutePic',
                                          },
                                          placeholderAsset:
                                              'assets/images/homecare_default_profile_image.png',
                                          width: 58,
                                          height: 58,
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                item['institute_name']
                                                        ?.toString() ??
                                                    '',
                                                style: const TextStyle(
                                                  fontFamily: 'Montserrat',
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 15,
                                                  color: AppColors.primary,
                                                ),
                                              ),
                                              if ((item['institute_subtype_name']
                                                          ?.toString() ??
                                                      '')
                                                  .isNotEmpty)
                                                Text(
                                                  item['institute_subtype_name']
                                                      .toString(),
                                                  style: const TextStyle(
                                                      fontSize: 12,
                                                      color: AppColors.lightBlue),
                                                ),
                                              Text(
                                                addr.isEmpty ? '-' : addr,
                                                style: const TextStyle(
                                                    fontSize: 11,
                                                    color: AppColors.greyDark),
                                              ),
                                            ],
                                          ),
                                        ),
                                        IconButton(
                                          icon: const Icon(Icons.call,
                                              color: AppColors.green),
                                          onPressed: () => _dialPhone(
                                              item['mobile']?.toString() ?? ''),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          'Home Visits: ${item['completed_home_visits_count'] ?? 0} | Providers: ${item['linked_providers_count'] ?? 0}',
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                        ElevatedButton(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: AppColors.darkBlue,
                                            foregroundColor: Colors.white,
                                          ),
                                          onPressed: () {
                                            Navigator.of(context).push(
                                              MaterialPageRoute(
                                                builder: (_) =>
                                                    HomeCareDetailsScreen(
                                                  detailsBundle: {
                                                    'type': 7,
                                                    'id': id,
                                                    'country_id':
                                                        item['country_id'] ?? 1,
                                                    'completed_home_visits_count':
                                                        item[
                                                            'completed_home_visits_count'],
                                                    'patients_treated_count': item[
                                                        'patients_treated_count'],
                                                    'name': item[
                                                        'institute_name'],
                                                    'mobile': item['mobile'],
                                                    'email': item['email'],
                                                    'speciality': item[
                                                        'institute_specialities'],
                                                    'institute_subtype_name': item[
                                                        'institute_subtype_name'],
                                                    'address': addr.isEmpty
                                                        ? '-'
                                                        : addr,
                                                  },
                                                  onNavigateDestination: widget
                                                      .onNavigateDestination,
                                                ),
                                              ),
                                            );
                                          },
                                          child:
                                              Text(s.get('lblViewDetails')),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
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
