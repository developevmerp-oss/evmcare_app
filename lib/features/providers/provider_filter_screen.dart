import 'package:flutter/material.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/app_preferences.dart';
import '../../core/utils/date_time_utils.dart';
import '../../core/widgets/common_widgets.dart';

/// Exact port of `Fragment_Doctor_Filter`, `Fragment_Physician_Filter`, and `Fragment_Nursing_Filter`.
class ProviderFilterScreen extends StatefulWidget {
  final int providerType; // 1=Doctor, 2=Physician, 3=Nursing
  const ProviderFilterScreen({super.key, required this.providerType});

  @override
  State<ProviderFilterScreen> createState() => _ProviderFilterScreenState();
}

class _ProviderFilterScreenState extends State<ProviderFilterScreen> {
  final _nameCtrl = TextEditingController();

  List<Map<String, dynamic>> _countries = [];
  List<Map<String, dynamic>> _cities = [];
  List<Map<String, dynamic>> _specialities = [];

  int _selectedCountryId = 1;
  int _selectedCityId = 0;
  int _selectedSpecialityId = 0;
  int _selectedGender = 0; // 0=Any, 1=Male, 2=Female
  String _selectedDate = '';

  String get _prefKey {
    switch (widget.providerType) {
      case 2:
        return 'physician_data';
      case 3:
        return 'nursing_data';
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

  @override
  void initState() {
    super.initState();
    _selectedDate = DateTimeUtils.currentEatDateMDY();
    _restoreSavedFilters();
    _loadMasterLists();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  void _restoreSavedFilters() {
    final saved = AppPreferences.instance.getJsonMap(_prefKey);
    if (saved == null) return;
    _nameCtrl.text = saved[_nameKey]?.toString() ?? '';
    final cid = int.tryParse(saved['country_id']?.toString() ?? '1') ?? 1;
    _selectedCountryId = cid > 0 ? cid : 1;
    _selectedCityId = int.tryParse(saved['city_id']?.toString() ?? '0') ?? 0;
    _selectedSpecialityId =
        int.tryParse(saved['speciality_id']?.toString() ?? '0') ?? 0;
    _selectedGender = int.tryParse(
            (saved['Gender'] ?? saved['gender'])?.toString() ?? '0') ??
        0;
    final d = saved['date']?.toString() ?? '';
    if (d.isNotEmpty) _selectedDate = d;
  }

  Future<void> _loadMasterLists() async {
    try {
      final results = await Future.wait([
        ApiClient.instance.get(ApiEndpoints.countryList),
        ApiClient.instance.get(
          ApiEndpoints.countryListByCity,
          paramString: 'country_id=$_selectedCountryId',
        ),
        ApiClient.instance.get(ApiEndpoints.specialityList),
      ]);
      if (!mounted) return;
      setState(() {
        if (results[0] is List) {
          _countries = (results[0] as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
        }
        if (results[1] is List) {
          _cities = (results[1] as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
        }
        if (results[2] is List) {
          _specialities = (results[2] as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
        }
      });
    } catch (_) {}
  }

  Future<void> _onCountryChanged(int countryId) async {
    setState(() {
      _selectedCountryId = countryId;
      _selectedCityId = 0;
      _cities = [];
    });
    if (countryId == 0) return;
    try {
      final res = await ApiClient.instance.get(
        ApiEndpoints.countryListByCity,
        paramString: 'country_id=$countryId',
      );
      if (!mounted) return;
      if (res is List) {
        setState(() {
          _cities = res.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        });
      }
    } catch (_) {}
  }

  Future<void> _pickDate() async {
    final now = DateTimeUtils.currentEatNow();
    final picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 2),
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedDate = '${picked.month}/${picked.day}/${picked.year}';
      });
    }
  }

  Future<void> _applyFilter() async {
    final map = <String, dynamic>{
      _nameKey: _nameCtrl.text.trim(),
      'country_id': _selectedCountryId,
      'region_id': 0,
      'city_id': _selectedCityId,
      'speciality_id': _selectedSpecialityId,
      'Gender': _selectedGender,
      'gender': _selectedGender,
      'date': _selectedDate,
      if (widget.providerType == 2) 'status': 1,
    };
    await AppPreferences.instance.setJsonMap(_prefKey, map);
    if (mounted) Navigator.of(context).pop(true);
  }

  Future<void> _clearFilter() async {
    await AppPreferences.instance.remove(_prefKey);
    if (mounted) Navigator.of(context).pop(true);
  }

  Widget _sectionLabel(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(
          text,
          style: const TextStyle(
            fontFamily: 'Montserrat',
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.black,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Scaffold(
      backgroundColor: AppColors.white,
      body: Stack(
        children: [
          const EvmPlusRedWatermark(),
          Column(
            children: [
              EvmAppHeader(
                title: widget.providerType == 2
                    ? s.get('lblFilterPhysician')
                    : (widget.providerType == 3
                        ? s.get('lblFilterNursing')
                        : s.get('lblFilterDoctor')),
                onBack: () => Navigator.of(context).pop(false),
                rightText: s.get('lblClearFilter'),
                onRightText: _clearFilter,
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _sectionLabel(s.get('lblSearchByName')),
                      TextField(
                        controller: _nameCtrl,
                        decoration: evmRoundedInputDecoration(
                          hint: s.get('lblSearchByName'),
                        ),
                      ),
                      const SizedBox(height: 14),
                      _sectionLabel(s.get('lblCountry')),
                      DropdownButtonFormField<int>(
                        value: _countries.any((c) =>
                                int.tryParse(c['id']?.toString() ?? '0') ==
                                _selectedCountryId)
                            ? _selectedCountryId
                            : 0,
                        isExpanded: true,
                        decoration: evmRoundedInputDecoration(
                          hint: s.get('lblSelectCountry'),
                        ),
                        items: [
                          DropdownMenuItem(
                              value: 0, child: Text(s.get('lblSelectCountry'))),
                          ..._countries.map((c) => DropdownMenuItem(
                                value:
                                    int.tryParse(c['id']?.toString() ?? '0') ??
                                        0,
                                child: Text(c['name']?.toString() ?? ''),
                              )),
                        ],
                        onChanged: (v) => _onCountryChanged(v ?? 0),
                      ),
                      const SizedBox(height: 14),
                      _sectionLabel(s.get('lblSelectCity')),
                      DropdownButtonFormField<int>(
                        value: _cities.any((c) =>
                                int.tryParse(c['id']?.toString() ?? '0') ==
                                _selectedCityId)
                            ? _selectedCityId
                            : 0,
                        isExpanded: true,
                        decoration: evmRoundedInputDecoration(
                          hint: s.get('lblSelectCity'),
                        ),
                        items: [
                          DropdownMenuItem(
                              value: 0, child: Text(s.get('lblSelectCity'))),
                          ..._cities.map((c) => DropdownMenuItem(
                                value:
                                    int.tryParse(c['id']?.toString() ?? '0') ??
                                        0,
                                child: Text(c['name']?.toString() ?? ''),
                              )),
                        ],
                        onChanged: (v) =>
                            setState(() => _selectedCityId = v ?? 0),
                      ),
                      const SizedBox(height: 14),
                      _sectionLabel(s.get('lblSelectSpeciality')),
                      DropdownButtonFormField<int>(
                        value: _specialities.any((c) =>
                                int.tryParse(c['id']?.toString() ?? '0') ==
                                _selectedSpecialityId)
                            ? _selectedSpecialityId
                            : 0,
                        isExpanded: true,
                        decoration: evmRoundedInputDecoration(
                          hint: s.get('lblSelectSpeciality'),
                        ),
                        items: [
                          DropdownMenuItem(
                              value: 0,
                              child: Text(s.get('lblSelectSpeciality'))),
                          ..._specialities.map((c) => DropdownMenuItem(
                                value:
                                    int.tryParse(c['id']?.toString() ?? '0') ??
                                        0,
                                child: Text(c['name']?.toString() ?? ''),
                              )),
                        ],
                        onChanged: (v) =>
                            setState(() => _selectedSpecialityId = v ?? 0),
                      ),
                      const SizedBox(height: 14),
                      _sectionLabel(s.get('lblGender')),
                      DropdownButtonFormField<int>(
                        value: _selectedGender,
                        decoration: evmRoundedInputDecoration(
                          hint: s.get('lblGender'),
                        ),
                        items: [
                          DropdownMenuItem(value: 0, child: Text(s.get('lblAny'))),
                          DropdownMenuItem(
                              value: 1, child: Text(s.get('lblMale'))),
                          DropdownMenuItem(
                              value: 2, child: Text(s.get('lblFemale'))),
                        ],
                        onChanged: (v) =>
                            setState(() => _selectedGender = v ?? 0),
                      ),
                      const SizedBox(height: 14),
                      _sectionLabel(s.get('lblSelectDate')),
                      InkWell(
                        onTap: _pickDate,
                        borderRadius: BorderRadius.circular(11),
                        child: InputDecorator(
                          decoration: evmRoundedInputDecoration(
                            hint: s.get('lblSelectDate'),
                            suffixIcon: const Icon(
                              Icons.calendar_today,
                              size: 18,
                              color: AppColors.blue,
                            ),
                          ),
                          child: Text(
                            _selectedDate,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              color: AppColors.black,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: EvmGradientButton(
                    text: s.get('lblApplyFilter'),
                    onPressed: _applyFilter,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
