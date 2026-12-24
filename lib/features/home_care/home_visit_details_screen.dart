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

  Future<void> _loadDocs({bool showShimmer = true}) async {
    if (showShimmer && mounted) setState(() => _loading = true);
    try {
      final responses = await Future.wait<({bool isNote, dynamic res})>([
        ApiClient.instance
            .post(
              ApiEndpoints.homeVisitPackageDocList,
              body: {'institute_home_visit_id': _visitId, 'approval_status': 1},
            )
            .then((r) => (isNote: false, res: r))
            .catchError((_) => (isNote: false, res: null)),
        ApiClient.instance
            .post(
              ApiEndpoints.homeVisitPackageNoteList,
              body: {'institute_home_visit_id': _visitId},
            )
            .then((r) => (isNote: true, res: r))
            .catchError((_) => (isNote: true, res: null)),
      ]);
      if (!mounted) return;
      final merged = <String, Map<String, dynamic>>{};
      for (final entry in responses) {
        final res = entry.res;
        if (res is Map && res['obj'] is List) {
          for (final item in res['obj'] as List) {
            if (item is Map) {
              final m = Map<String, dynamic>.from(item);
              final itemId = m['id']?.toString() ?? '';
              final key = itemId.isNotEmpty
                  ? '${entry.isNote ? 'note' : 'doc'}:$itemId'
                  : '${entry.isNote ? 'note' : 'doc'}:${m['title']}|${m['file_name']}|${m['created_timestamp']}';
              merged[key] = m;
            }
          }
        }
      }
      final list = merged.values.toList()
        ..sort((a, b) {
          final aId = int.tryParse(a['id']?.toString() ?? '0') ?? 0;
          final bId = int.tryParse(b['id']?.toString() ?? '0') ?? 0;
          return bId.compareTo(aId);
        });
      setState(() {
        _docs = list;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _downloadDoc(Map<String, dynamic> doc) async {
    final s = AppStrings.of(context);
    final fileName = doc['file_name']?.toString().trim() ?? '';
    final docId = int.tryParse(
          (doc['document_id'] ?? doc['id'])?.toString() ?? '0',
        ) ??
        0;
    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      String endpoint = 'api/v1/instituteDocument/viewFileById';
      Map<String, dynamic> queryParams = {'document_id': docId};

      // API returns file_name formatted as "<userId>_<docType>.<ext>"
      // e.g. "934_IHV127.jpg" -> downloadFileByID?userId=934&docType=IHV127
      final dotIdx = fileName.lastIndexOf('.');
      final stem = dotIdx > 0 ? fileName.substring(0, dotIdx) : fileName;
      final underscoreIdx = stem.indexOf('_');
      if (underscoreIdx > 0 && underscoreIdx + 1 < stem.length) {
        endpoint = 'api/v1/instituteDocument/downloadFileByID';
        queryParams = {
          'userId': stem.substring(0, underscoreIdx),
          'docType': stem.substring(underscoreIdx + 1),
        };
      }

      final file = await ApiClient.instance.downloadAndDetectFile(
        endpoint,
        queryParams: queryParams,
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
      body: Stack(
        children: [
          const EvmPlusRedWatermark(),
          Column(
            children: [
              EvmAppHeader(
                title: s.get('lblHomeCareVisitDetails'),
                onBack: () => Navigator.of(context).pop(),
              ),
              Expanded(
                child: RefreshIndicator(
                  color: AppColors.blue,
                  backgroundColor: AppColors.white,
                  onRefresh: () => _loadDocs(showShimmer: false),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      MediaQuery.sizeOf(context).width < 360 ? 12 : 14,
                      14,
                      MediaQuery.sizeOf(context).width < 360 ? 12 : 14,
                      MediaQuery.paddingOf(context).bottom + 16,
                    ),
                    children: [
                    EvmCard(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: AuthNetworkImage(
                                  endpoint: ApiEndpoints.doctorProfilePic,
                                  queryParams: {
                                    'userId': b['list_provider_id'] ?? 0,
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
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      b['title']?.toString() ?? '',
                                      style: const TextStyle(
                                        fontFamily: 'Montserrat',
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                        color: AppColors.blue,
                                      ),
                                    ),
                                    if ((b['speciality']?.toString() ?? '')
                                        .isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        b['speciality'].toString(),
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.lightBlue,
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        const CircleIconBadge(
                                          icon: Icons.calendar_today,
                                          size: 20,
                                          iconSize: 11,
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            b['dateTime']?.toString() ?? '',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: AppColors.greyDark,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if ((b['desc']?.toString() ?? '')
                                            .isNotEmpty &&
                                        b['desc'].toString() != 'null') ...[
                                      const SizedBox(height: 6),
                                      Text(
                                        b['desc'].toString(),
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
                          const DashedDividerHorizontal(marginVertical: 10),
                          Text(
                            s.get('lblDocsNotes'),
                            style: const TextStyle(
                              fontFamily: 'Montserrat',
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: AppColors.blue,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (_loading)
                      const EvmShimmerList(count: 3, height: 80)
                    else if (_docs.isEmpty)
                      Center(child: Text(s.get('lblNoDocumentsNotesSubmitted')))
                    else
                      ..._docs.map((d) {
                        final fileName =
                            d['file_name']?.toString().trim() ?? '';
                        final canDownload = fileName.isNotEmpty &&
                            fileName.toLowerCase() != 'null';
                        final ts = DateTimeUtils.formatDateOnly(
                            d['created_timestamp']?.toString());
                        final isSmall = MediaQuery.sizeOf(context).width < 360;
                        return EvmCard(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: EdgeInsets.all(isSmall ? 12 : 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  if (canDownload) ...[
                                    Image.asset(
                                      'assets/images/pdf.png',
                                      width: isSmall ? 30 : 34,
                                      height: isSmall ? 30 : 34,
                                      errorBuilder: (_, __, ___) => Icon(
                                        Icons.picture_as_pdf,
                                        size: isSmall ? 28 : 32,
                                        color: AppColors.red,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    const DashedDividerVertical(height: 44),
                                    const SizedBox(width: 10),
                                  ],
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          d['title']?.toString() ?? '',
                                          style: TextStyle(
                                            fontFamily: 'Montserrat',
                                            fontWeight: FontWeight.bold,
                                            fontSize: isSmall ? 13.5 : 14,
                                            color: AppColors.blue,
                                          ),
                                        ),
                                        if ((d['description']?.toString() ?? '')
                                                .isNotEmpty &&
                                            d['description'].toString() !=
                                                'null')
                                          Text(
                                            d['description']?.toString() ?? '',
                                            style: TextStyle(
                                              fontSize: isSmall ? 11.5 : 12,
                                              color: AppColors.greyDark,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  if (canDownload) ...[
                                    const SizedBox(width: 8),
                                    InkWell(
                                      onTap: () => _downloadDoc(d),
                                      borderRadius: BorderRadius.circular(20),
                                      child: Container(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: isSmall ? 10 : 12,
                                          vertical: 7,
                                        ),
                                        decoration: BoxDecoration(
                                          gradient: const LinearGradient(
                                            colors: [
                                              AppColors.darkBlue,
                                              AppColors.lightBlue,
                                            ],
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(20),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Icons.download_rounded,
                                              size: 16,
                                              color: Colors.white,
                                            ),
                                            if (!isSmall) ...[
                                              const SizedBox(width: 4),
                                              const Text(
                                                'Download',
                                                style: TextStyle(
                                                  fontFamily: 'Montserrat',
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.bold,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const DashedDividerHorizontal(marginVertical: 8),
                              Text(
                                '${s.get('lblBy')} ${d['provider_type_initial'] ?? ''} ${d['provider_name'] ?? ''} | $ts',
                                style: TextStyle(
                                  fontSize: isSmall ? 11 : 11.5,
                                  color: AppColors.lightBlue,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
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
