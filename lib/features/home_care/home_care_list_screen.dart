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
  bool _loadingMore = false;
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

    final railItems = <String>[
      s.get('lblCity'),
      s.get('lblSpeciality'),
    ];
    int activeRailIdx = 0;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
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

          final Widget rightPane = activeRailIdx == 0
              ? Padding(
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    children: [
                      TextField(
                        controller: citySearchCtrl,
                        decoration: evmRoundedInputDecoration(
                          hint: s.get('lblSelectCity'),
                          prefixIcon: const Icon(Icons.search, size: 18),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 8),
                        ),
                        onChanged: (_) => setS(() {}),
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: GridView.builder(
                          padding: EdgeInsets.zero,
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            mainAxisSpacing: 8,
                            crossAxisSpacing: 8,
                            childAspectRatio: 2.8,
                          ),
                          itemCount: filteredCities.length,
                          itemBuilder: (_, idx) {
                            final c = filteredCities[idx];
                            final cid =
                                int.tryParse(c['id']?.toString() ?? '0') ?? 0;
                            final selected = selCity == cid;
                            return InkWell(
                              onTap: () => setS(() => selCity = cid),
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                alignment: Alignment.center,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 6),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? AppColors.blue.withValues(alpha: 0.12)
                                      : AppColors.white,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: selected
                                        ? AppColors.blue
                                        : AppColors.cardStroke,
                                    width: selected ? 1.5 : 1,
                                  ),
                                ),
                                child: Text(
                                  c['name']?.toString() ?? '',
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: selected
                                        ? FontWeight.bold
                                        : FontWeight.w500,
                                    color: selected
                                        ? AppColors.blue
                                        : AppColors.black,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(8),
                  itemCount: _specialities.length,
                  itemBuilder: (_, idx) {
                    final sp = _specialities[idx];
                    final sid = int.tryParse(sp['id']?.toString() ?? '0') ?? 0;
                    final selected = selSpec == sid;
                    return InkWell(
                      onTap: () => setS(() => selSpec = sid),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 10),
                        decoration: BoxDecoration(
                          color: selected
                              ? AppColors.blue.withValues(alpha: 0.12)
                              : AppColors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: selected
                                ? AppColors.blue
                                : AppColors.cardStroke,
                          ),
                        ),
                        child: Text(
                          (sp['display_name'] ?? sp['name'])?.toString() ?? '',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight:
                                selected ? FontWeight.bold : FontWeight.w500,
                            color: selected ? AppColors.blue : AppColors.black,
                          ),
                        ),
                      ),
                    );
                  },
                );

          return SizedBox(
            height: MediaQuery.of(context).size.height * 0.72,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 8, 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        s.get('lblFilterHomeCare'),
                        style: const TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: AppColors.blue,
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: AppColors.cardStroke),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        flex: 3,
                        child: Container(
                          color: const Color(0xFFF6F7FA),
                          child: ListView.builder(
                            itemCount: railItems.length,
                            itemBuilder: (_, i) {
                              final selected = activeRailIdx == i;
                              return InkWell(
                                onTap: () => setS(() => activeRailIdx = i),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 14),
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? AppColors.white
                                        : Colors.transparent,
                                    border: Border(
                                      left: BorderSide(
                                        color: selected
                                            ? AppColors.blue
                                            : Colors.transparent,
                                        width: 3,
                                      ),
                                    ),
                                  ),
                                  child: Text(
                                    railItems[i],
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: selected
                                          ? FontWeight.bold
                                          : FontWeight.w500,
                                      color: selected
                                          ? AppColors.blue
                                          : AppColors.black,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      const VerticalDivider(
                          width: 1, color: AppColors.cardStroke),
                      Expanded(flex: 7, child: rightPane),
                    ],
                  ),
                ),
                const Divider(height: 1, color: AppColors.cardStroke),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(40),
                              side: const BorderSide(color: AppColors.blue),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: () async {
                              await AppPreferences.instance.remove(_prefKey);
                              if (mounted) setState(() => _selectedSpecId = 0);
                              if (ctx.mounted) Navigator.of(ctx).pop();
                              _loadHomeCare(isFirstLoad: true);
                            },
                            child: Text(
                              s.get('lblClearFilter'),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                color: AppColors.blue,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: EvmGradientButton(
                            text: s.get('lblApplyFilter'),
                            height: 40,
                            onPressed: () async {
                              await AppPreferences.instance
                                  .setJsonMap(_prefKey, {
                                'country_id': 1,
                                'city_id': selCity,
                                'speciality_id': selSpec,
                                'Gender': 0,
                                'date': DateTimeUtils.currentEatDateMDY(),
                                if (_searchCtrl.text.trim().isNotEmpty)
                                  'doctorName': _searchCtrl.text.trim(),
                              });
                              if (mounted) {
                                setState(() => _selectedSpecId = selSpec);
                              }
                              if (ctx.mounted) Navigator.of(ctx).pop();
                              _loadHomeCare(isFirstLoad: true);
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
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
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: Row(
              children: [
                InkWell(
                  onTap: _openFilterBottomSheet,
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.cardStroke),
                    ),
                    child: const Icon(
                      Icons.filter_alt_outlined,
                      size: 20,
                      color: AppColors.blue,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 5,
                  child: SizedBox(
                    height: 42,
                    child: TextField(
                      controller: _searchCtrl,
                      textAlignVertical: TextAlignVertical.center,
                      style: TextStyle(
                        fontSize:
                            MediaQuery.sizeOf(context).width < 360 ? 11.5 : 12.5,
                      ),
                      decoration: InputDecoration(
                        hintText: s.get('lblSearchByName'),
                        hintStyle: TextStyle(
                          fontSize: MediaQuery.sizeOf(context).width < 360
                              ? 11
                              : 12,
                        ),
                        constraints: const BoxConstraints.tightFor(height: 42),
                        fillColor: Colors.white,
                        filled: true,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 0),
                        prefixIcon: InkWell(
                          onTap: () async {
                            final map =
                                AppPreferences.instance.getJsonMap(_prefKey) ??
                                    {};
                            map['doctorName'] = _searchCtrl.text.trim();
                            await AppPreferences.instance
                                .setJsonMap(_prefKey, map);
                            _loadHomeCare(isFirstLoad: true);
                          },
                          child: const Icon(Icons.search,
                              size: 18, color: AppColors.blue),
                        ),
                        prefixIconConstraints:
                            const BoxConstraints(minWidth: 32, minHeight: 32),
                        suffixIcon: InkWell(
                          onTap: () async {
                            final map =
                                AppPreferences.instance.getJsonMap(_prefKey) ??
                                    {};
                            map['doctorName'] = _searchCtrl.text.trim();
                            await AppPreferences.instance
                                .setJsonMap(_prefKey, map);
                            _loadHomeCare(isFirstLoad: true);
                          },
                          child: const Icon(Icons.chevron_right,
                              size: 18, color: AppColors.greyDark),
                        ),
                        suffixIconConstraints:
                            const BoxConstraints(minWidth: 28, minHeight: 32),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide:
                              const BorderSide(color: AppColors.cardStroke),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide:
                              const BorderSide(color: AppColors.cardStroke),
                        ),
                      ),
                      onSubmitted: (_) async {
                        final map =
                            AppPreferences.instance.getJsonMap(_prefKey) ?? {};
                        map['doctorName'] = _searchCtrl.text.trim();
                        await AppPreferences.instance.setJsonMap(_prefKey, map);
                        _loadHomeCare(isFirstLoad: true);
                      },
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 5,
                  child: SizedBox(
                    height: 42,
                    child: DropdownButtonFormField<int>(
                      value: _specialities.any((sp) =>
                              int.tryParse(sp['id']?.toString() ?? '0') ==
                              _selectedSpecId)
                          ? _selectedSpecId
                          : 0,
                      isExpanded: true,
                      style: TextStyle(
                        fontSize:
                            MediaQuery.sizeOf(context).width < 360 ? 11 : 12,
                        color: AppColors.black,
                      ),
                      decoration: InputDecoration(
                        constraints: const BoxConstraints.tightFor(height: 42),
                        fillColor: Colors.white,
                        filled: true,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 0),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide:
                              const BorderSide(color: AppColors.cardStroke),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide:
                              const BorderSide(color: AppColors.cardStroke),
                        ),
                      ),
                      items: [
                        DropdownMenuItem(
                          value: 0,
                          child: Text(
                            s.get('lblSelectSpeciality'),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        ..._specialities.map((sp) => DropdownMenuItem(
                              value:
                                  int.tryParse(sp['id']?.toString() ?? '0') ??
                                      0,
                              child: Text(
                                (sp['display_name'] ?? sp['name'])
                                        ?.toString() ??
                                    '',
                                overflow: TextOverflow.ellipsis,
                              ),
                            )),
                      ],
                      onChanged: (v) async {
                        final next = v ?? 0;
                        if (next == 0 && _selectedSpecId == 0) return;
                        _selectedSpecId = next;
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
                  ),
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
                            Center(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 24),
                                child: Column(
                                  children: [
                                    Text(
                                      AppPreferences.instance
                                                  .getJsonMap(_prefKey) !=
                                              null
                                          ? s.get('lblNoHomecareRegistered')
                                          : s.get('lblNoDataFound'),
                                      textAlign: TextAlign.center,
                                    ),
                                    const SizedBox(height: 12),
                                    ElevatedButton(
                                      onPressed: () async {
                                        _searchCtrl.clear();
                                        setState(() => _selectedSpecId = 0);
                                        await AppPreferences.instance
                                            .remove(_prefKey);
                                        _loadHomeCare(isFirstLoad: true);
                                      },
                                      child: Text(s.get('lblResetFilter')),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        )
                      : EvmInfiniteScrollListener(
                          hasMore: _hasMore,
                          isLoading: _loadingMore,
                          onLoadMore: () => _loadHomeCare(isFirstLoad: false),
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

                            final rawSpecs = item['institute_specialities'];
                            final specNames = rawSpecs is List
                                ? rawSpecs
                                    .map((e) => (e is Map
                                            ? (e['display_name'] ?? e['name'])
                                            : e)
                                        ?.toString() ??
                                        '')
                                    .where((t) => t.isNotEmpty)
                                    .join(', ')
                                : (rawSpecs?.toString() ?? '');

                            return EvmCard(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: EdgeInsets.zero,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(13),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Stack(
                                      children: [
                                        AspectRatio(
                                          aspectRatio: 1.66,
                                          child: AuthNetworkImage(
                                            endpoint:
                                                ApiEndpoints.homeCareProfilePic,
                                            queryParams: {
                                              'userId': id,
                                              'docType': 'InstitutePic',
                                            },
                                            placeholderAsset:
                                                'assets/images/homecare_default_profile_image.png',
                                            width: double.infinity,
                                            height: double.infinity,
                                          ),
                                        ),
                                        Positioned(
                                          top: 10,
                                          right: 10,
                                          child: VerifiedProfileBadge(
                                            text: s.get('lblProfileVerified'),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const Divider(
                                        height: 1,
                                        thickness: 1,
                                        color: AppColors.cardStroke),
                                    Padding(
                                      padding: const EdgeInsets.all(14),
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
                                              fontSize: 16,
                                              color: AppColors.blue,
                                            ),
                                          ),
                                          if ((item['institute_subtype_name']
                                                          ?.toString() ??
                                                      '')
                                                  .isNotEmpty &&
                                              item['institute_subtype_name']
                                                      .toString() !=
                                                  'null')
                                            Padding(
                                              padding:
                                                  const EdgeInsets.only(top: 2),
                                              child: Text(
                                                item['institute_subtype_name']
                                                    .toString(),
                                                style: const TextStyle(
                                                    fontSize: 12,
                                                    color: AppColors.lightBlue),
                                              ),
                                            ),
                                          if (specNames.isNotEmpty &&
                                              specNames != 'null')
                                            Padding(
                                              padding:
                                                  const EdgeInsets.only(top: 2),
                                              child: Text(
                                                specNames,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  color: AppColors.blue,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ),
                                          const SizedBox(height: 10),
                                          IntrinsicHeight(
                                            child: Row(
                                              children: [
                                                Expanded(
                                                  child: Column(
                                                    children: [
                                                      Text(
                                                        '${item['linked_providers_count'] ?? 0}',
                                                        style: const TextStyle(
                                                          fontFamily:
                                                              'Montserrat',
                                                          fontSize: 16,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          color: AppColors
                                                              .lightBlue,
                                                        ),
                                                      ),
                                                      const SizedBox(height: 2),
                                                      Text(
                                                        s.get(
                                                            'lblMedicalProfessionals'),
                                                        textAlign:
                                                            TextAlign.center,
                                                        style: const TextStyle(
                                                          fontSize: 11,
                                                          color: AppColors
                                                              .greyDark,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                const VerticalDivider(
                                                  width: 1,
                                                  thickness: 1,
                                                  color: AppColors.cardStroke,
                                                ),
                                                Expanded(
                                                  child: Column(
                                                    children: [
                                                      Text(
                                                        '${item['completed_home_visits_count'] ?? 0}',
                                                        style: const TextStyle(
                                                          fontFamily:
                                                              'Montserrat',
                                                          fontSize: 16,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          color: AppColors
                                                              .lightBlue,
                                                        ),
                                                      ),
                                                      const SizedBox(height: 2),
                                                      Text(
                                                        s.get(
                                                            'lblCompletedVisits'),
                                                        textAlign:
                                                            TextAlign.center,
                                                        style: const TextStyle(
                                                          fontSize: 11,
                                                          color: AppColors
                                                              .greyDark,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(height: 10),
                                          Row(
                                            children: [
                                              const CircleIconBadge(
                                                icon: Icons.location_on,
                                                size: 22,
                                                iconSize: 13,
                                              ),
                                              const SizedBox(width: 6),
                                              Expanded(
                                                child: Text(
                                                  addr.isEmpty ? '-' : addr,
                                                  style: const TextStyle(
                                                    fontSize: 11.5,
                                                    color: AppColors.greyDark,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 12),
                                          Row(
                                            children: [
                                              Expanded(
                                                flex: 85,
                                                child: EvmGradientButton(
                                                  text: s.get('lblViewDetails'),
                                                  height: 40,
                                                  onPressed: () {
                                                    Navigator.of(context).push(
                                                      MaterialPageRoute(
                                                        builder: (_) =>
                                                            HomeCareDetailsScreen(
                                                          detailsBundle: {
                                                            'type': 7,
                                                            'id': id,
                                                            'country_id': item[
                                                                    'country_id'] ??
                                                                1,
                                                            'completed_home_visits_count':
                                                                item[
                                                                    'completed_home_visits_count'],
                                                            'patients_treated_count':
                                                                item[
                                                                    'patients_treated_count'],
                                                            'name': item[
                                                                'institute_name'],
                                                            'mobile':
                                                                item['mobile'],
                                                            'email':
                                                                item['email'],
                                                            'speciality': item[
                                                                'institute_specialities'],
                                                            'institute_subtype_name':
                                                                item[
                                                                    'institute_subtype_name'],
                                                            'address':
                                                                addr.isEmpty
                                                                    ? '-'
                                                                    : addr,
                                                          },
                                                          onNavigateDestination:
                                                              widget
                                                                  .onNavigateDestination,
                                                        ),
                                                      ),
                                                    );
                                                  },
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                flex: 15,
                                                child: InkWell(
                                                  onTap: () => _dialPhone(
                                                    item['mobile']
                                                            ?.toString() ??
                                                        '',
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                  child: Container(
                                                    height: 40,
                                                    decoration: BoxDecoration(
                                                      color: Colors.white,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              8),
                                                      border: Border.all(
                                                          color: AppColors
                                                              .cardStroke),
                                                    ),
                                                    child: const Icon(
                                                      Icons.call,
                                                      color: AppColors.green,
                                                      size: 20,
                                                    ),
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
