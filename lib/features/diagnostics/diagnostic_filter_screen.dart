import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/app_preferences.dart';
import '../../core/widgets/common_widgets.dart';
import 'diagnostic_center_list_screen.dart';
import 'diagnostic_test_selection_screen.dart';

/// Exact port of `Fragment_Laboratory_Filter` (isImaging=false) and `Fragment_Imagine_Center_Filter` (isImaging=true).
class DiagnosticFilterScreen extends StatefulWidget {
  final bool isImaging;
  final List<int>? initialKeys;
  final List<String>? initialValues;
  final VoidCallback onMenuPressed;
  final void Function(String destination, {Map<String, dynamic>? args})
      onNavigateDestination;

  const DiagnosticFilterScreen({
    super.key,
    required this.isImaging,
    this.initialKeys,
    this.initialValues,
    required this.onMenuPressed,
    required this.onNavigateDestination,
  });

  @override
  State<DiagnosticFilterScreen> createState() => _DiagnosticFilterScreenState();
}

class _DiagnosticFilterScreenState extends State<DiagnosticFilterScreen> {
  final _nameCtrl = TextEditingController();
  List<Map<String, dynamic>> _regions = [];
  List<Map<String, dynamic>> _cities = [];

  int _selectedRegionId = 0;
  int _selectedCityId = 0;
  int _selectedRadius = 0;
  String _selectedDate = '';
  String _latitude = '';
  String _longitude = '';

  String get _prefix => widget.isImaging ? 'imaging' : 'laboratory';

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final todayStr = '${now.month}/${now.day}/${now.year}';
    final prefs = AppPreferences.instance;
    _selectedRegionId = prefs.getInt('${_prefix}_filter_selected_region_id', 0);
    _selectedCityId = prefs.getInt('${_prefix}_filter_selected_city_id', 0);
    _selectedRadius = prefs.getInt('${_prefix}_selected_radius', 0);
    final savedDate = prefs.getString('${_prefix}_selected_date', '');
    _selectedDate = savedDate.isEmpty ? todayStr : savedDate;

    // Reset if saved date is before today
    try {
      final parts = _selectedDate.split('/');
      if (parts.length == 3) {
        final d = DateTime(
            int.parse(parts[2]), int.parse(parts[0]), int.parse(parts[1]));
        final todayOnly = DateTime(now.year, now.month, now.day);
        if (d.isBefore(todayOnly)) _selectedDate = todayStr;
      }
    } catch (_) {}

    _loadRegions();
    _checkLocation();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _checkLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled && mounted) {
        final s = AppStrings.of(context);
        final open = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            content: Text(s.get('lblEnableGPS')),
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
        if (open == true) {
          await Geolocator.openLocationSettings();
        }
        return;
      }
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
      final res = await ApiClient.instance.get(
        ApiEndpoints.regionList,
        paramString: 'country_id=1',
      );
      if (!mounted) return;
      if (res is List) {
        setState(() {
          _regions = res.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        });
      }
      if (_selectedRegionId != 0) await _loadCities(_selectedRegionId);
    } catch (_) {}
  }

  Future<void> _loadCities(int regionId) async {
    try {
      final res = await ApiClient.instance.get(
        ApiEndpoints.cityList,
        paramString: 'region_id=$regionId',
      );
      if (!mounted) return;
      if (res is List) {
        setState(() {
          _cities = res.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        });
      }
    } catch (_) {}
  }

  Future<void> _applyFilter() async {
    final s = AppStrings.of(context);
    if (_selectedRegionId == 0) {
      showToast(context, s.get('lblPleaseSelectRegion'));
      return;
    }
    if (_selectedCityId == 0) {
      showToast(context, s.get('lblPleaseSelectCity'));
      return;
    }

    final prefs = AppPreferences.instance;
    await prefs.setInt('${_prefix}_filter_selected_region_id', _selectedRegionId);
    await prefs.setInt('${_prefix}_filter_selected_city_id', _selectedCityId);
    await prefs.setString('${_prefix}_selected_date', _selectedDate);
    await prefs.setInt('${_prefix}_selected_radius', _selectedRadius);
    if (_selectedRadius != 0) {
      await prefs.setString('${_prefix}_selected_latitude', _latitude);
      await prefs.setString('${_prefix}_selected_longitude', _longitude);
    } else {
      await prefs.remove('${_prefix}_selected_latitude');
      await prefs.remove('${_prefix}_selected_longitude');
    }

    final hasKeys = widget.initialKeys != null && widget.initialKeys!.isNotEmpty;
    if (!hasKeys) {
      await prefs.remove('${_prefix}_selected_radius');
    }
    if (!mounted) return;

    if (hasKeys) {
      Navigator.of(context).pop(true);
    } else {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => DiagnosticTestSelectionScreen(
            isImaging: widget.isImaging,
            onMenuPressed: widget.onMenuPressed,
            onNavigateDestination: widget.onNavigateDestination,
          ),
        ),
      );
    }
  }

  Future<void> _clearFilter() async {
    _nameCtrl.clear();
    setState(() {
      _selectedRegionId = 0;
      _selectedCityId = 0;
      _selectedRadius = 0;
    });
    final prefs = AppPreferences.instance;
    await prefs.setInt('${_prefix}_filter_selected_region_id', 0);
    await prefs.setInt('${_prefix}_filter_selected_city_id', 0);
    await prefs.remove('${_prefix}_selected_radius');
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DiagnosticCenterListScreen(
          isImaging: widget.isImaging,
          onMenuPressed: widget.onMenuPressed,
          onNavigateDestination: widget.onNavigateDestination,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final showRadius = widget.initialKeys != null;
    final title = widget.isImaging
        ? s.get('lblImagineCenterListTitle')
        : s.get('lblLaboratoryListTitle');

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          EvmAppHeader(
            title: title,
            onMenu: widget.onMenuPressed,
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
                      if (showRadius) ...[
                        const SizedBox(height: 12),
                        DropdownButtonFormField<int>(
                          value: _selectedRadius,
                          decoration: InputDecoration(
                            labelText: s.get('lblRadius'),
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10)),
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
