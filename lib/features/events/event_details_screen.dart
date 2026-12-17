import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/widgets/circular_loader.dart';
import '../../core/widgets/common_widgets.dart';

class EventDetailsScreen extends StatefulWidget {
  final Map<String, dynamic> details;
  const EventDetailsScreen({super.key, required this.details});

  @override
  State<EventDetailsScreen> createState() => _EventDetailsScreenState();
}

class _EventDetailsScreenState extends State<EventDetailsScreen> {
  List<Map<String, dynamic>> _files = [];
  bool _loadingFiles = true;

  int get _eventId =>
      int.tryParse(widget.details['id']?.toString() ?? '0') ?? 0;

  @override
  void initState() {
    super.initState();
    _loadFiles();
  }

  Future<void> _loadFiles() async {
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.eventFilesList,
        body: {'event_id': _eventId},
      );
      if (!mounted) return;
      final list = (res is Map && res['obj'] is List)
          ? (res['obj'] as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList()
          : <Map<String, dynamic>>[];
      setState(() {
        _files = list;
        _loadingFiles = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingFiles = false);
    }
  }

  Future<void> _downloadFile(int documentId) async {
    final s = AppStrings.of(context);
    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      final file = await ApiClient.instance.downloadAndDetectFile(
        ApiEndpoints.eventFileDownload,
        queryParams: {'document_id': documentId},
        baseFileName: '${documentId}_event_files',
      );
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, s.get('lblFileDownloadedSuccessfully'));
      final openRes = await OpenFilex.open(file.path);
      if (openRes.type != ResultType.done && mounted) {
        showToast(context, s.get('lblNoAppFoundToOpenFile'));
      }
    } catch (_) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, s.get('lblDownloadFailed'));
    }
  }

  Future<void> _archiveEvent() async {
    final s = AppStrings.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(s.get('lblArchiveEventConfirmation')),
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
    if (ok != true || !mounted) return;

    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.eventArchive,
        body: {'id': _eventId},
      );
      if (!mounted) return;
      LoadingDialog.hide(context);
      if (res is Map && res.containsKey('obj')) {
        showToast(context, res['obj'].toString());
      }
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.jsonBody?['msg']?.toString() ?? e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final d = widget.details;
    final imageFile = d['image_file']?.toString() ?? '';
    final webLink = d['web_link']?.toString() ?? '';
    final hasLink = webLink.isNotEmpty && webLink.toLowerCase() != 'null';

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          EvmAppHeader(
            title: s.get('lblEventDetails'),
            onBack: () => Navigator.of(context).pop(false),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AuthNetworkImage(
                    endpoint: ApiEndpoints.eventPic,
                    queryParams: {'fileName': imageFile},
                    placeholderAsset:
                        'assets/images/default_profile_pic_event.png',
                    height: 200,
                    width: double.infinity,
                  ),
                  const SizedBox(height: 12),
                  Card(
                    color: Colors.white,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            d['name']?.toString() ?? '',
                            style: const TextStyle(
                              fontFamily: 'Montserrat',
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary,
                            ),
                          ),
                          if ((d['type']?.toString() ?? '').isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              d['type'].toString(),
                              style: const TextStyle(
                                color: AppColors.lightBlue,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),
                          Text(
                            d['desc']?.toString() ?? '',
                            style: const TextStyle(fontSize: 14),
                          ),
                          const Divider(height: 22),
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
                                  d['dateTime']?.toString() ?? '',
                                  style: const TextStyle(
                                      color: AppColors.greyDark),
                                ),
                              ),
                            ],
                          ),
                          if ((d['address']?.toString() ?? '').isNotEmpty) ...[
                            const SizedBox(height: 8),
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
                                    d['address'].toString(),
                                    style: const TextStyle(
                                        color: AppColors.greyDark),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if ((d['organization_info']?.toString() ?? '').isNotEmpty &&
                      d['organization_info'].toString() != 'null') ...[
                    const SizedBox(height: 10),
                    Card(
                      color: Colors.white,
                      child: ListTile(
                        leading: Image.asset(
                          'assets/images/organization.png',
                          width: 28,
                          height: 28,
                        ),
                        title: Text(
                          d['organization_info'].toString(),
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  if (_loadingFiles)
                    const Center(child: CircularProgressIndicator())
                  else if (_files.isNotEmpty)
                    Card(
                      color: Colors.white,
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.get('lblEventFiles'),
                              style: const TextStyle(
                                fontFamily: 'Montserrat',
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ..._files.map((f) {
                              final docId = int.tryParse(
                                      f['document_id']?.toString() ?? '0') ??
                                  0;
                              return Card(
                                color: const Color(0xFFF5F6FA),
                                margin: const EdgeInsets.only(bottom: 6),
                                child: ListTile(
                                  leading: Image.asset(
                                    'assets/images/file.png',
                                    width: 24,
                                    height: 24,
                                  ),
                                  title: Text(f['file_name']?.toString() ?? ''),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.download,
                                        color: AppColors.darkBlue),
                                    onPressed: () => _downloadFile(docId),
                                  ),
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      if (hasLink) ...[
                        Expanded(
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF064E89), Color(0xFF2196BD)],
                              ),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                shadowColor: Colors.transparent,
                                foregroundColor: Colors.white,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
                              ),
                              icon: Image.asset(
                                'assets/images/link_view.png',
                                width: 18,
                                height: 18,
                                color: Colors.white,
                              ),
                              label: Text(s.get('lblEventLink')),
                              onPressed: () async {
                                final url = webLink.startsWith('http://') ||
                                        webLink.startsWith('https://')
                                    ? webLink
                                    : 'https://$webLink';
                                await launchUrl(
                                  Uri.parse(url),
                                  mode: LaunchMode.externalApplication,
                                );
                              },
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF064E89), Color(0xFF2196BD)],
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            icon: const Icon(Icons.delete_outline, size: 18),
                            label: Text(s.get('lblArchiveCAPS')),
                            onPressed: _archiveEvent,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
