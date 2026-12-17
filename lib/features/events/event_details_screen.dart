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
      body: Stack(
        children: [
          const EvmPlusRedWatermark(),
          Column(
            children: [
              EvmAppHeader(
                title: s.get('lblEventDetails'),
                onBack: () => Navigator.of(context).pop(false),
              ),
              Expanded(
                child: SingleChildScrollView(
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
                              AuthNetworkImage(
                                endpoint: ApiEndpoints.eventPic,
                                queryParams: {'fileName': imageFile},
                                placeholderAsset:
                                    'assets/images/default_profile_pic_event.png',
                                height: 200,
                                width: double.infinity,
                              ),
                              const Divider(
                                height: 1,
                                thickness: 1,
                                color: AppColors.cardStroke,
                              ),
                              Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      d['name']?.toString() ?? '',
                                      style: const TextStyle(
                                        fontFamily: 'Montserrat',
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.blue,
                                      ),
                                    ),
                                    if ((d['type']?.toString() ?? '')
                                        .isNotEmpty) ...[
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
                                      style: const TextStyle(fontSize: 13.5),
                                    ),
                                    const Divider(
                                        height: 22,
                                        color: AppColors.cardStroke),
                                    Row(
                                      children: [
                                        const CircleIconBadge(
                                          icon: Icons.calendar_today,
                                          size: 24,
                                          iconSize: 13,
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
                                    if ((d['address']?.toString() ?? '')
                                        .isNotEmpty) ...[
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          const CircleIconBadge(
                                            icon: Icons.location_on,
                                            size: 24,
                                            iconSize: 13,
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
                                    if ((d['organization_info']?.toString() ??
                                                '')
                                            .isNotEmpty &&
                                        d['organization_info'].toString() !=
                                            'null') ...[
                                      const SizedBox(height: 8),
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const CircleIconBadge(
                                            icon: Icons.business,
                                            size: 24,
                                            iconSize: 13,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              d['organization_info'].toString(),
                                              style: const TextStyle(
                                                fontSize: 13,
                                                color: AppColors.greyDark,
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
                      const SizedBox(height: 14),
                      if (_loadingFiles)
                        const Center(child: CircularProgressIndicator())
                      else if (_files.isNotEmpty) ...[
                        Text(
                          s.get('lblEventFiles'),
                          style: const TextStyle(
                            fontFamily: 'Montserrat',
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: AppColors.blue,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ..._files.map((f) {
                          final docId = int.tryParse(
                                  f['document_id']?.toString() ?? '0') ??
                              0;
                          return EvmCard(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 6),
                            child: ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: CircleAvatar(
                                radius: 18,
                                backgroundColor: const Color(0xFFEAF3FA),
                                child: Image.asset(
                                  'assets/images/file.png',
                                  width: 20,
                                  height: 20,
                                  errorBuilder: (_, __, ___) => const Icon(
                                    Icons.insert_drive_file,
                                    size: 18,
                                    color: AppColors.blue,
                                  ),
                                ),
                              ),
                              title: Text(
                                f['file_name']?.toString() ?? '',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.black,
                                ),
                              ),
                              trailing: IconButton(
                                icon: Image.asset(
                                  'assets/images/ic_download_icon.png',
                                  width: 22,
                                  height: 22,
                                  errorBuilder: (_, __, ___) => const Icon(
                                    Icons.download,
                                    color: AppColors.blue,
                                  ),
                                ),
                                onPressed: () => _downloadFile(docId),
                              ),
                            ),
                          );
                        }),
                      ],
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          if (hasLink) ...[
                            Expanded(
                              child: EvmGradientButton(
                                text: s.get('lblEventLink'),
                                height: 38,
                                trailing: Image.asset(
                                  'assets/images/link_view.png',
                                  width: 16,
                                  height: 16,
                                  color: Colors.white,
                                  errorBuilder: (_, __, ___) => const Icon(
                                    Icons.open_in_new,
                                    size: 16,
                                    color: Colors.white,
                                  ),
                                ),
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
                            const SizedBox(width: 10),
                          ],
                          Expanded(
                            child: EvmGradientButton(
                              text: s.get('lblArchiveCAPS'),
                              height: 38,
                              trailing: const Icon(
                                Icons.delete_outline,
                                size: 17,
                                color: Colors.white,
                              ),
                              onPressed: _archiveEvent,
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
        ],
      ),
    );
  }
}
