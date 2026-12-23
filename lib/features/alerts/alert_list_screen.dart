import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/services/notification_service.dart';
import '../../core/utils/date_time_utils.dart';
import '../../core/widgets/circular_loader.dart';
import '../../core/widgets/common_widgets.dart';

class AlertListScreen extends StatefulWidget {
  final VoidCallback onMenuPressed;
  const AlertListScreen({super.key, required this.onMenuPressed});

  @override
  State<AlertListScreen> createState() => _AlertListScreenState();
}

class _AlertListScreenState extends State<AlertListScreen> {
  final List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  bool _hasMore = false;
  int _currentPage = 1;

  @override
  void initState() {
    super.initState();
    _loadAlerts(isFirstLoad: true);
  }

  Future<void> _loadAlerts({required bool isFirstLoad}) async {
    if (isFirstLoad) {
      setState(() {
        _loading = true;
        _currentPage = 1;
        _items.clear();
      });
    }
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.alertList,
        body: {
          'show_in_patients': 1,
          'status': 1,
          'deleted': 0,
          'page_no': _currentPage,
        },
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

  Future<void> _archiveAlert(int id) async {
    final s = AppStrings.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(s.get('lblArchiveAlertConfirmation')),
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
    if (confirm != true || !mounted) return;

    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.alertArchive,
        body: {'id': id},
      );
      if (!mounted) return;
      LoadingDialog.hide(context);
      if (res is Map && res.containsKey('obj')) {
        showToast(context, res['obj'].toString());
      }
      await _loadAlerts(isFirstLoad: true);
    } on ApiException catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.jsonBody?['msg']?.toString() ?? e.message);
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
                title: s.get('lblAlerts'),
                onMenu: widget.onMenuPressed,
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () => _loadAlerts(isFirstLoad: true),
                  child: _loading
                      ? const EvmShimmerList(count: 6, height: 130)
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
                                            _loadAlerts(isFirstLoad: true),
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
                                      onPressed: () {
                                        _currentPage++;
                                        _loadAlerts(isFirstLoad: false);
                                      },
                                      child: Text(s.get('lblLoadMore')),
                                    ),
                                  );
                                }

                                final item = _items[i];
                                final id = int.tryParse(
                                        item['id']?.toString() ?? '0') ??
                                    0;
                                final urgency = int.tryParse(
                                        item['urgency_level']?.toString() ??
                                            '1') ??
                                    1;
                                final color = urgency == 3
                                    ? AppColors.urgencyHigh
                                    : urgency == 2
                                        ? AppColors.urgencyMedium
                                        : AppColors.urgencyLow;
                                final urgencyLabel = urgency == 3
                                    ? s.get('lblHigh')
                                    : urgency == 2
                                        ? s.get('lblMedium')
                                        : s.get('lblLow');
                                final formattedTs =
                                    DateTimeUtils.addThreeHoursFormatted(
                                  item['created_timestamp']?.toString(),
                                );
                                final webLink =
                                    item['web_link']?.toString() ?? '';
                                final hasLink = webLink.isNotEmpty &&
                                    webLink.toLowerCase() != 'null';
                                final alertType =
                                    item['type']?.toString() ?? '';

                                return EvmCard(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Container(
                                            height: 30,
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 12),
                                            alignment: Alignment.center,
                                            decoration: BoxDecoration(
                                              color: color,
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                            child: Text(
                                              urgencyLabel,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                          InkWell(
                                            onTap: () => _archiveAlert(id),
                                            borderRadius:
                                                BorderRadius.circular(10),
                                            child: Container(
                                              height: 30,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 10),
                                              decoration: BoxDecoration(
                                                color: Colors.white,
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                                border: Border.all(
                                                    color:
                                                        AppColors.cardStroke),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Text(
                                                    s.get('lblArchive'),
                                                    style: const TextStyle(
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: AppColors.greyDark,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 6),
                                                  Image.asset(
                                                    'assets/images/delete.png',
                                                    width: 15,
                                                    height: 15,
                                                    errorBuilder:
                                                        (_, __, ___) =>
                                                            const Icon(
                                                      Icons.delete_outline,
                                                      size: 16,
                                                      color: AppColors.greyDark,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        NotificationService
                                            .formatNotificationText(
                                          item['title']?.toString() ?? '',
                                          type: alertType,
                                          contextText:
                                              item['description']?.toString() ??
                                                  '',
                                        ),
                                        style: const TextStyle(
                                          fontFamily: 'Montserrat',
                                          fontSize: 15,
                                          fontWeight: FontWeight.bold,
                                          color: AppColors.blue,
                                        ),
                                      ),
                                      if (alertType.isNotEmpty &&
                                          alertType != 'null')
                                        Padding(
                                          padding:
                                              const EdgeInsets.only(top: 3),
                                          child: Text(
                                            alertType,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: AppColors.blue,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          Image.asset(
                                            'assets/images/timer_fill.png',
                                            width: 16,
                                            height: 16,
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              formattedTs,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: AppColors.greyDark,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      ExpandableReadMoreText(
                                        text: NotificationService
                                            .formatNotificationText(
                                          item['description']?.toString() ?? '',
                                          type: alertType,
                                          contextText:
                                              item['title']?.toString() ?? '',
                                        ),
                                      ),
                                      if (hasLink) ...[
                                        const SizedBox(height: 8),
                                        Align(
                                          alignment: Alignment.centerRight,
                                          child: InkWell(
                                            onTap: () async {
                                              final url =
                                                  webLink.startsWith('http')
                                                      ? webLink
                                                      : 'https://$webLink';
                                              await launchUrl(
                                                Uri.parse(url),
                                                mode: LaunchMode
                                                    .externalApplication,
                                              );
                                            },
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text(
                                                  s.get('lblOpenLink'),
                                                  style: const TextStyle(
                                                    color: AppColors.blue,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                                const SizedBox(width: 6),
                                                Image.asset(
                                                  'assets/images/icon_right_arrow.png',
                                                  width: 15,
                                                  height: 15,
                                                  errorBuilder: (_, __, ___) =>
                                                      const Icon(
                                                    Icons.arrow_forward_ios,
                                                    size: 13,
                                                    color: AppColors.blue,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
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
