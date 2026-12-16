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
            title: s.get('lblEvents'),
            onBack: () => Navigator.of(context).pop(false),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (imageFile.isNotEmpty && imageFile != 'null')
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
                          const SizedBox(height: 8),
                          Text(
                            d['dateTime']?.toString() ?? '',
                            style: const TextStyle(color: AppColors.greyDark),
                          ),
                          if ((d['address']?.toString() ?? '').isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              d['address'].toString(),
                              style: const TextStyle(color: AppColors.greyDark),
                            ),
                          ],
                          const Divider(height: 24),
                          Text(
                            d['desc']?.toString() ?? '',
                            style: const TextStyle(fontSize: 14),
                          ),
                          if ((d['organization_info']?.toString() ?? '')
                                  .isNotEmpty &&
                              d['organization_info'].toString() != 'null') ...[
                            const SizedBox(height: 12),
                            Text(
                              d['organization_info'].toString(),
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.grey1,
                              ),
                            ),
                          ],
                          if (hasLink) ...[
                            const SizedBox(height: 14),
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.darkBlue,
                                foregroundColor: Colors.white,
                              ),
                              icon: const Icon(Icons.open_in_new, size: 18),
                              label: Text(webLink),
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
                          ],
                        ],
                      ),
                    ),
                  ),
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
                            const Text(
                              'Attachments',
                              style: TextStyle(
                                fontFamily: 'Montserrat',
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ..._files.map((f) {
                              final docId = int.tryParse(
                                      f['document_id']?.toString() ?? '0') ??
                                  0;
                              return ListTile(
                                leading: const Icon(Icons.attachment),
                                title: Text(f['file_name']?.toString() ?? ''),
                                trailing: const Icon(Icons.download),
                                onTap: () => _downloadFile(docId),
                              );
                            }),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.archive_outlined),
                    label: Text(s.get('lblArchive')),
                    onPressed: _archiveEvent,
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
