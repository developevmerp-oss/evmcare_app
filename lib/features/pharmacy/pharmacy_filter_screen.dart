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
  List<Map<String, dynamic>> _regions = [];
  List<Map<String, dynamic>> _cities = [];

  int _selectedRegionId = 0;
  int _selectedCityId = 0;
  int _selectedRadius = 0;
  String _latitude = '';
  String _longitude = '';

  @override
  void initState() {
    super.initState();
    final saved = AppPreferences.instance.getJsonMap('pharmacy_data');
    if (saved != null) {
      _nameCtrl.text = saved['store_name']?.toString() ?? '';
      _selectedRegionId =
          int.tryParse(saved['region_id']?.toString() ?? '0') ?? 0;
      _selectedCityId = int.tryParse(saved['city_id']?.toString() ?? '0') ?? 0;
      _selectedRadius =
          int.tryParse(saved['pharmacy_selected_radius']?.toString() ?? '0') ??
              0;
      _latitude = saved['latitude']?.toString() ?? '';
      _longitude = saved['longitude']?.toString() ?? '';
    }
    _loadRegions();
    _fetchLocation();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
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
                title: s.get('lblFilters'),
                onBack: () => Navigator.of(context).pop(false),
                rightText: s.get('lblClearFilter'),
                onRightText: () async {
                  await AppPreferences.instance.remove('pharmacy_data');
                  if (mounted) Navigator.of(context).pop(true);
                },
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
                      _sectionLabel(s.get('lblSelectRegion')),
                      DropdownButtonFormField<int>(
                        value: _regions.any((r) =>
                                int.tryParse(r['id']?.toString() ?? '0') ==
                                _selectedRegionId)
                            ? _selectedRegionId
                            : 0,
                        isExpanded: true,
                        decoration: evmRoundedInputDecoration(
                          hint: s.get('lblSelectRegion'),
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
                      _sectionLabel(s.get('lblRadius')),
                      DropdownButtonFormField<int>(
                        value: _selectedRadius,
                        decoration: evmRoundedInputDecoration(
                          hint: s.get('lblRadius'),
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
                        onChanged: (v) =>
                            setState(() => _selectedRadius = v ?? 0),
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
                    onPressed: () async {
                      await AppPreferences.instance.setJsonMap('pharmacy_data', {
                        'store_name': _nameCtrl.text.trim(),
                        'country_id': 1,
                        'region_id': _selectedRegionId,
                        'city_id': _selectedCityId,
                        'pharmacy_selected_radius': _selectedRadius,
                        'latitude': _latitude,
                        'longitude': _longitude,
                      });
                      if (mounted) Navigator.of(context).pop(true);
                    },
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
