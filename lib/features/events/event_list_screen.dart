import 'package:flutter/material.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/utils/date_time_utils.dart';
import '../../core/widgets/common_widgets.dart';
import 'event_details_screen.dart';

class EventListScreen extends StatefulWidget {
  final VoidCallback onMenuPressed;
  const EventListScreen({super.key, required this.onMenuPressed});

  @override
  State<EventListScreen> createState() => _EventListScreenState();
}

class _EventListScreenState extends State<EventListScreen> {
  final List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  bool _hasMore = false;

  @override
  void initState() {
    super.initState();
    _loadEvents(isFirstLoad: true);
  }

  Future<void> _loadEvents({required bool isFirstLoad}) async {
    if (isFirstLoad) {
      setState(() {
        _loading = true;
        _items.clear();
      });
    }
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.eventList,
        body: {'status': 1, 'deleted': 0},
      );
      if (!mounted) return;
      final list = (res is Map && res['obj'] is List)
          ? (res['obj'] as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList()
          : <Map<String, dynamic>>[];

      setState(() {
        _items.addAll(list);
        _hasMore = list.length >= 10;
        _loading = false;
      });
      if (isFirstLoad && list.isEmpty) {
        showToast(context, AppStrings.of(context).get('lblRecordNotFound'));
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          Positioned(
            right: 0,
            bottom: 0,
            child: Image.asset(
              'assets/images/plus_red.png',
              width: 160,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          ),
          Column(
            children: [
              EvmAppHeader(
                title: s.get('lblEvents'),
                onMenu: widget.onMenuPressed,
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () => _loadEvents(isFirstLoad: true),
                  child: _loading
                      ? const EvmShimmerList(count: 6, height: 150)
                      : _items.isEmpty
                          ? ListView(
                              children: [
                                const SizedBox(height: 120),
                                Center(
                                  child: Column(
                                    children: [
                                      Text(s.get('lblRecordNotFound')),
                                      const SizedBox(height: 10),
                                      ElevatedButton(
                                        onPressed: () =>
                                            _loadEvents(isFirstLoad: true),
                                        child: Text(s.get('lblResetFilter')),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.all(12),
                              itemCount: _items.length + (_hasMore ? 1 : 0),
                              itemBuilder: (ctx, i) {
                                if (i == _items.length) {
                                  return Padding(
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 12),
                                    child: ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppColors.darkBlue,
                                        foregroundColor: Colors.white,
                                      ),
                                      onPressed: () =>
                                          _loadEvents(isFirstLoad: false),
                                      child: Text(s.get('lblLoadMore')),
                                    ),
                                  );
                                }

                                final item = _items[i];
                                final formattedDt =
                                    DateTimeUtils.formatEventDateTime(
                                  item['event_date']?.toString(),
                                  item['event_time']?.toString(),
                                );
                                final locationParts = [
                                  item['event_location']?.toString() ?? '',
                                  item['region_name']?.toString() ?? '',
                                  item['city_name']?.toString() ?? '',
                                ]
                                    .where((e) => e.isNotEmpty && e != 'null')
                                    .join(', ');

                                final imageFile =
                                    item['image_file']?.toString() ?? '';

                                void openDetails() async {
                                  final changed =
                                      await Navigator.of(context).push<bool>(
                                    MaterialPageRoute(
                                      builder: (_) => EventDetailsScreen(
                                        details: {
                                          'id': item['id'],
                                          'name': item['title'],
                                          'type': item['type_name'],
                                          'desc': item['description'],
                                          'dateTime': formattedDt,
                                          'address': locationParts,
                                          'organization_info':
                                              item['organization_info'],
                                          'web_link': item['web_link'],
                                          'image_file': imageFile,
                                        },
                                      ),
                                    ),
                                  );
                                  if (changed == true) {
                                    _loadEvents(isFirstLoad: true);
                                  }
                                }

                                return Card(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  color: Colors.white,
                                  clipBehavior: Clip.antiAlias,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      AuthNetworkImage(
                                        endpoint: ApiEndpoints.eventPic,
                                        queryParams: {'fileName': imageFile},
                                        placeholderAsset:
                                            'assets/images/default_profile_pic_event.png',
                                        height: 200,
                                        width: double.infinity,
                                      ),
                                      const Divider(
                                          height: 1, color: AppColors.grey),
                                      Padding(
                                        padding: const EdgeInsets.all(14),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              item['title']?.toString() ?? '',
                                              style: const TextStyle(
                                                fontFamily: 'Montserrat',
                                                fontSize: 16,
                                                fontWeight: FontWeight.bold,
                                                color: AppColors.primary,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            if ((item['type_name']
                                                        ?.toString() ??
                                                    '')
                                                .isNotEmpty)
                                              Text(
                                                item['type_name'].toString(),
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  color: AppColors.lightBlue,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            const SizedBox(height: 8),
                                            Row(
                                              children: [
                                                Image.asset(
                                                  'assets/images/ic_calendar_tool.png',
                                                  width: 20,
                                                  height: 20,
                                                ),
                                                const SizedBox(width: 8),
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
                                            if (locationParts.isNotEmpty) ...[
                                              const SizedBox(height: 6),
                                              Row(
                                                children: [
                                                  Image.asset(
                                                    'assets/images/ic_location_blue.png',
                                                    width: 20,
                                                    height: 20,
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Expanded(
                                                    child: Text(
                                                      locationParts,
                                                      style: const TextStyle(
                                                        fontSize: 12,
                                                        color:
                                                            AppColors.greyDark,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                            const SizedBox(height: 12),
                                            Container(
                                              width: double.infinity,
                                              decoration: BoxDecoration(
                                                gradient: const LinearGradient(
                                                  colors: [
                                                    Color(0xFF064E89),
                                                    Color(0xFF2196BD)
                                                  ],
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              child: ElevatedButton(
                                                style: ElevatedButton.styleFrom(
                                                  backgroundColor:
                                                      Colors.transparent,
                                                  shadowColor:
                                                      Colors.transparent,
                                                  foregroundColor: Colors.white,
                                                ),
                                                onPressed: openDetails,
                                                child: Text(
                                                    s.get('lblViewDetailsCAPS')),
                                              ),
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
              ),
            ],
          ),
        ],
      ),
    );
  }
}
