import 'package:flutter/material.dart';
import 'package:html/parser.dart' as html_parser;
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/utils/date_time_utils.dart';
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
    final instEmail = b['email']?.toString() ?? '';
    final instAddr = b['address']?.toString() ?? '';
    final instSubType = b['institute_subtype_name']?.toString() ?? '';
    final rawSpec = b['speciality'];
    final instSpec = rawSpec is List
        ? rawSpec
            .map((e) =>
                (e is Map ? (e['display_name'] ?? e['name']) : e)?.toString() ??
                '')
            .where((t) => t.isNotEmpty && t != 'null')
            .join(', ')
        : (rawSpec?.toString() ?? '');

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          const EvmPlusRedWatermark(),
          Column(
            children: [
              EvmAppHeader(
                title: s.get('lblHomeCarePackage'),
                onBack: () => Navigator.of(context).pop(),
              ),
              Expanded(
                child: _loading
                    ? const EvmShimmerList(count: 4, height: 150)
                    : ListView(
                        padding: const EdgeInsets.all(12),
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
                                          endpoint:
                                              ApiEndpoints.homeCareProfilePic,
                                          queryParams: {
                                            'userId': _instituteId,
                                            'docType': 'InstitutePic',
                                          },
                                          placeholderAsset:
                                              'assets/images/homecare_default_profile_image.png',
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
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          instName,
                                          style: const TextStyle(
                                            fontFamily: 'Montserrat',
                                            fontWeight: FontWeight.bold,
                                            fontSize: 16,
                                            color: AppColors.blue,
                                          ),
                                        ),
                                        if (instSubType.isNotEmpty &&
                                            instSubType != 'null') ...[
                                          const SizedBox(height: 2),
                                          Text(
                                            instSubType,
                                            style: const TextStyle(
                                              fontFamily: 'Montserrat',
                                              fontWeight: FontWeight.w600,
                                              fontSize: 13,
                                              color: AppColors.lightBlue,
                                            ),
                                          ),
                                        ],
                                        if (instSpec.isNotEmpty &&
                                            instSpec != 'null') ...[
                                          const SizedBox(height: 6),
                                          Text(
                                            instSpec,
                                            style: const TextStyle(
                                              fontFamily: 'Montserrat',
                                              fontWeight: FontWeight.w600,
                                              fontSize: 12,
                                              color: AppColors.blue,
                                            ),
                                          ),
                                        ],
                                        if ((instMobile.isNotEmpty &&
                                                instMobile != 'null') ||
                                            (instEmail.isNotEmpty &&
                                                instEmail != 'null')) ...[
                                          const SizedBox(height: 8),
                                          Row(
                                            children: [
                                              if (instMobile.isNotEmpty &&
                                                  instMobile != 'null')
                                                Expanded(
                                                  flex: 4,
                                                  child: Row(
                                                    children: [
                                                      const CircleIconBadge(
                                                        icon: Icons.call,
                                                        size: 22,
                                                        iconSize: 12,
                                                      ),
                                                      const SizedBox(width: 6),
                                                      Expanded(
                                                        child: Text(
                                                          instMobile,
                                                          style: const TextStyle(
                                                            fontSize: 12,
                                                            color: AppColors.blue,
                                                            fontWeight:
                                                                FontWeight.w600,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              if (instEmail.isNotEmpty &&
                                                  instEmail != 'null')
                                                Expanded(
                                                  flex: 6,
                                                  child: Row(
                                                    children: [
                                                      const CircleIconBadge(
                                                        icon: Icons
                                                            .email_outlined,
                                                        size: 22,
                                                        iconSize: 12,
                                                      ),
                                                      const SizedBox(width: 6),
                                                      Expanded(
                                                        child: Text(
                                                          instEmail,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                          style: const TextStyle(
                                                            fontSize: 12,
                                                            color: AppColors.blue,
                                                            fontWeight:
                                                                FontWeight.w600,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ],
                                        if (instAddr.isNotEmpty &&
                                            instAddr != 'null') ...[
                                          const SizedBox(height: 8),
                                          Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              const CircleIconBadge(
                                                icon: Icons.location_on,
                                                size: 22,
                                                iconSize: 12,
                                              ),
                                              const SizedBox(width: 6),
                                              Expanded(
                                                child: Text(
                                                  instAddr,
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    color: AppColors.blue,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (_packages.isNotEmpty) ...[
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                const Expanded(
                                  child: Divider(
                                    thickness: 1,
                                    color: AppColors.cardStroke,
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10),
                                  child: Text(
                                    '${_packages.length} ${s.get('lblPackageAvailable')}',
                                    style: const TextStyle(
                                      fontFamily: 'Montserrat',
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.lightBlue,
                                    ),
                                  ),
                                ),
                                const Expanded(
                                  child: Divider(
                                    thickness: 1,
                                    color: AppColors.cardStroke,
                                  ),
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 10),
                          if (_packages.isEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 60),
                              child: Center(
                                  child: Text(s.get('lblNoDataFound'))),
                              ),
                          ..._packages.map((p) {
                            final pkgId =
                                int.tryParse(p['id']?.toString() ?? '0') ?? 0;
                            final rawPrice = (p['price'] ??
                                    p['package_price'] ??
                                    0)
                                .toString()
                                .replaceAll(',', '')
                                .trim();
                            final price = double.tryParse(rawPrice) ?? 0;
                            final priceLabel =
                                DateTimeUtils.formatAmount(price);
                            final desc = html_parser
                                    .parse(p['description']?.toString() ?? '')
                                    .body
                                    ?.text ??
                                '';
                            final bullets = (p['bullet_points']?.toString() ??
                                    '')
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

                            return EvmCard(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: EdgeInsets.zero,
                              child: Theme(
                                data: Theme.of(context).copyWith(
                                  dividerColor: Colors.transparent,
                                ),
                                child: ExpansionTile(
                                  initiallyExpanded: true,
                                  tilePadding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 6),
                                  title: Text(
                                    (p['display_name'] ?? p['name'])
                                            ?.toString() ??
                                        '',
                                    style: const TextStyle(
                                      fontFamily: 'Montserrat',
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                      color: AppColors.blue,
                                    ),
                                  ),
                                  subtitle: (p['institute_package_category_name']
                                                  ?.toString() ??
                                              '')
                                          .isNotEmpty &&
                                      p['institute_package_category_name']
                                              .toString() !=
                                          'null'
                                      ? Text(
                                          p['institute_package_category_name']
                                              .toString(),
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.blue,
                                          ),
                                        )
                                      : null,
                                  children: [
                                    Container(
                                      height: 8,
                                      color: const Color(0xFFF9F8FD),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.all(14),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          ClipRRect(
                                            borderRadius:
                                                BorderRadius.circular(14),
                                            child: AuthNetworkImage(
                                              endpoint:
                                                  ApiEndpoints.homeCareProfilePic,
                                              queryParams: {
                                                'userId': _instituteId,
                                                'docType': 'PackagePic$pkgId',
                                              },
                                              placeholderAsset:
                                                  'assets/images/homecare_default_profile_image.png',
                                              width: double.infinity,
                                              height: 150,
                                            ),
                                          ),
                                          if (desc.isNotEmpty) ...[
                                            const SizedBox(height: 12),
                                            Text(
                                              desc,
                                              style: const TextStyle(
                                                  fontSize: 12.5,
                                                  color: AppColors.blue),
                                            ),
                                          ],
                                          if (bullets.isNotEmpty) ...[
                                            const SizedBox(height: 10),
                                            ...bullets
                                                .map((b) => Text('• ${b.trim()}',
                                                    style: const TextStyle(
                                                        fontSize: 12.5,
                                                        color:
                                                            AppColors.blue))),
                                          ],
                                          if (docVisits > 0) ...[
                                            const SizedBox(height: 8),
                                            _visitCountRow(
                                                s.get('lblDoctorVisits'),
                                                docVisits),
                                          ],
                                          if (paVisits > 0) ...[
                                            const SizedBox(height: 8),
                                            _visitCountRow(
                                                s.get(
                                                    'lblPhysicianAssistantVisits'),
                                                paVisits),
                                          ],
                                          if (npVisits > 0) ...[
                                            const SizedBox(height: 8),
                                            _visitCountRow(
                                                s.get(
                                                    'lblNursingPractitionerVisits'),
                                                npVisits),
                                          ],
                                          const SizedBox(height: 14),
                                          EvmGradientButton(
                                            text:
                                                'ETB $priceLabel | ${s.get('lblPurchase')}',
                                            height: 40,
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
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }),
                        ],
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _visitCountRow(String label, int count) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.cardStroke),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.blue,
              ),
            ),
            Text(
              '$count',
              style: const TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.blue,
              ),
            ),
          ],
        ),
      );
}
