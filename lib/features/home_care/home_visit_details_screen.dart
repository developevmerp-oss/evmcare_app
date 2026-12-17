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
                child: ListView(
                  padding: const EdgeInsets.all(14),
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
                        final docId =
                            int.tryParse(d['document_id']?.toString() ?? '0') ??
                                0;
                        final fileName = d['file_name']?.toString() ?? 'null';
                        final canDownload = docId != 0 &&
                            fileName.isNotEmpty &&
                            fileName != 'null';
                        final ts = DateTimeUtils.utcToEatFormatted(
                            d['created_timestamp']?.toString(),
                            outputPattern: 'MM/dd/yyyy');
                        return EvmCard(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Image.asset(
                                    'assets/images/pdf.png',
                                    width: 34,
                                    height: 34,
                                    errorBuilder: (_, __, ___) => const Icon(
                                      Icons.picture_as_pdf,
                                      size: 32,
                                      color: AppColors.red,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  const DashedDividerVertical(height: 44),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          d['title']?.toString() ?? '',
                                          style: const TextStyle(
                                            fontFamily: 'Montserrat',
                                            fontWeight: FontWeight.bold,
                                            fontSize: 14,
                                            color: AppColors.blue,
                                          ),
                                        ),
                                        if ((d['description']?.toString() ?? '')
                                            .isNotEmpty)
                                          Text(
                                            d['description']?.toString() ?? '',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: AppColors.greyDark,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  if (canDownload)
                                    IconButton(
                                      icon: Image.asset(
                                        'assets/images/link_view.png',
                                        width: 24,
                                        height: 24,
                                        errorBuilder: (_, __, ___) => const Icon(
                                            Icons.download,
                                            color: AppColors.blue),
                                      ),
                                      onPressed: () => _downloadDoc(docId),
                                    ),
                                ],
                              ),
                              const DashedDividerHorizontal(marginVertical: 8),
                              Text(
                                '${s.get('lblBy')} ${d['provider_type_initial'] ?? ''} ${d['provider_name'] ?? ''} | $ts',
                                style: const TextStyle(
                                  fontSize: 11.5,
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
            ],
          ),
        ],
      ),
    );
  }
}
