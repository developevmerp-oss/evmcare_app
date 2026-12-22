import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/app_preferences.dart';
import '../../core/utils/date_time_utils.dart';
import '../../core/widgets/common_widgets.dart';
import 'diagnostic_test_selection_screen.dart';

/// Exact port of `Fragment_Laboratory_Filter` (isImaging=false) and `Fragment_Imagine_Center_Filter` (isImaging=true).
class DiagnosticFilterScreen extends StatefulWidget {
  final bool isImaging;
  final List<int>? initialKeys;
  final List<String>? initialValues;
  final bool fromCenterList;
  final VoidCallback onMenuPressed;
  final VoidCallback? onBack;
  final void Function(String destination, {Map<String, dynamic>? args})
      onNavigateDestination;

  const DiagnosticFilterScreen({
    super.key,
    required this.isImaging,
    this.initialKeys,
    this.initialValues,
    this.fromCenterList = false,
    required this.onMenuPressed,
    this.onBack,
    required this.onNavigateDestination,
  });

  @override
  State<DiagnosticFilterScreen> createState() => _DiagnosticFilterScreenState();
}

class _DiagnosticFilterScreenState extends State<DiagnosticFilterScreen> {
  static List<Map<String, dynamic>>? _regionsCache;
  static final Map<int, List<Map<String, dynamic>>> _citiesCache = {};

  List<Map<String, dynamic>> _regions = [];
  List<Map<String, dynamic>> _cities = [];

  int _selectedRegionId = 0;
  int _selectedCityId = 0;
  int _selectedRadius = 0;
  String _selectedDate = '';
  String _latitude = '';
  String _longitude = '';
  bool _loadingRegions = false;
  bool _loadingCities = false;
  int _citiesEpoch = 0;

  String get _prefix => widget.isImaging ? 'imaging' : 'laboratory';

  @override
  void initState() {
    super.initState();
    final now = DateTimeUtils.currentEatNow();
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
    if (_selectedRegionId != 0) {
      _loadCities(_selectedRegionId);
    }
    _checkLocation();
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
    final cached = _regionsCache;
    if (cached != null) {
      setState(() {
        _regions = cached;
        _loadingRegions = false;
      });
      return;
    }

    setState(() => _loadingRegions = true);
    try {
      final res = await ApiClient.instance.get(
        ApiEndpoints.regionList,
        paramString: 'country_id=1',
      );
      if (!mounted) return;
      if (res is List) {
        final parsed =
            res.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _regionsCache = parsed;
        setState(() {
          _regions = parsed;
          _loadingRegions = false;
        });
      } else {
        setState(() => _loadingRegions = false);
      }
    } catch (_) {
      if (mounted) setState(() => _loadingRegions = false);
    }
  }

  Future<void> _loadCities(int regionId) async {
    final epoch = ++_citiesEpoch;
    final cached = _citiesCache[regionId];
    if (cached != null) {
      setState(() {
        _cities = cached;
        _loadingCities = false;
      });
      return;
    }

    setState(() => _loadingCities = true);
    try {
      final res = await ApiClient.instance.get(
        ApiEndpoints.cityList,
        paramString: 'region_id=$regionId',
      );
      if (!mounted || epoch != _citiesEpoch) return;
      if (res is List) {
        final parsed =
            res.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _citiesCache[regionId] = parsed;
        setState(() {
          _cities = parsed;
          _loadingCities = false;
        });
      } else {
        setState(() => _loadingCities = false);
      }
    } catch (_) {
      if (mounted && epoch == _citiesEpoch) {
        setState(() => _loadingCities = false);
      }
    }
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
    final shouldPopToList = widget.fromCenterList || hasKeys;
    if (!shouldPopToList) {
      await prefs.remove('${_prefix}_selected_radius');
    }
    if (!mounted) return;

    if (shouldPopToList) {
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
    final hasKeys = widget.initialKeys != null && widget.initialKeys!.isNotEmpty;
    final title = widget.isImaging
        ? s.get('lblFilterImagineCenter')
        : s.get('lblFilterLaboratory');

    return Scaffold(
      backgroundColor: AppColors.white,
      body: Stack(
        children: [
          const EvmPlusRedWatermark(),
          Column(
            children: [
              EvmAppHeader(
                title: title,
                onMenu: widget.onMenuPressed,
                onBack: widget.onBack,
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    MediaQuery.sizeOf(context).width < 360 ? 14 : 16,
                    16,
                    MediaQuery.sizeOf(context).width < 360 ? 14 : 16,
                    20,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _sectionLabel(s.get('lblSelectRegion')),
                      DropdownButtonFormField<int>(
                        key: ValueKey('region-${_regions.length}-$_loadingRegions'),
                        value: _regions.any((r) =>
                                int.tryParse(r['id']?.toString() ?? '0') ==
                                _selectedRegionId)
                            ? _selectedRegionId
                            : 0,
                        isExpanded: true,
                        decoration: evmRoundedInputDecoration(
                          hint: s.get('lblSelectRegion'),
                          suffixIcon: _loadingRegions
                              ? const Padding(
                                  padding: EdgeInsets.all(12),
                                  child: SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.blue,
                                    ),
                                  ),
                                )
                              : null,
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
                        onChanged: _loadingRegions
                            ? null
                            : (v) {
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
                        key: ValueKey('city-$_selectedRegionId-${_cities.length}-$_loadingCities'),
                        value: _cities.any((c) =>
                                int.tryParse(c['id']?.toString() ?? '0') ==
                                _selectedCityId)
                            ? _selectedCityId
                            : 0,
                        isExpanded: true,
                        decoration: evmRoundedInputDecoration(
                          hint: s.get('lblSelectCity'),
                          suffixIcon: _loadingCities
                              ? const Padding(
                                  padding: EdgeInsets.all(12),
                                  child: SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.blue,
                                    ),
                                  ),
                                )
                              : null,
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
                        onChanged: _loadingCities
                            ? null
                            : (v) => setState(() => _selectedCityId = v ?? 0),
                      ),
                      if (hasKeys) ...[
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
                      const SizedBox(height: 14),
                      _sectionLabel(s.get('lblSelectDate')),
                      InkWell(
                        onTap: () async {
                          final now = DateTimeUtils.currentEatNow();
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
                    text: widget.isImaging
                        ? s.get('lblSearchAvailableImageScans')
                        : s.get('lblSearchAvailableTests'),
                    trailing: const Icon(Icons.arrow_forward,
                        color: Colors.white, size: 18),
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
