import 'package:flutter/material.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/app_preferences.dart';
import '../../core/utils/date_time_utils.dart';
import '../../core/widgets/circular_loader.dart';
import '../../core/widgets/common_widgets.dart';
import '../booking/book_appointment_screen.dart';
import 'provider_filter_screen.dart';

/// Exact port of `Fragment_Doctor_List` (type 1), `Fragment_Physician_List` (type 2),
/// `Fragment_Nursing_List` (type 3), and `Fragment_Professionals` (type 4).
class ProviderListScreen extends StatefulWidget {
  /// 1 = Doctor, 2 = Physician Assistant, 3 = Nursing Practitioner, 4 = Unified Professionals
  final int providerType;
  final int hospitalListId;
  final int videoOrPersonSelected; // 0 = all/none, 1 = In-Person, 2 = Video
  final VoidCallback? onMenuPressed;
  final VoidCallback? onBack;
  final void Function(String destination, {Map<String, dynamic>? args})
      onNavigateDestination;

  const ProviderListScreen({
    super.key,
    required this.providerType,
    this.hospitalListId = 0,
    this.videoOrPersonSelected = 0,
    this.onMenuPressed,
    this.onBack,
    required this.onNavigateDestination,
  });

  @override
  State<ProviderListScreen> createState() => _ProviderListScreenState();
}

class _ProviderListScreenState extends State<ProviderListScreen> {
  final _searchCtrl = TextEditingController();
  final List<Map<String, dynamic>> _items = [];
  List<Map<String, dynamic>> _specialities = [];
  int _selectedSpecialityId = 0;
  bool _loading = true;
  bool _hasMore = false;
  int _currentPage = 1;
  int _activeRequestId = 0;

  String get _prefKey {
    switch (widget.providerType) {
      case 2:
        return 'physician_data';
      case 3:
        return 'nursing_data';
      case 4:
        return 'professional_data';
      default:
        return 'doctor_data';
    }
  }

  String get _nameKey {
    switch (widget.providerType) {
      case 2:
        return 'physicianName';
      case 3:
        return 'nursingName';
      default:
        return 'doctorName';
    }
  }

  String get _endpoint {
    switch (widget.providerType) {
      case 2:
        return ApiEndpoints.physicianList;
      case 3:
        return ApiEndpoints.nursingList;
      case 4:
        return ApiEndpoints.professionalList;
      default:
        return ApiEndpoints.doctorList;
    }
  }

  @override
  void initState() {
    super.initState();
    _loadSpecialities();
    _loadProviders(isFirstLoad: true);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSpecialities() async {
    try {
      final res = await ApiClient.instance.get(ApiEndpoints.specialityList);
      if (!mounted) return;
      if (res is List) {
        setState(() {
          _specialities =
              res.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        });
      }
    } catch (_) {}
  }

  Future<void> _loadProviders({required bool isFirstLoad}) async {
    final reqId = ++_activeRequestId;
    if (isFirstLoad) {
      setState(() {
        _loading = true;
        _currentPage = 1;
        _items.clear();
      });
    }

    final currentDate = DateTimeUtils.currentEatDateMDY();
    final nowSlot = DateTimeUtils.currentSlotIndex();
    final saved = AppPreferences.instance.getJsonMap(_prefKey);

    final body = <String, dynamic>{
      'status': 1,
      'approved': 1,
      'page_no': _currentPage,
    };

    int selectedProfId = 0;
    if (saved != null) {
      selectedProfId =
          int.tryParse(saved['professional_id']?.toString() ?? '0') ?? 0;
      final savedProfType = saved['professional_type']?.toString() ?? '';
      if (widget.providerType == 4 && savedProfType.isNotEmpty) {
        body['provider_type'] = savedProfType == 'pa'
            ? 2
            : (savedProfType == 'np' ? 3 : 1);
      }
      final name = saved[_nameKey]?.toString() ?? '';
      if (name.isNotEmpty) {
        body['first_name'] = name;
        body['last_name'] = name;
      } else if (selectedProfId != 0) {
        final pf = saved['professional_first_name']?.toString() ?? '';
        final pl = saved['professional_last_name']?.toString() ?? '';
        if (pf.isNotEmpty) body['first_name'] = pf;
        if (pl.isNotEmpty) body['last_name'] = pl;
      }
      final specId =
          int.tryParse(saved['speciality_id']?.toString() ?? '0') ?? 0;
      if (specId != 0) {
        body['speciality_id'] = specId;
      } else if (_selectedSpecialityId != 0) {
        body['speciality_id'] = _selectedSpecialityId;
      }
      final countryId =
          int.tryParse(saved['country_id']?.toString() ?? '0') ?? 0;
      if (countryId != 0) body['country_id'] = countryId;

      final cityId = int.tryParse(saved['city_id']?.toString() ?? '0') ?? 0;
      if (cityId != 0 && cityId != -1) body['city_id'] = cityId;

      final gender = int.tryParse(
              (saved['Gender'] ?? saved['gender'])?.toString() ?? '0') ??
          0;
      if (gender != 0) body['gender'] = gender;

      final lat = saved['latitude']?.toString() ?? '';
      final lng = saved['longitude']?.toString() ?? '';
      if (lat.isNotEmpty) {
        body['attribute_11_value'] = lat;
        body['attribute_12_value'] = lng;
      }
      final radius = int.tryParse(saved['radius']?.toString() ?? '0') ?? 0;
      if (radius != 0) body['signature_status'] = radius;

      final date = saved['date']?.toString() ?? '';
      final effectiveDate =
          (date.isEmpty || date == 'Select Date') ? currentDate : date;
      body['filter_slot_date'] = effectiveDate;
      body['start_time'] =
          (effectiveDate == currentDate) ? nowSlot : 0;
    } else {
      body['filter_slot_date'] = currentDate;
      body['start_time'] = nowSlot;
      if (_selectedSpecialityId != 0) {
        body['speciality_id'] = _selectedSpecialityId;
      }
    }

    if (widget.providerType == 4) {
      if (widget.videoOrPersonSelected != 0) {
        body['filter_video_or_in_person'] = widget.videoOrPersonSelected;
      } else {
        body['filter_video_or_in_person'] = null;
      }
      if (widget.hospitalListId != 0) {
        body['institute_id'] = widget.hospitalListId;
      }
    }

    try {
      final res = await ApiClient.instance.post(_endpoint, body: body);
      if (!mounted || reqId != _activeRequestId) return;
      var list = res is List
          ? res.map((e) => Map<String, dynamic>.from(e as Map)).toList()
          : <Map<String, dynamic>>[];
      if (selectedProfId != 0) {
        final exact = list
            .where((e) =>
                (int.tryParse((e['id'] ?? e['provider_id'])?.toString() ?? '0') ??
                    0) ==
                selectedProfId)
            .toList();
        if (exact.isNotEmpty) {
          list = exact;
        }
      }
      setState(() {
        _items.addAll(list);
        _hasMore = list.length >= 10;
        _loading = false;
      });
    } catch (_) {
      if (mounted && reqId == _activeRequestId) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _onSearchByName() async {
    final name = _searchCtrl.text.trim();
    final existing = AppPreferences.instance.getJsonMap(_prefKey) ?? {};
    if (name.isEmpty) {
      existing.remove(_nameKey);
    } else {
      existing[_nameKey] = name;
    }
    await AppPreferences.instance.setJsonMap(_prefKey, existing);
    await _loadProviders(isFirstLoad: true);
  }

  Future<void> _resetFilters() async {
    _searchCtrl.clear();
    _selectedSpecialityId = 0;
    await AppPreferences.instance.remove(_prefKey);
    await _loadProviders(isFirstLoad: true);
  }

  Future<List<Map<String, dynamic>>> _fetchPublicProviders(String date) async {
    const types = ['doctor', 'pa', 'np'];
    final results = await Future.wait(
      types.map((typeStr) async {
        try {
          final res = await ApiClient.instance.get(
            ApiEndpoints.publicProviders,
            queryParams: {
              'type': typeStr,
              'date': date,
              'nowait': '1',
            },
          );
          final raw = res is Map ? res['obj'] : res;
          if (raw is List) {
            return raw
                .map((e) => {
                      ...Map<String, dynamic>.from(e as Map),
                      '_provider_type': typeStr,
                    })
                .toList();
          }
        } catch (_) {}
        return <Map<String, dynamic>>[];
      }),
    );
    return results.expand((list) => list).toList();
  }

  Future<void> _openFilterBottomSheet() async {
    final s = AppStrings.of(context);
    final saved = AppPreferences.instance.getJsonMap(_prefKey) ?? {};
    int selCountry =
        int.tryParse(saved['country_id']?.toString() ?? '0') ?? 0;
    int selCity = int.tryParse(saved['city_id']?.toString() ?? '0') ?? 0;
    int selSpec =
        int.tryParse(saved['speciality_id']?.toString() ?? '0') ?? 0;
    int selProfId =
        int.tryParse(saved['professional_id']?.toString() ?? '0') ?? 0;
    String selProfType = saved['professional_type']?.toString() ?? '';
    String selProfFirst = saved['professional_first_name']?.toString() ?? '';
    String selProfLast = saved['professional_last_name']?.toString() ?? '';
    int selGender = int.tryParse(
            (saved['Gender'] ?? saved['gender'])?.toString() ?? '0') ??
        0;
    String selDate = saved['date']?.toString() ?? DateTimeUtils.currentEatDateMDY();

    List<Map<String, dynamic>> countries = [];
    List<Map<String, dynamic>> cities = [];
    List<Map<String, dynamic>> publicProviders = [];
    bool loadingPublicProviders = widget.providerType == 4;
    String profTypeFilter = selProfType; // '' = All (default), doctor, pa, np
    final citySearchCtrl = TextEditingController();

    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      final cRes = await ApiClient.instance.get(ApiEndpoints.countryList);
      if (cRes is List) {
        countries =
            cRes.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      }
      if (selCountry != 0) {
        final ciRes = await ApiClient.instance.get(
          ApiEndpoints.countryListByCity,
          paramString: 'country_id=$selCountry',
        );
        if (ciRes is List) {
          cities =
              ciRes.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        }
      }
    } catch (_) {}
    if (!mounted) return;
    LoadingDialog.hide(context);

    final railItems = <String>[
      s.get('lblCountry'),
      s.get('lblCity'),
      if (widget.providerType == 4) s.get('lblSpeciality'),
      if (widget.providerType == 4) 'Professional',
      s.get('lblGender'),
      s.get('lblDate'),
    ];
    int activeRailIdx = 0;
    bool publicProvidersStarted = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          if (widget.providerType == 4 && !publicProvidersStarted) {
            publicProvidersStarted = true;
            _fetchPublicProviders(selDate).then((list) {
              if (ctx.mounted) {
                setS(() {
                  publicProviders = list;
                  loadingPublicProviders = false;
                });
              }
            });
          }
          final isSmall = MediaQuery.sizeOf(ctx).width < 360;
          final filteredCities = citySearchCtrl.text.trim().isEmpty
              ? cities
              : cities
                  .where((c) => (c['name']?.toString() ?? '')
                      .toLowerCase()
                      .contains(citySearchCtrl.text.trim().toLowerCase()))
                  .toList();

          final activeTitle = railItems[activeRailIdx];
          Widget rightPane;
          if (activeTitle == s.get('lblCountry')) {
            rightPane = GridView.builder(
              padding: const EdgeInsets.all(8),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 2.3,
              ),
              itemCount: countries.length,
              itemBuilder: (_, idx) {
                final c = countries[idx];
                final cid = int.tryParse(c['id']?.toString() ?? '0') ?? 0;
                final selected = selCountry == cid;
                return InkWell(
                  onTap: () async {
                    setS(() {
                      selCountry = cid;
                      selCity = 0;
                      cities = [];
                    });
                    final ciRes = await ApiClient.instance.get(
                      ApiEndpoints.countryListByCity,
                      paramString: 'country_id=$cid',
                    );
                    if (ciRes is List) {
                      setS(() {
                        cities = ciRes
                            .map((e) => Map<String, dynamic>.from(e as Map))
                            .toList();
                      });
                    }
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                      color: selected
                          ? AppColors.blue.withValues(alpha: 0.12)
                          : AppColors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: selected ? AppColors.blue : AppColors.cardStroke,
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
                        fontWeight:
                            selected ? FontWeight.bold : FontWeight.w500,
                        color: selected ? AppColors.blue : AppColors.black,
                      ),
                    ),
                  ),
                );
              },
            );
          } else if (activeTitle == s.get('lblCity')) {
            rightPane = Padding(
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
                    child: cities.isEmpty
                        ? Center(child: Text(s.get('lblSelectCountry')))
                        : GridView.builder(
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
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 6),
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
            );
          } else if (activeTitle == s.get('lblSpeciality')) {
            rightPane = ListView.builder(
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
                        color: selected ? AppColors.blue : AppColors.cardStroke,
                      ),
                    ),
                    child: Text(
                      sp['name']?.toString() ?? '',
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
          } else if (activeTitle == 'Professional') {
            final profTypeOptions = [
              ('', s.get('lblAll')),
              ('doctor', s.get('lblProfessionalDoctors')),
              ('pa', s.get('lblPhysicianAssistants')),
              ('np', s.get('lblNursingPractitioners')),
            ];
            final filteredProfs = profTypeFilter.isEmpty
                ? publicProviders
                : publicProviders
                    .where(
                      (p) => (p['_provider_type']?.toString() ?? 'doctor') ==
                          profTypeFilter,
                    )
                    .toList();

            rightPane = Padding(
              padding: EdgeInsets.all(isSmall ? 6 : 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final entry in profTypeOptions)
                    InkWell(
                      onTap: () => setS(() {
                        profTypeFilter = entry.$1;
                        selProfType = entry.$1;
                        if (selProfId != 0) {
                          selProfId = 0;
                          selProfFirst = '';
                          selProfLast = '';
                        }
                      }),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: EdgeInsets.symmetric(
                          horizontal: isSmall ? 10 : 12,
                          vertical: isSmall ? 9 : 11,
                        ),
                        decoration: BoxDecoration(
                          color: profTypeFilter == entry.$1
                              ? AppColors.blue.withValues(alpha: 0.12)
                              : AppColors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: profTypeFilter == entry.$1
                                ? AppColors.blue
                                : AppColors.cardStroke,
                            width: profTypeFilter == entry.$1 ? 1.5 : 1,
                          ),
                        ),
                        child: Text(
                          entry.$2,
                          style: TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: isSmall ? 11.5 : 12.5,
                            fontWeight: profTypeFilter == entry.$1
                                ? FontWeight.bold
                                : FontWeight.w500,
                            color: profTypeFilter == entry.$1
                                ? AppColors.blue
                                : AppColors.black,
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 6),
                  Expanded(
                    child: loadingPublicProviders
                        ? EvmShimmerList(
                            count: 4,
                            height: isSmall ? 48 : 54,
                          )
                        : filteredProfs.isEmpty
                            ? const SizedBox.shrink()
                            : ListView.builder(
                                itemCount: filteredProfs.length,
                                itemBuilder: (_, idx) {
                                  final p = filteredProfs[idx];
                                  final pid = int.tryParse(
                                          p['id']?.toString() ?? '0') ??
                                      0;
                                  final pType =
                                      p['_provider_type']?.toString() ??
                                          'doctor';
                                  final prefix = pType == 'pa'
                                      ? 'P.A. '
                                      : (pType == 'np' ? 'N.P. ' : 'Dr. ');
                                  final first =
                                      p['first_name']?.toString().trim() ?? '';
                                  final last =
                                      p['last_name']?.toString().trim() ?? '';
                                  final spec =
                                      p['speciality_name']?.toString().trim() ??
                                          '';
                                  final selected = selProfId == pid &&
                                      selProfType == pType;
                                  return InkWell(
                                    onTap: () => setS(() {
                                      selProfId = pid;
                                      selProfType = pType;
                                      selProfFirst = first;
                                      selProfLast = last;
                                    }),
                                    child: Container(
                                      margin: const EdgeInsets.only(bottom: 6),
                                      padding: EdgeInsets.symmetric(
                                        horizontal: isSmall ? 8 : 10,
                                        vertical: isSmall ? 7 : 9,
                                      ),
                                      decoration: BoxDecoration(
                                        color: selected
                                            ? AppColors.blue
                                                .withValues(alpha: 0.12)
                                            : AppColors.white,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: selected
                                              ? AppColors.blue
                                              : AppColors.cardStroke,
                                          width: selected ? 1.5 : 1,
                                        ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '$prefix$first $last'.trim(),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: isSmall ? 11.5 : 12.5,
                                              fontWeight: selected
                                                  ? FontWeight.bold
                                                  : FontWeight.w600,
                                              color: selected
                                                  ? AppColors.blue
                                                  : AppColors.black,
                                            ),
                                          ),
                                          if (spec.isNotEmpty &&
                                              spec != 'null')
                                            Text(
                                              spec,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: isSmall ? 10 : 11,
                                                color: AppColors.greyDark,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                  ),
                ],
              ),
            );
          } else if (activeTitle == s.get('lblGender')) {
            final isSmall = MediaQuery.sizeOf(ctx).width < 360;
            final labelSize = isSmall ? 13.0 : 14.0;
            rightPane = SingleChildScrollView(
              padding: const EdgeInsets.all(10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final entry in <(int, String)>[
                    (0, s.get('lblAny')),
                    (1, s.get('lblMale')),
                    (2, s.get('lblFemale')),
                  ])
                    RadioListTile<int>(
                      dense: true,
                      activeColor: AppColors.darkBlue,
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 4),
                      value: entry.$1,
                      groupValue: selGender,
                      title: Text(
                        entry.$2,
                        style: TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: labelSize,
                          fontWeight: selGender == entry.$1
                              ? FontWeight.w600
                              : FontWeight.w500,
                          color: AppColors.black,
                        ),
                      ),
                      onChanged: (v) => setS(() => selGender = v ?? entry.$1),
                    ),
                ],
              ),
            );
          } else {
            rightPane = Padding(
              padding: const EdgeInsets.all(10),
              child: Align(
                alignment: Alignment.topCenter,
                child: ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: const BorderSide(color: AppColors.cardStroke),
                  ),
                  title: Text(s.get('lblSelectDate')),
                  trailing: Text(
                    selDate,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AppColors.blue,
                    ),
                  ),
                  onTap: () async {
                    final now = DateTimeUtils.currentEatNow();
                    final d = await showDatePicker(
                      context: ctx,
                      initialDate: now,
                      firstDate: DateTime(now.year, now.month, now.day),
                      lastDate: DateTime(now.year + 2),
                    );
                    if (d != null) {
                      final newDate = '${d.month}/${d.day}/${d.year}';
                      setS(() {
                        selDate = newDate;
                        if (widget.providerType == 4) {
                          loadingPublicProviders = true;
                        }
                      });
                      if (widget.providerType == 4) {
                        _fetchPublicProviders(newDate).then((list) {
                          if (ctx.mounted) {
                            setS(() {
                              publicProviders = list;
                              loadingPublicProviders = false;
                            });
                          }
                        });
                      }
                    }
                  },
                ),
              ),
            );
          }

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
                        s.get('lblFilters'),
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
                    padding: EdgeInsets.fromLTRB(
                      isSmall ? 12 : 16,
                      10,
                      isSmall ? 12 : 16,
                      12,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: isSmall ? 40 : 44,
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                padding: EdgeInsets.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                side: const BorderSide(color: AppColors.blue),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              onPressed: () async {
                                Navigator.of(ctx).pop();
                                await _resetFilters();
                              },
                              child: Text(
                                s.get('lblClearFilter'),
                                style: TextStyle(
                                  fontSize: isSmall ? 13 : 14,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.blue,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SizedBox(
                            height: isSmall ? 40 : 44,
                            child: EvmGradientButton(
                              text: s.get('lblApplyFilter'),
                              height: isSmall ? 40 : 44,
                              padding: EdgeInsets.zero,
                              onPressed: () async {
                                await AppPreferences.instance
                                    .setJsonMap(_prefKey, {
                                  'country_id': selCountry,
                                  'city_id': selCity,
                                  'speciality_id': selSpec,
                                  'professional_id': selProfId,
                                  'professional_type': selProfType,
                                  'professional_first_name': selProfFirst,
                                  'professional_last_name': selProfLast,
                                  'Gender': selGender,
                                  'date': selDate,
                                  if (_searchCtrl.text.trim().isNotEmpty)
                                    _nameKey: _searchCtrl.text.trim(),
                                });
                                if (mounted) {
                                  setState(
                                      () => _selectedSpecialityId = selSpec);
                                }
                                if (ctx.mounted) Navigator.of(ctx).pop();
                                _loadProviders(isFirstLoad: true);
                              },
                            ),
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

  Future<void> _showInstitutesForProfessional(
    int providerTypeId,
    int providerId,
    String displayName,
  ) async {
    final s = AppStrings.of(context);
    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.homeCareList,
        body: {
          'provider_type': providerTypeId,
          'institute_type_id': 6,
          'provider_id': providerId,
          'status ': 1, // exact key with trailing space
        },
      );
      if (!mounted) return;
      LoadingDialog.hide(context);
      final list = (res is Map && res['obj'] is List)
          ? (res['obj'] as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList()
          : <Map<String, dynamic>>[];

      await showModalBottomSheet<void>(
        context: context,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (ctx) => Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      '$displayName ${s.get('lblWorksAt')}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              if (list.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(s.get('lblNoDataFound')),
                )
              else
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: list.length,
                    itemBuilder: (_, i) {
                      final inst = list[i];
                      final st = int.tryParse(
                              inst['start_time']?.toString() ?? '0') ??
                          0;
                      final et = int.tryParse(
                              inst['end_time']?.toString() ?? '0') ??
                          0;
                      final fee = inst['in_person_consultation_fees'] ??
                          inst['consulting_fees'] ??
                          '';
                      final cid = int.tryParse(
                              (inst['country_id'] ?? inst['nationality_id'])
                                      ?.toString() ??
                                  '1') ??
                          1;
                      final curr = DateTimeUtils.currencyForCountryId(cid);
                      final addr = [
                        inst['street'],
                        inst['city'],
                        inst['region'],
                        inst['country'],
                      ]
                          .where((e) =>
                              e != null &&
                              e.toString().isNotEmpty &&
                              e.toString() != 'null')
                          .join(', ');
                      return ListTile(
                        title: Text(
                          inst['institute_name']?.toString() ?? '',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          '$addr\n${DateTimeUtils.slotIndexTo12Hour(st)} - ${DateTimeUtils.slotIndexTo12Hour(et)}'
                          '${fee.toString().isNotEmpty && fee.toString() != 'null' ? '  |  $curr $fee' : ''}',
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      );
    } catch (_) {
      if (mounted) LoadingDialog.hide(context);
    }
  }

  String _picEndpoint(int pType) {
    if (pType == 2) return ApiEndpoints.physicianProfilePic;
    if (pType == 3) return ApiEndpoints.nursingProfilePic;
    return ApiEndpoints.doctorProfilePic;
  }

  String _prefix(int pType) {
    if (pType == 2) return 'P.A. ';
    if (pType == 3) return 'N.P. ';
    return 'Dr. ';
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final title = widget.providerType == 2
        ? s.get('lblPhysicianListTitle')
        : widget.providerType == 3
            ? s.get('lblNursingListTitle')
            : widget.providerType == 4
                ? s.get('lblSearchProfessionals')
                : s.get('lblDoctorListTitle');

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          EvmAppHeader(
            title: title,
            onMenu: widget.onMenuPressed,
            onBack: widget.onBack,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: Row(
              children: [
                InkWell(
                  onTap: () async {
                    if (widget.providerType == 4) {
                      await _openFilterBottomSheet();
                    } else {
                      final changed = await Navigator.of(context).push<bool>(
                        MaterialPageRoute(
                          builder: (_) => ProviderFilterScreen(
                              providerType: widget.providerType),
                        ),
                      );
                      if (changed == true) _loadProviders(isFirstLoad: true);
                    }
                  },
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
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 0),
                        prefixIcon: InkWell(
                          onTap: _onSearchByName,
                          child: const Icon(Icons.search,
                              size: 18, color: AppColors.blue),
                        ),
                        prefixIconConstraints:
                            const BoxConstraints(minWidth: 32, minHeight: 32),
                        suffixIcon: InkWell(
                          onTap: _onSearchByName,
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
                      onSubmitted: (_) => _onSearchByName(),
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
                              _selectedSpecialityId)
                          ? _selectedSpecialityId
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
                                sp['name']?.toString() ?? '',
                                overflow: TextOverflow.ellipsis,
                              ),
                            )),
                      ],
                      onChanged: (v) async {
                        _selectedSpecialityId = v ?? 0;
                        final existing =
                            AppPreferences.instance.getJsonMap(_prefKey) ?? {};
                        if (_selectedSpecialityId == 0) {
                          existing.remove('speciality_id');
                        } else {
                          existing['speciality_id'] = _selectedSpecialityId;
                        }
                        await AppPreferences.instance
                            .setJsonMap(_prefKey, existing);
                        _loadProviders(isFirstLoad: true);
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _resetFilters,
              child: _loading
                  ? const EvmShimmerList(count: 6, height: 145)
                  : _items.isEmpty
                      ? ListView(
                          children: [
                            const SizedBox(height: 100),
                            Center(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                ),
                                child: Column(
                                  children: [
                                    Builder(
                                      builder: (ctx) {
                                        final saved = AppPreferences.instance
                                            .getJsonMap(_prefKey);
                                        final pId = int.tryParse(
                                                saved?['professional_id']
                                                        ?.toString() ??
                                                    '0') ??
                                            0;
                                        final pType = saved?[
                                                    'professional_type']
                                                ?.toString() ??
                                            '';
                                        final pf = saved?[
                                                    'professional_first_name']
                                                ?.toString()
                                                .trim() ??
                                            '';
                                        final pl = saved?[
                                                    'professional_last_name']
                                                ?.toString()
                                                .trim() ??
                                            '';
                                        String emptyMsg =
                                            s.get('lblNoDataFound');
                                        if (pId != 0 &&
                                            (pf.isNotEmpty || pl.isNotEmpty)) {
                                          final prefix = pType == 'pa'
                                              ? 'P.A. '
                                              : (pType == 'np'
                                                  ? 'N.P. '
                                                  : 'Dr. ');
                                          emptyMsg =
                                              '$prefix$pf $pl not found'.trim();
                                        } else if (pType.isNotEmpty) {
                                          final fullType = pType == 'pa'
                                              ? s.get('lblPhysicianAssistants')
                                              : (pType == 'np'
                                                  ? s.get(
                                                      'lblNursingPractitioners')
                                                  : s.get(
                                                      'lblProfessionalDoctors'));
                                          emptyMsg = '$fullType not found';
                                        }
                                        return Text(
                                          emptyMsg,
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontFamily: 'Montserrat',
                                            fontSize: MediaQuery.sizeOf(ctx)
                                                        .width <
                                                    360
                                                ? 13
                                                : 14,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.greyDark,
                                          ),
                                        );
                                      },
                                    ),
                                    const SizedBox(height: 10),
                                    ElevatedButton(
                                      onPressed: _resetFilters,
                                      child: Text(s.get('lblResetFilter')),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(12),
                          itemCount: _items.length + (_hasMore ? 1 : 0),
                          itemBuilder: (_, i) {
                            if (i == _items.length) {
                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.darkBlue,
                                    foregroundColor: Colors.white,
                                  ),
                                  onPressed: () {
                                    _currentPage++;
                                    _loadProviders(isFirstLoad: false);
                                  },
                                  child: Text(s.get('lblLoadMore')),
                                ),
                              );
                            }

                            final item = _items[i];
                            final id =
                                int.tryParse(item['id']?.toString() ?? '0') ??
                                    0;
                            final pTypeId = int.tryParse(
                                    item['provider_type_id']?.toString() ??
                                        '${widget.providerType}') ??
                                widget.providerType;
                            final effectiveType =
                                widget.providerType == 4 ? pTypeId : widget.providerType;
                            final countryId = int.tryParse(
                                    (item['country_id'] ??
                                                item['nationality_id'])
                                            ?.toString() ??
                                        '1') ??
                                1;
                            final natId = int.tryParse(
                                    item['nationality_id']?.toString() ??
                                        '$countryId') ??
                                countryId;
                            final curr =
                                DateTimeUtils.currencyForCountryId(countryId);
                            final slotCount = int.tryParse(
                                    (item['slot_count'] ??
                                            item['slot_availability'])
                                        ?.toString() ??
                                        '0') ??
                                0;
                            final genderVal =
                                int.tryParse(item['gender']?.toString() ?? '0') ??
                                    0;
                            final genderLabel = genderVal == 1
                                ? s.get('lblMale')
                                : (genderVal == 2 ? s.get('lblFemale') : '');
                            final providerAddr = [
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
                            final fullDisplayName =
                                '${_prefix(effectiveType)}${item['first_name'] ?? ''} ${item['last_name'] ?? ''}'
                                    .trim();
                            final linkedCount = int.tryParse(
                                    item['institute_linked_count']
                                            ?.toString() ??
                                        '1') ??
                                1;

                            void openBooking() {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => BookAppointmentScreen(
                                    detailsBundle: {
                                      'list_id': id,
                                      'type': widget.providerType,
                                      'provider_type_id': pTypeId,
                                      'hospital_list_id': widget.hospitalListId,
                                      'first_name': item['first_name'],
                                      'last_name': item['last_name'],
                                      'qualification': item['qualification'],
                                      'speciality': item['speciality_name'],
                                      'years_of_experience':
                                          item['years_of_experience'],
                                      'consulting_fees':
                                          item['consulting_fees'],
                                      'video_consultation_fees':
                                          item['video_consultation_fees'],
                                      'in_person_consultation_fees':
                                          item['in_person_consultation_fees'],
                                      'street': item['street'],
                                      'city': item['city'],
                                      'region': item['region'],
                                      'country': item['country'],
                                      'countryId': countryId,
                                      'nationalityId': natId,
                                      'completion_ratio':
                                          item['completion_ratio'],
                                      'gender': item['gender'],
                                      'allow_video_consultation':
                                          item['allow_video_consultation'],
                                      'allow_in_person_consultation':
                                          item['allow_in_person_consultation'],
                                      'videoOrPersonSelected':
                                          widget.videoOrPersonSelected,
                                    },
                                    onNavigateDestination:
                                        widget.onNavigateDestination,
                                  ),
                                ),
                              );
                            }

                            final placeholder = effectiveType == 2
                                ? 'assets/images/physician_profile.png'
                                : effectiveType == 3
                                    ? 'assets/images/nursing_profile.png'
                                    : 'assets/images/doctor_profile.png';

                            if (widget.providerType == 4) {
                              return EvmCard(
                                margin: const EdgeInsets.only(bottom: 12),
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Container(
                                          width: 3,
                                          height: 50,
                                          margin: const EdgeInsets.only(
                                              right: 6, top: 24),
                                          color: AppColors.red,
                                        ),
                                        Stack(
                                          clipBehavior: Clip.none,
                                          alignment: Alignment.bottomCenter,
                                          children: [
                                            ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              child: AuthNetworkImage(
                                                endpoint:
                                                    _picEndpoint(effectiveType),
                                                queryParams: {
                                                  'userId': id,
                                                  'docType': 'ProfilePic',
                                                },
                                                placeholderAsset: placeholder,
                                                width: 100,
                                                height: 100,
                                                circular: false,
                                              ),
                                            ),
                                            if (genderLabel.isNotEmpty)
                                              Positioned(
                                                bottom: -6,
                                                child: Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                      horizontal: 10,
                                                      vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color: Colors.white,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            10),
                                                    border: Border.all(
                                                        color: AppColors
                                                            .cardStroke),
                                                  ),
                                                  child: Text(
                                                    genderLabel,
                                                    style: const TextStyle(
                                                      fontSize: 10.5,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: AppColors.blue,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                        const SizedBox(width: 10),
                                        const DashedDividerVertical(height: 98),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Expanded(
                                                    child: Text(
                                                      fullDisplayName,
                                                      style: const TextStyle(
                                                        fontFamily:
                                                            'Montserrat',
                                                        fontSize: 15,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        color: AppColors.blue,
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 6),
                                                  Container(
                                                    width: 16,
                                                    height: 16,
                                                    decoration: BoxDecoration(
                                                      shape: BoxShape.circle,
                                                      color: slotCount > 0
                                                          ? AppColors.blue
                                                          : AppColors.grey,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                '${item['qualification'] ?? ''} - ${item['speciality_name'] ?? ''}',
                                                style: const TextStyle(
                                                    fontSize: 12,
                                                    color: AppColors.lightBlue),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                '${item['years_of_experience'] ?? 0} ${s.get('lblExYearDesc')}',
                                                style: const TextStyle(
                                                    fontSize: 11,
                                                    color: AppColors.greyDark),
                                              ),
                                              if (providerAddr.isNotEmpty) ...[
                                                const SizedBox(height: 4),
                                                Row(
                                                  children: [
                                                    const CircleIconBadge(
                                                      icon: Icons.location_on,
                                                      size: 20,
                                                      iconSize: 12,
                                                    ),
                                                    const SizedBox(width: 5),
                                                    Expanded(
                                                      child: Text(
                                                        providerAddr,
                                                        style: const TextStyle(
                                                          fontSize: 11,
                                                          color:
                                                              AppColors.greyDark,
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
                                    const SizedBox(height: 12),
                                    const DashedDividerHorizontal(),
                                    const SizedBox(height: 8),
                                    IntrinsicHeight(
                                      child: Row(
                                        children: [
                                          if ((item['allow_video_consultation']
                                                      ?.toString() ??
                                                  '0') ==
                                              '1')
                                            Expanded(
                                              child: Row(
                                                children: [
                                                  const CircleIconBadge(
                                                    icon: Icons.videocam,
                                                    size: 22,
                                                    iconSize: 13,
                                                  ),
                                                  const SizedBox(width: 6),
                                                  Expanded(
                                                    child: Text(
                                                      'Video: $curr ${DateTimeUtils.formatAmount(item['video_consultation_fees'] ?? item['consulting_fees'] ?? 0)}',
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
                                            ),
                                          if ((item['allow_video_consultation']
                                                          ?.toString() ??
                                                      '0') ==
                                                  '1' &&
                                              (item['allow_in_person_consultation']
                                                          ?.toString() ??
                                                      '0') ==
                                                  '1')
                                            const Padding(
                                              padding: EdgeInsets.symmetric(
                                                  horizontal: 8),
                                              child: DashedDividerVertical(
                                                  height: 24),
                                            ),
                                          if ((item['allow_in_person_consultation']
                                                      ?.toString() ??
                                                  '0') ==
                                              '1')
                                            Expanded(
                                              child: Row(
                                                children: [
                                                  const CircleIconBadge(
                                                    icon: Icons.person,
                                                    size: 22,
                                                    iconSize: 13,
                                                  ),
                                                  const SizedBox(width: 6),
                                                  Expanded(
                                                    child: Text(
                                                      'In-Person: $curr ${DateTimeUtils.formatAmount(item['in_person_consultation_fees'] ?? item['consulting_fees'] ?? 0)}',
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
                                            ),
                                        ],
                                      ),
                                    ),
                                    if ((item['institute_name']?.toString() ??
                                            '')
                                        .isNotEmpty) ...[
                                      const SizedBox(height: 6),
                                      InkWell(
                                        onTap: () =>
                                            _showInstitutesForProfessional(
                                          pTypeId,
                                          id,
                                          fullDisplayName,
                                        ),
                                        child: Text(
                                          '${item['institute_name']}${linkedCount > 1 ? ' +${linkedCount - 1}' : ''}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.lightBlue,
                                            decoration:
                                                TextDecoration.underline,
                                          ),
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 10),
                                    Row(
                                      children: [
                                        Expanded(
                                          flex: 22,
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.center,
                                            children: [
                                              Text(
                                                '$slotCount',
                                                style: TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.bold,
                                                  color: slotCount > 0
                                                      ? AppColors.blue
                                                      : AppColors.red,
                                                ),
                                              ),
                                              Text(
                                                s.get('lblSlotsAvailable'),
                                                textAlign: TextAlign.center,
                                                maxLines: 2,
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w600,
                                                  color: slotCount > 0
                                                      ? AppColors.blue
                                                      : AppColors.red,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          flex: 78,
                                          child: EvmGradientButton(
                                            text: s.get('lblBookAppointment'),
                                            height: 40,
                                            onPressed: openBooking,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              );
                            }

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
                                          endpoint: _picEndpoint(effectiveType),
                                          queryParams: {
                                            'userId': id,
                                            'docType': 'ProfilePic',
                                          },
                                          placeholderAsset: placeholder,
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
                                            Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    fullDisplayName,
                                                    style: const TextStyle(
                                                      fontFamily: 'Montserrat',
                                                      fontSize: 15,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: AppColors.blue,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 6),
                                                Container(
                                                  width: 16,
                                                  height: 16,
                                                  decoration: BoxDecoration(
                                                    shape: BoxShape.circle,
                                                    color: slotCount > 0
                                                        ? AppColors.blue
                                                        : AppColors.grey,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '${item['qualification'] ?? ''} - ${item['speciality_name'] ?? ''}',
                                              style: const TextStyle(
                                                  fontSize: 12,
                                                  color: AppColors.lightBlue),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '${item['years_of_experience'] ?? 0} ${s.get('lblExYearDesc')}',
                                              style: const TextStyle(
                                                  fontSize: 11,
                                                  color: AppColors.greyDark),
                                            ),
                                            const SizedBox(height: 4),
                                            Row(
                                              children: [
                                                const CircleIconBadge(
                                                  icon: Icons.payments_outlined,
                                                  size: 20,
                                                  iconSize: 12,
                                                ),
                                                const SizedBox(width: 5),
                                                Expanded(
                                                  child: Text(
                                                    '$curr ${DateTimeUtils.formatAmount(item['consulting_fees'] ?? item['video_consultation_fees'] ?? 0)}',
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
                                            if (providerAddr.isNotEmpty) ...[
                                              const SizedBox(height: 4),
                                              Row(
                                                children: [
                                                  const CircleIconBadge(
                                                    icon: Icons.location_on,
                                                    size: 20,
                                                    iconSize: 12,
                                                  ),
                                                  const SizedBox(width: 5),
                                                  Expanded(
                                                    child: Text(
                                                      providerAddr,
                                                      style: const TextStyle(
                                                        fontSize: 11,
                                                        color:
                                                            AppColors.greyDark,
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
                                  const SizedBox(height: 12),
                                  EvmGradientButton(
                                    text: s.get('lblBookAppointment'),
                                    height: 40,
                                    onPressed: openBooking,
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
