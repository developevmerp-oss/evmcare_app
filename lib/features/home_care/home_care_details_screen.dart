import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/widgets/common_widgets.dart';
import '../booking/book_appointment_screen.dart';
import '../providers/provider_list_screen.dart';
import 'home_care_package_screen.dart';

/// Exact port of Android `Fragment_Home_Care_Details.java` (used by both Hospital type=6 and HomeCare type=7).
class HomeCareDetailsScreen extends StatefulWidget {
  final Map<String, dynamic> detailsBundle;
  final void Function(String destination, {Map<String, dynamic>? args})
      onNavigateDestination;

  const HomeCareDetailsScreen({
    super.key,
    required this.detailsBundle,
    required this.onNavigateDestination,
  });

  @override
  State<HomeCareDetailsScreen> createState() => _HomeCareDetailsScreenState();
}

class _HomeCareDetailsScreenState extends State<HomeCareDetailsScreen> {
  Map<String, dynamic>? _detail;
  Map<String, dynamic>? _stats;
  bool _loading = true;
  GoogleMapController? _mapController;

  int get _id => int.tryParse(widget.detailsBundle['id']?.toString() ?? '0') ?? 0;
  int get _type =>
      int.tryParse(widget.detailsBundle['type']?.toString() ?? '7') ?? 7;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final results = await Future.wait([
        ApiClient.instance.post(ApiEndpoints.homeCareDetails, body: {'id': _id}),
        ApiClient.instance.post(ApiEndpoints.homeCareState, body: {'id': _id}),
      ]);
      if (!mounted) return;
      setState(() {
        if (results[0] is Map && results[0]['obj'] is Map) {
          _detail = Map<String, dynamic>.from(results[0]['obj'] as Map);
        }
        if (results[1] is Map && results[1]['obj'] is Map) {
          _stats = Map<String, dynamic>.from(results[1]['obj'] as Map);
        }
      });
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _mapController?.dispose();
    super.dispose();
  }

  void _openExternalMap({
    required double lat,
    required double lng,
    required bool hasExact,
    required String address,
  }) {
    final query = hasExact ? '$lat,$lng' : Uri.encodeComponent(address);
    launchUrl(
      Uri.parse('https://maps.google.com/?q=$query'),
      mode: LaunchMode.externalApplication,
    );
  }

  ({double lat, double lng, bool hasExact}) _resolveCoords() {
    final geo = (_detail?['geo_location'] ??
            widget.detailsBundle['geo_location'] ??
            '')
        .toString()
        .trim();
    if (geo.isNotEmpty && geo != 'null' && geo.contains(',')) {
      final parts = geo.split(',');
      if (parts.length >= 2) {
        final la = double.tryParse(parts[0].trim());
        final ln = double.tryParse(parts[1].trim());
        if (la != null && ln != null && (la != 0 || ln != 0)) {
          return (lat: la, lng: ln, hasExact: true);
        }
      }
    }
    final la = double.tryParse(
        (_detail?['latitude'] ?? widget.detailsBundle['latitude'] ?? '')
            .toString());
    final ln = double.tryParse(
        (_detail?['longitude'] ?? widget.detailsBundle['longitude'] ?? '')
            .toString());
    if (la != null && ln != null && (la != 0 || ln != 0)) {
      return (lat: la, lng: ln, hasExact: true);
    }
    // Default to Addis Ababa when coordinates are not set on the institute.
    return (lat: 9.0320, lng: 38.7469, hasExact: false);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final b = widget.detailsBundle;
    final isSmall = MediaQuery.sizeOf(context).width < 360;
    final coords = _resolveCoords();
    final mapTarget = LatLng(coords.lat, coords.lng);
    final name = _detail?['institute_name']?.toString() ??
        b['name']?.toString() ??
        '';
    final address = _detail != null
        ? [
            _detail!['street'],
            _detail!['city'],
            _detail!['region'],
            _detail!['country'],
          ]
            .where((e) =>
                e != null && e.toString().isNotEmpty && e.toString() != 'null')
            .join(', ')
        : (b['address']?.toString() ?? '');
    final mobile = _detail?['mobile']?.toString() ?? b['mobile']?.toString() ?? '';
    final email = _detail?['email']?.toString() ?? b['email']?.toString() ?? '';
    final subType = (_detail?['institute_subtype_name'] ?? b['institute_subtype_name'])
            ?.toString() ??
        '';
    final rawSpecs = _detail?['institute_specialities'] ?? b['speciality'];
    final specList = rawSpecs is List
        ? rawSpecs
            .map((e) =>
                (e is Map ? (e['display_name'] ?? e['name']) : e)?.toString() ??
                '')
            .where((t) => t.isNotEmpty && t != 'null')
            .toList()
        : (rawSpecs != null &&
                rawSpecs.toString().isNotEmpty &&
                rawSpecs.toString() != 'null')
            ? rawSpecs
                .toString()
                .split(',')
                .map((e) => e.trim())
                .where((e) => e.isNotEmpty)
                .toList()
            : <String>[];
    final countPrimary = _type == 6
        ? (b['completed_appointments_count'] ??
                _stats?['total_appointments_count'] ??
                0)
            .toString()
        : (b['completed_home_visits_count'] ??
                _stats?['total_home_visits_count'] ??
                0)
            .toString();
    final countPatients = (b['patients_treated_count'] ??
            _stats?['patients_treated_count'] ??
            0)
        .toString();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          const EvmPlusRedWatermark(),
          Column(
            children: [
              EvmAppHeader(
                title: _type == 6
                    ? s.get('lblHospitalsClinics')
                    : s.get('lblHomeCareDetails'),
                onBack: () => Navigator.of(context).pop(),
              ),
              Expanded(
                child: _loading && _detail == null
                    ? Padding(
                        padding: EdgeInsets.all(isSmall ? 12 : 14),
                        child: EvmShimmerList(
                          count: 3,
                          height: isSmall ? 96 : 112,
                        ),
                      )
                    : SingleChildScrollView(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      EvmCard(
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
                                      endpoint: ApiEndpoints.homeCareProfilePic,
                                      queryParams: {
                                        'userId': _id,
                                        'docType': 'InstitutePic',
                                      },
                                      placeholderAsset: _type == 6
                                          ? 'assets/images/hospital_default_profile_image.png'
                                          : 'assets/images/homecare_default_profile_image.png',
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
                                color: AppColors.cardStroke,
                              ),
                              Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      name,
                                      style: const TextStyle(
                                        fontFamily: 'Montserrat',
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.blue,
                                      ),
                                    ),
                                    if (subType.isNotEmpty &&
                                        subType != 'null') ...[
                                      const SizedBox(height: 3),
                                      Text(
                                        subType,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: AppColors.lightBlue,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                    if (specList.isNotEmpty) ...[
                                      const SizedBox(height: 8),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 6,
                                        children: specList
                                            .map((sp) => Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                      horizontal: 10,
                                                      vertical: 4),
                                                  decoration: BoxDecoration(
                                                    color: const Color(
                                                        0xFFEAF3FA),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            10),
                                                  ),
                                                  child: Text(
                                                    sp,
                                                    style: const TextStyle(
                                                      fontSize: 11.5,
                                                      color: AppColors.blue,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                    ),
                                                  ),
                                                ))
                                            .toList(),
                                      ),
                                    ],
                                    if (mobile.isNotEmpty &&
                                        mobile != 'null') ...[
                                      const SizedBox(height: 12),
                                      Row(
                                        children: [
                                          const CircleIconBadge(
                                            icon: Icons.call,
                                            size: 24,
                                            iconSize: 13,
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              mobile,
                                              style: const TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w600,
                                                color: AppColors.black,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                    if (email.isNotEmpty &&
                                        email != 'null') ...[
                                      const SizedBox(height: 8),
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const CircleIconBadge(
                                            icon: Icons.email_outlined,
                                            size: 24,
                                            iconSize: 13,
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              email,
                                              style: const TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w600,
                                                color: AppColors.black,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                    if (address.isNotEmpty) ...[
                                      const SizedBox(height: 10),
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const CircleIconBadge(
                                            icon: Icons.location_on,
                                            size: 24,
                                            iconSize: 13,
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              address,
                                              style: const TextStyle(
                                                fontSize: 12.5,
                                                color: AppColors.greyDark,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 10),
                                      Container(
                                        height: isSmall ? 165 : 195,
                                        foregroundDecoration: BoxDecoration(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          border: Border.all(
                                            color: AppColors.blueLightStroke,
                                            width: 1,
                                          ),
                                        ),
                                        child: ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          child: Stack(
                                          children: [
                                            GoogleMap(
                                              key: ValueKey(
                                                  'map-${coords.lat}-${coords.lng}'),
                                              onMapCreated: (c) =>
                                                  _mapController = c,
                                              initialCameraPosition:
                                                  CameraPosition(
                                                target: mapTarget,
                                                zoom: coords.hasExact
                                                    ? 14.5
                                                    : 11.5,
                                              ),
                                              onTap: (_) => _openExternalMap(
                                                lat: coords.lat,
                                                lng: coords.lng,
                                                hasExact: coords.hasExact,
                                                address: address,
                                              ),
                                              markers: {
                                                Marker(
                                                  markerId: const MarkerId(
                                                      'institute_marker'),
                                                  position: mapTarget,
                                                  infoWindow: InfoWindow(
                                                    title: name,
                                                    snippet: address,
                                                  ),
                                                  onTap: () => _openExternalMap(
                                                    lat: coords.lat,
                                                    lng: coords.lng,
                                                    hasExact: coords.hasExact,
                                                    address: address,
                                                  ),
                                                ),
                                              },
                                              zoomControlsEnabled: false,
                                              myLocationButtonEnabled: false,
                                              mapToolbarEnabled: false,
                                              gestureRecognizers: <Factory<
                                                  OneSequenceGestureRecognizer>>{
                                                Factory<
                                                    OneSequenceGestureRecognizer>(
                                                  () =>
                                                      EagerGestureRecognizer(),
                                                ),
                                              },
                                            ),
                                            Positioned(
                                              top: 8,
                                              right: 8,
                                              child: Material(
                                                color: Colors.white
                                                    .withValues(alpha: 0.92),
                                                borderRadius:
                                                    BorderRadius.circular(20),
                                                elevation: 2,
                                                child: InkWell(
                                                  borderRadius:
                                                      BorderRadius.circular(20),
                                                  onTap: () => _openExternalMap(
                                                    lat: coords.lat,
                                                    lng: coords.lng,
                                                    hasExact: coords.hasExact,
                                                    address: address,
                                                  ),
                                                  child: const Padding(
                                                    padding:
                                                        EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 6,
                                                    ),
                                                    child: Row(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        Icon(
                                                          Icons.directions,
                                                          size: 15,
                                                          color: AppColors
                                                              .darkBlue,
                                                        ),
                                                        SizedBox(width: 4),
                                                        Text(
                                                          'Directions',
                                                          style: TextStyle(
                                                            fontFamily:
                                                                'Montserrat',
                                                            fontSize: 11,
                                                            fontWeight:
                                                                FontWeight.bold,
                                                            color: AppColors
                                                                .darkBlue,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                            Positioned(
                                              bottom: 8,
                                              right: 8,
                                              child: Material(
                                                color: Colors.white
                                                    .withValues(alpha: 0.92),
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                                elevation: 2,
                                                child: Column(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    InkWell(
                                                      borderRadius:
                                                          const BorderRadius
                                                              .vertical(
                                                        top: Radius.circular(8),
                                                      ),
                                                      onTap: () =>
                                                          _mapController
                                                              ?.animateCamera(
                                                        CameraUpdate.zoomIn(),
                                                      ),
                                                      child: const SizedBox(
                                                        width: 34,
                                                        height: 32,
                                                        child: Icon(
                                                          Icons.add,
                                                          size: 18,
                                                          color: AppColors
                                                              .darkBlue,
                                                        ),
                                                      ),
                                                    ),
                                                    const Divider(
                                                      height: 1,
                                                      thickness: 0.8,
                                                      color:
                                                          AppColors.cardStroke,
                                                    ),
                                                    InkWell(
                                                      borderRadius:
                                                          const BorderRadius
                                                              .vertical(
                                                        bottom:
                                                            Radius.circular(8),
                                                      ),
                                                      onTap: () =>
                                                          _mapController
                                                              ?.animateCamera(
                                                        CameraUpdate.zoomOut(),
                                                      ),
                                                      child: const SizedBox(
                                                        width: 34,
                                                        height: 32,
                                                        child: Icon(
                                                          Icons.remove,
                                                          size: 18,
                                                          color: AppColors
                                                              .darkBlue,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 14),
                                    if (_type == 6)
                                      EvmGradientButton(
                                        text: 'View Medical Staff',
                                        onPressed: () {
                                          Navigator.of(context).push(
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  ProviderListScreen(
                                                providerType: 4,
                                                hospitalListId: _id,
                                                onBack: () =>
                                                    Navigator.of(context).pop(),
                                                onNavigateDestination: widget
                                                    .onNavigateDestination,
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                    if (_type == 7) ...[
                                      EvmGradientButton(
                                        text: s.get('lblFreeVideoConsultation'),
                                        onPressed: () {
                                          Navigator.of(context).push(
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  BookAppointmentScreen(
                                                homeCareDetailsBundle: {
                                                  ...b,
                                                  'type': 7,
                                                  'id': _id,
                                                  'name': name,
                                                  'mobile': mobile,
                                                  'email': email,
                                                  'address': address,
                                                },
                                                onNavigateDestination: widget
                                                    .onNavigateDestination,
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                      const SizedBox(height: 10),
                                      EvmGradientButton(
                                        text: s.get('lblViewHomeCarePackages'),
                                        onPressed: () {
                                          Navigator.of(context).push(
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  HomeCarePackageScreen(
                                                detailsBundle: {
                                                  ...b,
                                                  'type': _type,
                                                  'id': _id,
                                                  'country_id':
                                                      _detail?['country_id'] ??
                                                          b['country_id'] ??
                                                          1,
                                                  'name': name,
                                                  'mobile': mobile,
                                                  'email': email,
                                                  'address': address,
                                                  'institute_subtype_name':
                                                      subType,
                                                  'speciality':
                                                      specList.join(', '),
                                                },
                                                onNavigateDestination: widget
                                                    .onNavigateDestination,
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: _GradientStatCard(
                                label: _type == 6
                                    ? s.get('lblSuccessfulConsultations')
                                    : s.get('lblCompletedVisits'),
                                value: countPrimary,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _GradientStatCard(
                                label: 'Patients Treated',
                                value: countPatients,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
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

class _GradientStatCard extends StatelessWidget {
  final String label;
  final String value;
  const _GradientStatCard({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final isSmall = MediaQuery.sizeOf(context).width < 360;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isSmall ? 8 : 12,
        vertical: isSmall ? 12 : 16,
      ),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFBFE3F4), Color(0xFFDFF1F9), Color(0xFFFFFFFF)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AppColors.cardStroke),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            value,
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontSize: isSmall ? 20 : 22,
              fontWeight: FontWeight.bold,
              color: AppColors.blue,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: isSmall ? 11 : 12,
              fontWeight: FontWeight.w600,
              color: AppColors.greyDark,
            ),
          ),
        ],
      ),
    );
  }
}
