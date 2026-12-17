import 'package:flutter/material.dart';
import 'package:html/parser.dart' as html_parser;
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/widgets/common_widgets.dart';
import 'home_care_booking_screen.dart';

/// Exact port of Android `Fragment_Home_Care_Package.java`.
class HomeCarePackageScreen extends StatefulWidget {
  final Map<String, dynamic> detailsBundle;
  final void Function(String destination, {Map<String, dynamic>? args})
      onNavigateDestination;

  const HomeCarePackageScreen({
    super.key,
    required this.detailsBundle,
    required this.onNavigateDestination,
  });

  @override
  State<HomeCarePackageScreen> createState() => _HomeCarePackageScreenState();
}

class _HomeCarePackageScreenState extends State<HomeCarePackageScreen> {
  List<Map<String, dynamic>> _packages = [];
  bool _loading = true;

  int get _instituteId =>
      int.tryParse(widget.detailsBundle['id']?.toString() ?? '0') ?? 0;

  @override
  void initState() {
    super.initState();
    _loadPackages();
  }

  Future<void> _loadPackages() async {
    setState(() => _loading = true);
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.homeCarePackageList,
        body: {'institute_id': _instituteId, 'status': 1, 'deleted': 0},
      );
      if (!mounted) return;
      final list = (res is Map && res['obj'] is List)
          ? (res['obj'] as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList()
          : <Map<String, dynamic>>[];
      setState(() {
        _packages = list;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final b = widget.detailsBundle;
    final instName = b['name']?.toString() ?? '';
    final instMobile = b['mobile']?.toString() ?? '';
    final instAddr = b['address']?.toString() ?? '';

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          EvmAppHeader(
            title: s.get('lblHomeCarePackage'),
            onBack: () => Navigator.of(context).pop(),
          ),
          Card(
            margin: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            color: Colors.white,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  AuthNetworkImage(
                    endpoint: ApiEndpoints.homeCareProfilePic,
                    queryParams: {
                      'userId': _instituteId,
                      'docType': 'InstitutePic',
                    },
                    placeholderAsset:
                        'assets/images/homecare_default_profile_image.png',
                    width: 56,
                    height: 56,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          instName,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: AppColors.primary,
                          ),
                        ),
                        if (instMobile.isNotEmpty && instMobile != 'null')
                          Text(
                            instMobile,
                            style: const TextStyle(
                                fontSize: 12, color: AppColors.lightBlue),
                          ),
                        if (instAddr.isNotEmpty && instAddr != 'null')
                          Text(
                            instAddr,
                            style: const TextStyle(
                                fontSize: 11.5, color: AppColors.greyDark),
                          ),
                        if (!_loading)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              '${_packages.length} ${s.get('lblPackageAvailable')}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: AppColors.green,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const EvmShimmerList(count: 4, height: 150)
                : _packages.isEmpty
                    ? Center(child: Text(s.get('lblNoDataFound')))
                    : ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: _packages.length,
                        itemBuilder: (_, i) {
                          final p = _packages[i];
                          final pkgId =
                              int.tryParse(p['id']?.toString() ?? '0') ?? 0;
                          final price =
                              int.tryParse(p['price']?.toString() ?? '0') ?? 0;
                          final desc = html_parser
                                  .parse(p['description']?.toString() ?? '')
                                  .body
                                  ?.text ??
                              '';
                          final bullets = (p['bullet_points']?.toString() ?? '')
                              .split(';')
                              .where((b) => b.trim().isNotEmpty)
                              .toList();
                          final docVisits = int.tryParse(
                                  p['doctor_visits_count']?.toString() ??
                                      '0') ??
                              0;
                          final paVisits = int.tryParse(
                                  p['physician_assistant_visits_count']
                                          ?.toString() ??
                                      '0') ??
                              0;
                          final npVisits = int.tryParse(
                                  p['nursing_provider_visits_count']
                                          ?.toString() ??
                                      '0') ??
                              0;

                          return Card(
                            color: Colors.white,
                            margin: const EdgeInsets.only(bottom: 12),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                            child: ExpansionTile(
                              tilePadding: const EdgeInsets.all(14),
                              leading: AuthNetworkImage(
                                endpoint: ApiEndpoints.homeCareProfilePic,
                                queryParams: {
                                  'userId': _instituteId,
                                  'docType': 'PackagePic$pkgId',
                                },
                                placeholderAsset:
                                    'assets/images/homecare_default_profile_image.png',
                                width: 52,
                                height: 52,
                              ),
                              title: Text(
                                (p['display_name'] ?? p['name'])?.toString() ??
                                    '',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.primary,
                                ),
                              ),
                              subtitle: Text(
                                p['institute_package_category_name']
                                        ?.toString() ??
                                    '',
                                style: const TextStyle(
                                    fontSize: 12, color: AppColors.lightBlue),
                              ),
                              children: [
                                Padding(
                                  padding:
                                      const EdgeInsets.fromLTRB(16, 0, 16, 16),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      if (docVisits > 0)
                                        Text('Doctor Visits: $docVisits'),
                                      if (paVisits > 0)
                                        Text(
                                            'Physician Assistant Visits: $paVisits'),
                                      if (npVisits > 0)
                                        Text('Nursing Visits: $npVisits'),
                                      if (desc.isNotEmpty) ...[
                                        const SizedBox(height: 8),
                                        Text(desc),
                                      ],
                                      if (bullets.isNotEmpty) ...[
                                        const SizedBox(height: 8),
                                        ...bullets.map((b) => Text('• ${b.trim()}')),
                                      ],
                                      const SizedBox(height: 12),
                                      ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppColors.darkBlue,
                                          foregroundColor: Colors.white,
                                        ),
                                        onPressed: () {
                                          Navigator.of(context).push(
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  HomeCareBookingScreen(
                                                detailsBundle: {
                                                  ...widget.detailsBundle,
                                                  'id': _instituteId,
                                                  'package_id': pkgId,
                                                  'package_name':
                                                      p['display_name'] ??
                                                          p['name'],
                                                  'package_price': price,
                                                  'isComeFromSlotListPage':
                                                      false,
                                                },
                                                onNavigateDestination: widget
                                                    .onNavigateDestination,
                                              ),
                                            ),
                                          );
                                        },
                                        child: Text('ETB $price | Purchase'),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
