import 'package:flutter/material.dart';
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
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final b = widget.detailsBundle;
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
      body: Column(
        children: [
          EvmAppHeader(
            title: _type == 6
                ? s.get('lblHospitalsClinics')
                : s.get('lblHomeCareDetails'),
            onBack: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: AuthNetworkImage(
                          endpoint: ApiEndpoints.homeCareProfilePic,
                          queryParams: {'userId': _id, 'docType': 'InstitutePic'},
                          placeholderAsset: _type == 6
                              ? 'assets/images/hospital_default_profile_image.png'
                              : 'assets/images/homecare_default_profile_image.png',
                          height: 190,
                          width: double.infinity,
                        ),
                      ),
                      Positioned(
                        top: 10,
                        left: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.green,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.verified,
                                  size: 13, color: Colors.white),
                              const SizedBox(width: 4),
                              Text(
                                s.get('lblProfileVerified'),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Card(
                          color: Colors.white,
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: _StatChip(
                              label: _type == 6
                                  ? s.get('lblSuccessfulConsultations')
                                  : s.get('lblCompletedVisits'),
                              value: countPrimary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Card(
                          color: Colors.white,
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: _StatChip(
                              label: 'Patients Treated',
                              value: countPatients,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Card(
                    color: Colors.white,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: const TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary,
                            ),
                          ),
                          if (subType.isNotEmpty && subType != 'null') ...[
                            const SizedBox(height: 4),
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
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: specList
                                  .map((sp) => Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFEAF3FA),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        child: Text(
                                          sp,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            color: AppColors.primary,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ))
                                  .toList(),
                            ),
                          ],
                          const SizedBox(height: 8),
                          if (address.isNotEmpty)
                            InkWell(
                              onTap: () => launchUrl(
                                Uri.parse(
                                    'https://maps.google.com/?q=${Uri.encodeComponent(address)}'),
                                mode: LaunchMode.externalApplication,
                              ),
                              child: Container(
                                margin: const EdgeInsets.only(top: 4),
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: AppColors.background,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                      color: AppColors.blueLightStroke),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.map,
                                        size: 20, color: AppColors.red),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        address,
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          color: AppColors.lightBlue,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    const Icon(Icons.open_in_new,
                                        size: 16, color: AppColors.darkBlue),
                                  ],
                                ),
                              ),
                            ),
                          if (mobile.isNotEmpty && mobile != 'null') ...[
                            const SizedBox(height: 8),
                            Text('${s.get('lblMobile')}: $mobile'),
                          ],
                          if (email.isNotEmpty && email != 'null') ...[
                            const SizedBox(height: 4),
                            Text('${s.get('lblEmail')}: $email'),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (_type == 6)
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.darkBlue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ProviderListScreen(
                              providerType: 4,
                              hospitalListId: _id,
                              onMenuPressed: () {},
                              onBack: () => Navigator.of(context).pop(),
                              onNavigateDestination:
                                  widget.onNavigateDestination,
                            ),
                          ),
                        );
                      },
                      child: const Text('View Medical Staff'),
                    ),
                  if (_type == 7) ...[
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.darkBlue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => BookAppointmentScreen(
                              homeCareDetailsBundle: {
                                ...b,
                                'type': 7,
                                'id': _id,
                                'name': name,
                                'mobile': mobile,
                                'email': email,
                                'address': address,
                              },
                              onNavigateDestination:
                                  widget.onNavigateDestination,
                            ),
                          ),
                        );
                      },
                      child: Text(s.get('lblFreeVideoConsultation')),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.darkBlue,
                        side: const BorderSide(color: AppColors.darkBlue),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => HomeCarePackageScreen(
                              detailsBundle: {
                                ...b,
                                'type': 7,
                                'id': _id,
                                'name': name,
                                'mobile': mobile,
                                'email': email,
                                'address': address,
                              },
                              onNavigateDestination:
                                  widget.onNavigateDestination,
                            ),
                          ),
                        );
                      },
                      child: Text(s.get('lblViewHomeCarePackages')),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  final String label;
  final String value;
  const _StatChip({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppColors.darkBlue,
          ),
        ),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppColors.greyDark),
        ),
      ],
    );
  }
}
