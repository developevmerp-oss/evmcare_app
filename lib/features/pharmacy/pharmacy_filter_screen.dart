import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/app_preferences.dart';
import '../../core/widgets/common_widgets.dart';

/// Exact port of Android `Fragment_Pharmacy_Filter.java`.
class PharmacyFilterScreen extends StatefulWidget {
  const PharmacyFilterScreen({super.key});

  @override
  State<PharmacyFilterScreen> createState() => _PharmacyFilterScreenState();
}

class _PharmacyFilterScreenState extends State<PharmacyFilterScreen> {
  final _nameCtrl = TextEditingController();
  final _radiusCtrl = TextEditingController();
  List<Map<String, dynamic>> _regions = [];
  List<Map<String, dynamic>> _cities = [];

  int _selectedRegionId = 0;
  int _selectedCityId = 0;
  int _selectedRadius = 0;
  String _selectedDate = '';
  String _latitude = '';
  String _longitude = '';

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDate = '${now.month}/${now.day}/${now.year}';
    final saved = AppPreferences.instance.getJsonMap('pharmacy_data');
    if (saved != null) {
      _nameCtrl.text = saved['store_name']?.toString() ?? '';
      _selectedRegionId =
          int.tryParse(saved['region_id']?.toString() ?? '0') ?? 0;
      _selectedCityId = int.tryParse(saved['city_id']?.toString() ?? '0') ?? 0;
      _selectedRadius =
          int.tryParse(saved['pharmacy_selected_radius']?.toString() ?? '0') ??
              0;
      final r = saved['radius']?.toString() ?? '';
      if (r.isNotEmpty) _radiusCtrl.text = r;
      if ((saved['date']?.toString() ?? '').isNotEmpty) {
        _selectedDate = saved['date'].toString();
      }
      _latitude = saved['latitude']?.toString() ?? '';
      _longitude = saved['longitude']?.toString() ?? '';
    }
    _loadRegions();
    _fetchLocation();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _radiusCtrl.dispose();
    super.dispose();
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
        _latitude = pos.latitude.toString();
        _longitude = pos.longitude.toString();
      }
    } catch (_) {}
  }

  Future<void> _loadRegions() async {
    try {
      final res = await ApiClient.instance
          .get(ApiEndpoints.regionList, paramString: 'country_id=1');
      if (!mounted) return;
      if (res is List) {
        setState(() {
          _regions = res.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        });
      }
      if (_selectedRegionId != 0) _loadCities(_selectedRegionId);
    } catch (_) {}
  }

  Future<void> _loadCities(int regionId) async {
    try {
      final res = await ApiClient.instance
          .get(ApiEndpoints.cityList, paramString: 'region_id=$regionId');
      if (!mounted) return;
      if (res is List) {
        setState(() {
          _cities = res.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        });
      }
    } catch (_) {}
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
                        value: _regions.any((r) =>
                                int.tryParse(r['id']?.toString() ?? '0') ==
                                _selectedRegionId)
                            ? _selectedRegionId
                            : 0,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: s.get('lblSelectRegion'),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                        items: [
                          DropdownMenuItem(
                              value: 0, child: Text(s.get('lblSelectRegion'))),
                          ..._regions.map((r) => DropdownMenuItem(
                                value:
                                    int.tryParse(r['id']?.toString() ?? '0') ??
                                        0,
                                child: Text(r['name']?.toString() ?? ''),
                              )),
                        ],
                        onChanged: (v) {
                          setState(() {
                            _selectedRegionId = v ?? 0;
                            _selectedCityId = 0;
                            _cities = [];
                          });
                          if (_selectedRegionId != 0) {
                            _loadCities(_selectedRegionId);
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
                        trailing: Text(_selectedDate,
                            style:
                                const TextStyle(fontWeight: FontWeight.bold)),
                        onTap: () async {
                          final now = DateTime.now();
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: now,
                            firstDate: DateTime(now.year, now.month, now.day),
                            lastDate: DateTime(now.year + 2),
                          );
                          if (picked != null && mounted) {
                            setState(() {
                              _selectedDate =
                                  '${picked.month}/${picked.day}/${picked.year}';
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () async {
                                await AppPreferences.instance
                                    .remove('pharmacy_data');
                                if (mounted) Navigator.of(context).pop(true);
                              },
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
                              onPressed: () async {
                                await AppPreferences.instance
                                    .setJsonMap('pharmacy_data', {
                                  'store_name': _nameCtrl.text.trim(),
                                  'country_id': 1,
                                  'region_id': _selectedRegionId,
                                  'city_id': _selectedCityId,
                                  'date': _selectedDate,
                                  'pharmacy_selected_radius': _selectedRadius,
                                  'latitude': _latitude,
                                  'longitude': _longitude,
                                  if (_radiusCtrl.text.trim().isNotEmpty)
                                    'radius':
                                        int.tryParse(_radiusCtrl.text.trim()) ??
                                            0,
                                });
                                if (mounted) Navigator.of(context).pop(true);
                              },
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
