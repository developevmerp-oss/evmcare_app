import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/app_preferences.dart';
import '../../core/utils/date_time_utils.dart';
import '../../core/widgets/common_widgets.dart';
import 'home_visit_details_screen.dart';

/// Exact port of Android `Fragment_Home_Care_Visit.java`.
class HomeCareVisitListScreen extends StatefulWidget {
  final VoidCallback onMenuPressed;
  const HomeCareVisitListScreen({super.key, required this.onMenuPressed});

  @override
  State<HomeCareVisitListScreen> createState() =>
      _HomeCareVisitListScreenState();
}

class _HomeCareVisitListScreenState extends State<HomeCareVisitListScreen> {
  final List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = false;
  int _currentPage = 1;

  @override
  void initState() {
    super.initState();
    _loadVisits(isFirstLoad: true);
  }

  Future<void> _loadVisits({required bool isFirstLoad}) async {
    if (!isFirstLoad && (_loadingMore || !_hasMore || _loading)) return;
    if (isFirstLoad) {
      setState(() {
        _loading = true;
        _loadingMore = false;
        _currentPage = 1;
        _items.clear();
      });
    } else {
      setState(() {
        _loadingMore = true;
        _currentPage++;
      });
    }
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.homeCareVisitList,
        body: {'institute_type_id': 2, 'page_no': _currentPage},
      );
      if (!mounted) return;
      final rawList = (res is Map && res['obj'] is List)
          ? (res['obj'] as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .where((e) =>
                  (int.tryParse(e['provider_id']?.toString() ?? '-1') ?? -1) !=
                  -1)
              .toList()
          : <Map<String, dynamic>>[];

      setState(() {
        _items.addAll(rawList);
        _hasMore = (res is Map && res['obj'] is List)
            ? (res['obj'] as List).length >= 10
            : false;
        _loading = false;
        _loadingMore = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  String _picEndpoint(int providerType) {
    switch (providerType) {
      case 2:
        return ApiEndpoints.physicianProfilePic;
      case 3:
        return ApiEndpoints.nursingProfilePic;
      default:
        return ApiEndpoints.doctorProfilePic;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          EvmAppHeader(
            title: s.get('lblScheduledHomeVisits'),
            onMenu: widget.onMenuPressed,
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                await AppPreferences.instance.remove('doctor_data');
                await _loadVisits(isFirstLoad: true);
              },
              child: _loading
                  ? const EvmShimmerList(count: 6, height: 130)
                  : _items.isEmpty
                      ? ListView(
                          children: [
                            const SizedBox(height: 100),
                            Center(child: Text(s.get('lblRecordNotFound'))),
                          ],
                        )
                      : EvmInfiniteScrollListener(
                          hasMore: _hasMore,
                          isLoading: _loadingMore,
                          onLoadMore: () => _loadVisits(isFirstLoad: false),
                          child: ListView.builder(
                            padding: EdgeInsets.fromLTRB(
                              12,
                              12,
                              12,
                              MediaQuery.paddingOf(context).bottom + 14,
                            ),
                            itemCount: _items.length + (_loadingMore ? 1 : 0),
                            itemBuilder: (_, i) {
                              if (i == _items.length) {
                                return const EvmLoadMoreShimmer();
                              }

                            final item = _items[i];
                            final id =
                                int.tryParse(item['id']?.toString() ?? '0') ??
                                    0;
                            final providerId = int.tryParse(
                                    item['provider_id']?.toString() ?? '0') ??
                                0;
                            final pType = int.tryParse(
                                    item['provider_type']?.toString() ?? '1') ??
                                1;
                            final completionStatus = int.tryParse(
                                    item['completion_status']?.toString() ??
                                        '0') ??
                                0;
                            final formattedDt =
                                DateTimeUtils.formatAppointmentDateTime(
                                    item['slot_datetime']?.toString());
                            final title =
                                '${item['provider_type_initial'] ?? ''} ${item['provider_name'] ?? ''}'
                                    .trim();
                            final mobile =
                                item['provider_mobile']?.toString() ?? '';

                            return EvmCard(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      ClipRRect(
                                        borderRadius:
                                            BorderRadius.circular(12),
                                        child: AuthNetworkImage(
                                          endpoint: _picEndpoint(pType),
                                          queryParams: {
                                            'userId': providerId,
                                            'docType': 'ProfilePic',
                                          },
                                          placeholderAsset:
                                              'assets/images/homecare_default_profile_image.png',
                                          width: 100,
                                          height: 100,
                                          circular: false,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      const DashedDividerVertical(height: 100),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              title,
                                              style: const TextStyle(
                                                fontFamily: 'Montserrat',
                                                fontWeight: FontWeight.bold,
                                                fontSize: 15,
                                                color: AppColors.blue,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              [
                                                item['provider_qualification'],
                                                item['provider_speciality'],
                                              ]
                                                  .where((e) =>
                                                      e != null &&
                                                      e
                                                          .toString()
                                                          .isNotEmpty &&
                                                      e.toString() != 'null')
                                                  .join(' - '),
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: AppColors.lightBlue,
                                              ),
                                            ),
                                            const SizedBox(height: 6),
                                            Row(
                                              children: [
                                                const CircleIconBadge(
                                                  icon: Icons.calendar_today,
                                                  size: 20,
                                                  iconSize: 11,
                                                ),
                                                const SizedBox(width: 5),
                                                Expanded(
                                                  child: Text(
                                                    formattedDt,
                                                    style: const TextStyle(
                                                      fontSize: 12,
                                                      color: AppColors.greyDark,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            if ((item['agenda']?.toString() ??
                                                        '')
                                                    .isNotEmpty &&
                                                item['agenda'].toString() !=
                                                    'null') ...[
                                              const SizedBox(height: 4),
                                              Text(
                                                item['agenda'].toString(),
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  color: AppColors.black,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      Expanded(
                                        flex: 85,
                                        child: completionStatus == 0
                                            ? Container(
                                                height: 40,
                                                alignment: Alignment.center,
                                                decoration: BoxDecoration(
                                                  color: AppColors.grey,
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                ),
                                                child: Text(
                                                  s.get('lblVisitPendingCAPS'),
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 12.5,
                                                    color: AppColors.black,
                                                  ),
                                                ),
                                              )
                                            : EvmGradientButton(
                                                text: s.get('lblViewDetails'),
                                                height: 40,
                                                onPressed: () {
                                                  Navigator.of(context).push(
                                                    MaterialPageRoute(
                                                      builder: (_) =>
                                                          HomeVisitDetailsScreen(
                                                        detailsBundle: {
                                                          'isComeFromMainList':
                                                              true,
                                                          'id': id,
                                                          'title': title,
                                                          'speciality': item[
                                                              'provider_speciality'],
                                                          'dateTime':
                                                              formattedDt,
                                                          'desc':
                                                              item['agenda'],
                                                          'list_provider_id':
                                                              providerId,
                                                        },
                                                      ),
                                                    ),
                                                  );
                                                },
                                              ),
                                      ),
                                      if (mobile.isNotEmpty &&
                                          mobile != 'null') ...[
                                        const SizedBox(width: 8),
                                        Expanded(
                                          flex: 15,
                                          child: InkWell(
                                            onTap: () => launchUrl(
                                                Uri.parse('tel:$mobile')),
                                            borderRadius:
                                                BorderRadius.circular(8),
                                            child: Container(
                                              height: 40,
                                              decoration: BoxDecoration(
                                                color: Colors.white,
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                                border: Border.all(
                                                    color:
                                                        AppColors.cardStroke),
                                              ),
                                              child: const Icon(
                                                Icons.call,
                                                color: AppColors.green,
                                                size: 20,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
            ),
          ),
        ],
      ),
    );
  }
}
