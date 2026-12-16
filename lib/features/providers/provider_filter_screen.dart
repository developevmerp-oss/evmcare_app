import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/app_preferences.dart';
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
  final _radiusCtrl = TextEditingController();

  List<Map<String, dynamic>> _countries = [];
  List<Map<String, dynamic>> _cities = [];
  List<Map<String, dynamic>> _specialities = [];

  int _selectedCountryId = 0;
  int _selectedCityId = 0;
  int _selectedSpecialityId = 0;
  int _selectedGender = 0; // 0=Any, 1=Male, 2=Female
  bool _isOnline = false;
  bool _isInPerson = false;
  String _selectedDate = '';
  String _latitude = '';
  String _longitude = '';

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
    final now = DateTime.now();
    _selectedDate = '${now.month}/${now.day}/${now.year}';
    _restoreSavedFilters();
    _loadMasterLists();
    _fetchLocation();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _radiusCtrl.dispose();
    super.dispose();
  }

  void _restoreSavedFilters() {
    final saved = AppPreferences.instance.getJsonMap(_prefKey);
    if (saved == null) return;
    _nameCtrl.text = saved[_nameKey]?.toString() ?? '';
    _selectedCountryId =
        int.tryParse(saved['country_id']?.toString() ?? '0') ?? 0;
    _selectedCityId = int.tryParse(saved['city_id']?.toString() ?? '0') ?? 0;
    _selectedSpecialityId =
        int.tryParse(saved['speciality_id']?.toString() ?? '0') ?? 0;
    _selectedGender = int.tryParse(
            (saved['Gender'] ?? saved['gender'])?.toString() ?? '0') ??
        0;
    final d = saved['date']?.toString() ?? '';
    if (d.isNotEmpty) _selectedDate = d;
    final r = saved['radius']?.toString() ?? '';
    if (r.isNotEmpty && r != '0') _radiusCtrl.text = r;
    _latitude = saved['latitude']?.toString() ?? '';
    _longitude = saved['longitude']?.toString() ?? '';
  }

  Future<void> _fetchLocation() async {
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.whileInUse ||
          perm == LocationPermission.always) {
        final pos = await Geolocator.getLastKnownPosition() ??
            await Geolocator.getCurrentPosition();
        if (mounted) {
          _latitude = pos.latitude.toString();
          _longitude = pos.longitude.toString();
        }
      }
    } catch (_) {}
  }

  Future<void> _loadMasterLists() async {
    try {
      final results = await Future.wait([
        ApiClient.instance.get(ApiEndpoints.countryList),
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
          _specialities = (results[1] as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
        }
      });
      if (_selectedCountryId != 0) {
        await _loadCities(_selectedCountryId);
      }
    } catch (_) {}
  }

  Future<void> _loadCities(int countryId) async {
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
    final now = DateTime.now();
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
      'latitude': _latitude,
      'longitude': _longitude,
      'Gender': _selectedGender,
      'gender': _selectedGender,
      'date': _selectedDate,
      if (widget.providerType == 2) 'status': 1,
    };
    final r = int.tryParse(_radiusCtrl.text.trim());
    if (r != null && r > 0) {
      map['radius'] = r;
    }
    await AppPreferences.instance.setJsonMap(_prefKey, map);
    if (mounted) Navigator.of(context).pop(true);
  }

  Future<void> _clearFilter() async {
    await AppPreferences.instance.remove(_prefKey);
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          EvmAppHeader(
            title: s.get('lblFilters'),
            onBack: () => Navigator.of(context).pop(false),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Card(
                color: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _nameCtrl,
                        decoration: InputDecoration(
                          labelText: s.get('lblSearchByName'),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<int>(
                        value: _countries.any((c) =>
                                int.tryParse(c['id']?.toString() ?? '0') ==
                                _selectedCountryId)
                            ? _selectedCountryId
                            : 0,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: s.get('lblSelectCountry'),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10)),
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
                        onChanged: (v) {
                          setState(() {
                            _selectedCountryId = v ?? 0;
                            _selectedCityId = 0;
                            _cities = [];
                          });
                          if (_selectedCountryId != 0) {
                            _loadCities(_selectedCountryId);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<int>(
                        value: _cities.any((c) =>
                                int.tryParse(c['id']?.toString() ?? '0') ==
                                _selectedCityId)
                            ? _selectedCityId
                            : 0,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: s.get('lblSelectCity'),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10)),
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
                      const SizedBox(height: 12),
                      DropdownButtonFormField<int>(
                        value: _specialities.any((c) =>
                                int.tryParse(c['id']?.toString() ?? '0') ==
                                _selectedSpecialityId)
                            ? _selectedSpecialityId
                            : 0,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: s.get('lblSelectSpeciality'),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10)),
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
                      const SizedBox(height: 12),
                      DropdownButtonFormField<int>(
                        value: _selectedGender,
                        decoration: InputDecoration(
                          labelText: s.get('lblGender'),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10)),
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
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              value: _isOnline,
                              title: Text(s.get('RBOnline')),
                              onChanged: (v) => setState(() {
                                _isOnline = v ?? false;
                                if (_isOnline) _isInPerson = false;
                              }),
                            ),
                          ),
                          Expanded(
                            child: CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              value: _isInPerson,
                              title: Text(s.get('lblInPerson')),
                              onChanged: (v) => setState(() {
                                _isInPerson = v ?? false;
                                if (_isInPerson) _isOnline = false;
                              }),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _radiusCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: s.get('lblRadius'),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                      const SizedBox(height: 12),
                      ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                          side: const BorderSide(color: AppColors.grey),
                        ),
                        title: Text(s.get('lblSelectDate')),
                        trailing: Text(
                          _selectedDate,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppColors.darkBlue,
                          ),
                        ),
                        onTap: _pickDate,
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: _clearFilter,
                              child: Text(s.get('lblClearFilter')),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.darkBlue,
                                foregroundColor: Colors.white,
                              ),
                              onPressed: _applyFilter,
                              child: Text(s.get('lblApplyFilter')),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
