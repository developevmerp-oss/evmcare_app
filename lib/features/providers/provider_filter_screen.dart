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

  List<Map<String, dynamic>> _cities = [];
  List<Map<String, dynamic>> _specialities = [];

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
        ApiClient.instance.get(
          ApiEndpoints.countryListByCity,
          paramString: 'country_id=1',
        ),
        ApiClient.instance.get(ApiEndpoints.specialityList),
      ]);
      if (!mounted) return;
      setState(() {
        if (results[0] is List) {
          _cities = (results[0] as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
        }
        if (results[1] is List) {
          _specialities = (results[1] as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
        }
      });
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
      'country_id': 1,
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
