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
  final VoidCallback onMenuPressed;
  final VoidCallback? onBack;
  final void Function(String destination, {Map<String, dynamic>? args})
      onNavigateDestination;

  const ProviderListScreen({
    super.key,
    required this.providerType,
    this.hospitalListId = 0,
    this.videoOrPersonSelected = 0,
    required this.onMenuPressed,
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

    if (saved != null) {
      final name = saved[_nameKey]?.toString() ?? '';
      if (name.isNotEmpty) {
        body['first_name'] = name;
        body['last_name'] = name;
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
      final list = res is List
          ? res.map((e) => Map<String, dynamic>.from(e as Map)).toList()
          : <Map<String, dynamic>>[];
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

  Future<void> _openFilterBottomSheet() async {
    final s = AppStrings.of(context);
    final saved = AppPreferences.instance.getJsonMap(_prefKey) ?? {};
    int selCountry =
        int.tryParse(saved['country_id']?.toString() ?? '0') ?? 0;
    int selCity = int.tryParse(saved['city_id']?.toString() ?? '0') ?? 0;
    int selSpec =
        int.tryParse(saved['speciality_id']?.toString() ?? '0') ?? 0;
    int selGender = int.tryParse(
            (saved['Gender'] ?? saved['gender'])?.toString() ?? '0') ??
        0;
    String selDate = saved['date']?.toString() ?? DateTimeUtils.currentEatDateMDY();

    List<Map<String, dynamic>> countries = [];
    List<Map<String, dynamic>> cities = [];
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
            height: MediaQuery.of(context).size.height * 0.78,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    s.get('lblFilters'),
                    style: const TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s.get('lblSelectCountry'),
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600)),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: countries.map((c) {
                              final cid =
                                  int.tryParse(c['id']?.toString() ?? '0') ?? 0;
                              return ChoiceChip(
                                label: Text(c['name']?.toString() ?? ''),
                                selected: selCountry == cid,
                                onSelected: (_) async {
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
                                          .map((e) => Map<String, dynamic>.from(
                                              e as Map))
                                          .toList();
                                    });
                                  }
                                },
                              );
                            }).toList(),
                          ),
                          if (cities.isNotEmpty) ...[
                            const SizedBox(height: 12),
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
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: filteredCities.map((c) {
                                final cid =
                                    int.tryParse(c['id']?.toString() ?? '0') ??
                                        0;
                                return ChoiceChip(
                                  label: Text(c['name']?.toString() ?? ''),
                                  selected: selCity == cid,
                                  onSelected: (_) => setS(() => selCity = cid),
                                );
                              }).toList(),
                            ),
                          ],
                          if (widget.providerType == 4 &&
                              _specialities.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Text(s.get('lblSelectSpeciality'),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600)),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: _specialities.map((sp) {
                                final sid =
                                    int.tryParse(sp['id']?.toString() ?? '0') ??
                                        0;
                                return ChoiceChip(
                                  label: Text(sp['name']?.toString() ?? ''),
                                  selected: selSpec == sid,
                                  onSelected: (_) => setS(() => selSpec = sid),
                                );
                              }).toList(),
                            ),
                          ],
                          const SizedBox(height: 12),
                          Text(s.get('lblGender'),
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600)),
                          Row(
                            children: [
                              Radio<int>(
                                value: 0,
                                groupValue: selGender,
                                onChanged: (v) =>
                                    setS(() => selGender = v ?? 0),
                              ),
                              Text(s.get('lblAny')),
                              Radio<int>(
                                value: 1,
                                groupValue: selGender,
                                onChanged: (v) =>
                                    setS(() => selGender = v ?? 1),
                              ),
                              Text(s.get('lblMale')),
                              Radio<int>(
                                value: 2,
                                groupValue: selGender,
                                onChanged: (v) =>
                                    setS(() => selGender = v ?? 2),
                              ),
                              Text(s.get('lblFemale')),
                            ],
                          ),
                          const SizedBox(height: 8),
                          ListTile(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                              side: const BorderSide(color: AppColors.grey),
                            ),
                            title: Text(s.get('lblSelectDate')),
                            trailing: Text(
                              selDate,
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.darkBlue),
                            ),
                            onTap: () async {
                              final now = DateTime.now();
                              final d = await showDatePicker(
                                context: ctx,
                                initialDate: now,
                                firstDate:
                                    DateTime(now.year, now.month, now.day),
                                lastDate: DateTime(now.year + 2),
                              );
                              if (d != null) {
                                setS(() => selDate =
                                    '${d.month}/${d.day}/${d.year}');
                              }
                            },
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
                            Navigator.of(ctx).pop();
                            await _resetFilters();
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
                              'country_id': selCountry,
                              'city_id': selCity,
                              'speciality_id': selSpec,
                              'Gender': selGender,
                              'date': selDate,
                              if (_searchCtrl.text.trim().isNotEmpty)
                                _nameKey: _searchCtrl.text.trim(),
                            });
                            if (ctx.mounted) Navigator.of(ctx).pop();
                            _loadProviders(isFirstLoad: true);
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

  Future<void> _showInstitutesForProfessional(
      int providerTypeId, int providerId) async {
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
              const Text(
                'Institutes',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              if (list.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(s.get('lblRecordNotFound')),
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
                        title: Text(inst['institute_name']?.toString() ?? ''),
                        subtitle: Text(
                          '$addr\n${DateTimeUtils.slotIndexTo12Hour(st)} - ${DateTimeUtils.slotIndexTo12Hour(et)}',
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
            actions: [
              IconButton(
                icon: const Icon(Icons.tune, color: Colors.white),
                onPressed: _openFilterBottomSheet,
              ),
              if (widget.providerType != 4)
                IconButton(
                  icon: const Icon(Icons.filter_alt, color: Colors.white),
                  onPressed: () async {
                    final changed = await Navigator.of(context).push<bool>(
                      MaterialPageRoute(
                        builder: (_) => ProviderFilterScreen(
                            providerType: widget.providerType),
                      ),
                    );
                    if (changed == true) _loadProviders(isFirstLoad: true);
                  },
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
                        onSubmitted: (_) => _onSearchByName(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.darkBlue,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: _onSearchByName,
                      child: const Icon(Icons.search),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<int>(
                  value: _specialities.any((sp) =>
                          int.tryParse(sp['id']?.toString() ?? '0') ==
                          _selectedSpecialityId)
                      ? _selectedSpecialityId
                      : 0,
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
                          child: Text(sp['name']?.toString() ?? ''),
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
                    await AppPreferences.instance.setJsonMap(_prefKey, existing);
                    _loadProviders(isFirstLoad: true);
                  },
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
                              child: Column(
                                children: [
                                  Text(s.get('lblRecordNotFound')),
                                  const SizedBox(height: 10),
                                  ElevatedButton(
                                    onPressed: _resetFilters,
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
                            final natId = int.tryParse(
                                    item['nationality_id']?.toString() ??
                                        '1') ??
                                1;
                            final curr =
                                DateTimeUtils.currencyForCountryId(natId);
                            final slotCount = int.tryParse(
                                    (item['slot_count'] ??
                                            item['slot_availability'])
                                        ?.toString() ??
                                        '0') ??
                                0;

                            return Card(
                              color: Colors.white,
                              margin: const EdgeInsets.only(bottom: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                                side: const BorderSide(
                                    color: AppColors.greyBorder),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          width: 3,
                                          height: 50,
                                          margin:
                                              const EdgeInsets.only(right: 10),
                                          color: AppColors.red,
                                        ),
                                        AuthNetworkImage(
                                          endpoint: _picEndpoint(effectiveType),
                                          queryParams: {
                                            'userId': id,
                                            'docType': 'ProfilePic',
                                          },
                                          placeholderAsset: effectiveType == 3
                                              ? 'assets/images/nursing_profile.png'
                                              : 'assets/images/doctor_profile.png',
                                          width: 60,
                                          height: 60,
                                          circular: true,
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                '${_prefix(effectiveType)}${item['first_name'] ?? ''} ${item['last_name'] ?? ''}',
                                                style: const TextStyle(
                                                  fontFamily: 'Montserrat',
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.bold,
                                                  color: AppColors.primary,
                                                ),
                                              ),
                                              Text(
                                                '${item['qualification'] ?? ''} - ${item['speciality_name'] ?? ''}',
                                                style: const TextStyle(
                                                    fontSize: 12,
                                                    color: AppColors.lightBlue),
                                              ),
                                              Text(
                                                '${item['years_of_experience'] ?? ''} yrs exp | ${item['completion_ratio'] ?? '0'}%',
                                                style: const TextStyle(
                                                    fontSize: 11,
                                                    color: AppColors.greyDark),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    if (widget.providerType == 4) ...[
                                      Row(
                                        children: [
                                          if ((item['allow_video_consultation']
                                                      ?.toString() ??
                                                  '0') ==
                                              '1')
                                            Padding(
                                              padding: const EdgeInsets.only(
                                                  right: 12),
                                              child: Text(
                                                'Video: $curr ${item['video_consultation_fees'] ?? item['consulting_fees'] ?? 0}',
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                  color: AppColors.darkBlue,
                                                ),
                                              ),
                                            ),
                                          if ((item['allow_in_person_consultation']
                                                      ?.toString() ??
                                                  '0') ==
                                              '1')
                                            Text(
                                              'In-Person: $curr ${item['in_person_consultation_fees'] ?? 0}',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w600,
                                                color: AppColors.green,
                                              ),
                                            ),
                                        ],
                                      ),
                                      if ((item['institute_name']?.toString() ??
                                              '')
                                          .isNotEmpty)
                                        InkWell(
                                          onTap: () =>
                                              _showInstitutesForProfessional(
                                                  pTypeId, id),
                                          child: Padding(
                                            padding:
                                                const EdgeInsets.only(top: 4),
                                            child: Text(
                                              'Works At: ${item['institute_name']} (+${(int.tryParse(item['institute_linked_count']?.toString() ?? '1') ?? 1) - 1})',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: AppColors.lightBlue,
                                                decoration:
                                                    TextDecoration.underline,
                                              ),
                                            ),
                                          ),
                                        ),
                                    ] else
                                      Text(
                                        'Fee: $curr ${item['consulting_fees'] ?? 0}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.darkBlue,
                                        ),
                                      ),
                                    const SizedBox(height: 6),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          '$slotCount Slots Available',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: slotCount > 0
                                                ? AppColors.green
                                                : AppColors.red,
                                          ),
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
                                                    BookAppointmentScreen(
                                                  detailsBundle: {
                                                    'list_id': id,
                                                    'type':
                                                        widget.providerType,
                                                    'provider_type_id': pTypeId,
                                                    'hospital_list_id':
                                                        widget.hospitalListId,
                                                    'first_name':
                                                        item['first_name'],
                                                    'last_name':
                                                        item['last_name'],
                                                    'qualification':
                                                        item['qualification'],
                                                    'speciality':
                                                        item['speciality_name'],
                                                    'years_of_experience': item[
                                                        'years_of_experience'],
                                                    'consulting_fees':
                                                        item['consulting_fees'],
                                                    'street': item['street'],
                                                    'city': item['city'],
                                                    'region': item['region'],
                                                    'country': item['country'],
                                                    'countryId':
                                                        item['country_id'],
                                                    'nationalityId': natId,
                                                    'completion_ratio': item[
                                                        'completion_ratio'],
                                                    'gender': item['gender'],
                                                    'allow_video_consultation':
                                                        item[
                                                            'allow_video_consultation'],
                                                    'allow_in_person_consultation':
                                                        item[
                                                            'allow_in_person_consultation'],
                                                    'videoOrPersonSelected':
                                                        widget
                                                            .videoOrPersonSelected,
                                                  },
                                                  onNavigateDestination: widget
                                                      .onNavigateDestination,
                                                ),
                                              ),
                                            );
                                          },
                                          child:
                                              Text(s.get('lblBookAppointment')),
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
