import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/utils/date_time_utils.dart';
import '../../core/widgets/circular_loader.dart';
import '../../core/widgets/common_widgets.dart';

/// Exact port of Android `Fragment_Home_Visit_Details.java`.
class HomeVisitDetailsScreen extends StatefulWidget {
  final Map<String, dynamic> detailsBundle;
  const HomeVisitDetailsScreen({super.key, required this.detailsBundle});

  @override
  State<HomeVisitDetailsScreen> createState() => _HomeVisitDetailsScreenState();
}

class _HomeVisitDetailsScreenState extends State<HomeVisitDetailsScreen> {
  List<Map<String, dynamic>> _docs = [];
  bool _loading = true;

  int get _visitId =>
      int.tryParse(widget.detailsBundle['id']?.toString() ?? '0') ?? 0;

  @override
  void initState() {
    super.initState();
    _loadDocs();
  }

  Future<void> _loadDocs() async {
    setState(() => _loading = true);
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.homeVisitPackageDocList,
        body: {'institute_home_visit_id': _visitId, 'approval_status': 1},
      );
      if (!mounted) return;
      final list = (res is Map && res['obj'] is List)
          ? (res['obj'] as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList()
          : <Map<String, dynamic>>[];
      setState(() {
        _docs = list;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _downloadDoc(int documentId) async {
    final s = AppStrings.of(context);
    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      final file = await ApiClient.instance.downloadAndDetectFile(
        'api/v1/instituteDocument/viewFileById',
        queryParams: {'document_id': documentId},
        baseFileName: '${_visitId}_VisitDocument',
      );
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, s.get('lblFileDownloadedSuccessfully'));
      await OpenFilex.open(file.path);
    } catch (_) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, s.get('lblDownloadFailed'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final b = widget.detailsBundle;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          EvmAppHeader(
            title: s.get('lblHomeCareVisitDetails'),
            onBack: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(14),
              children: [
                Card(
                  color: Colors.white,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          b['title']?.toString() ?? '',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: AppColors.primary,
                          ),
                        ),
                        if ((b['speciality']?.toString() ?? '').isNotEmpty)
                          Text(
                            b['speciality'].toString(),
                            style: const TextStyle(color: AppColors.lightBlue),
                          ),
                        const SizedBox(height: 4),
                        Text(b['dateTime']?.toString() ?? ''),
                        if ((b['desc']?.toString() ?? '').isNotEmpty &&
                            b['desc'].toString() != 'null') ...[
                          const Divider(),
                          Text(b['desc'].toString()),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (_loading)
                  const EvmShimmerList(count: 3, height: 80)
                else if (_docs.isEmpty)
                  Center(child: Text(s.get('lblNoDocumentsNotesSubmitted')))
                else
                  ..._docs.map((d) {
                    final docId =
                        int.tryParse(d['document_id']?.toString() ?? '0') ?? 0;
                    final fileName = d['file_name']?.toString() ?? 'null';
                    final canDownload =
                        docId != 0 && fileName.isNotEmpty && fileName != 'null';
                    final ts = DateTimeUtils.utcToEatFormatted(
                        d['created_timestamp']?.toString(),
                        outputPattern: 'MM/dd/yyyy');
                    return Card(
                      color: Colors.white,
                      child: ListTile(
                        title: Text(d['title']?.toString() ?? ''),
                        subtitle: Text(
                          '${d['description'] ?? ''}\n${s.get('lblBy')}: ${d['provider_type_initial'] ?? ''} ${d['provider_name'] ?? ''} • $ts',
                        ),
                        trailing: canDownload
                            ? TextButton.icon(
                                icon: const Icon(Icons.download,
                                    color: AppColors.darkBlue, size: 18),
                                label: Text(s.get('lblView')),
                                onPressed: () => _downloadDoc(docId),
                              )
                            : null,
                      ),
                    );
                  }),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
