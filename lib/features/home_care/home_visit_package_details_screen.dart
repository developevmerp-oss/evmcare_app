import 'package:flutter/material.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:open_filex/open_filex.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/utils/date_time_utils.dart';
import '../../core/widgets/circular_loader.dart';
import '../../core/widgets/common_widgets.dart';
import 'home_visit_details_screen.dart';

/// Exact port of Android `Fragment_Home_Visit_Package_Details.java`.
class HomeVisitPackageDetailsScreen extends StatefulWidget {
  final Map<String, dynamic> detailsBundle;
  const HomeVisitPackageDetailsScreen({super.key, required this.detailsBundle});

  @override
  State<HomeVisitPackageDetailsScreen> createState() =>
      _HomeVisitPackageDetailsScreenState();
}

class _HomeVisitPackageDetailsScreenState
    extends State<HomeVisitPackageDetailsScreen> {
  Map<String, dynamic>? _packageDetail;
  Map<String, dynamic>? _instituteDetail;
  List<Map<String, dynamic>> _visits = [];
  List<Map<String, dynamic>> _docs = [];

  int _selectedTab = 0; // 0=Info, 1=Visits, 2=Docs/Notes

  int get _listId =>
      int.tryParse(widget.detailsBundle['list_id']?.toString() ?? '0') ?? 0;
  int get _instId =>
      int.tryParse(widget.detailsBundle['institute_id']?.toString() ?? '0') ?? 0;
  int get _pkgId =>
      int.tryParse(
          widget.detailsBundle['institute_package_id']?.toString() ?? '0') ??
      0;

  @override
  void initState() {
    super.initState();
    _loadHeaderData();
  }

  Future<void> _loadHeaderData() async {
    try {
      final results = await Future.wait([
        ApiClient.instance.post(ApiEndpoints.homeVisitPackageDetail, body: {
          'id': _pkgId,
          'deleted': 0,
          'status': 1,
        }),
        ApiClient.instance.post(ApiEndpoints.homeCareDetails, body: {
          'id': _instId,
        }),
      ]);
      if (!mounted) return;
      setState(() {
        if (results[0] is Map && results[0]['obj'] is Map) {
          _packageDetail = Map<String, dynamic>.from(results[0]['obj'] as Map);
        }
        if (results[1] is Map && results[1]['obj'] is Map) {
          _instituteDetail =
              Map<String, dynamic>.from(results[1]['obj'] as Map);
        }
      });
    } catch (_) {}
  }

  Future<void> _loadTab(int tab) async {
    setState(() => _selectedTab = tab);
    if (tab == 1 && _visits.isEmpty) {
      final res = await ApiClient.instance.post(
        ApiEndpoints.homeCareVisitList,
        body: {'institute_package_bookings_id': _listId},
      );
      if (mounted && res is Map && res['obj'] is List) {
        setState(() {
          _visits = (res['obj'] as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .where((v) {
                final pid =
                    int.tryParse(v['provider_id']?.toString() ?? '-1') ?? -1;
                return pid != -1 && pid != 0;
              })
              .toList();
        });
      }
    } else if (tab == 2 && _docs.isEmpty) {
      final res = await ApiClient.instance.post(
        ApiEndpoints.homeVisitPackageDocList,
        body: {'institute_package_bookings_id': _listId},
      );
      if (mounted && res is Map && res['obj'] is List) {
        setState(() {
          _docs = (res['obj'] as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
        });
      }
    }
  }

  Future<void> _requestCancellation() async {
    final s = AppStrings.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(s.get('lblRequestCancelPackageConfirmation')),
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
        ApiEndpoints.homeCarePackageBookingCancellation,
        body: {'id': _listId},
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

  Future<void> _downloadDoc(int docId) async {
    final s = AppStrings.of(context);
    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      final file = await ApiClient.instance.downloadAndDetectFile(
        'api/v1/instituteDocument/viewFileById',
        queryParams: {'document_id': docId},
        baseFileName: '${_listId}_VisitDocument',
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
    final cancelReq = int.tryParse(
            b['cancellation_request_status']?.toString() ?? '0') ??
        0;
    final rejected = int.tryParse(b['rejected']?.toString() ?? '0') ?? 0;

    final desc = html_parser
            .parse(_packageDetail?['description']?.toString() ?? '')
            .body
            ?.text ??
        '';
    final bullets = (_packageDetail?['bullet_points']?.toString() ?? '')
        .split(';')
        .where((e) => e.trim().isNotEmpty)
        .toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          const EvmPlusRedWatermark(),
          Column(
            children: [
              EvmAppHeader(
                title: s.get('lblHomecarePackageDetails'),
                onBack: () => Navigator.of(context).pop(false),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
                child: SegmentedControlRow(
                  labels: [
                    s.get('lblInfo'),
                    s.get('lblVisits'),
                    s.get('lblDocsNotes'),
                  ],
                  selectedIndex: _selectedTab,
                  onChanged: _loadTab,
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(14),
                  children: [
                    if (_selectedTab == 0) ...[
                      EvmCard(
                        padding: EdgeInsets.zero,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(13),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                height: 170,
                                width: double.infinity,
                                child: AuthNetworkImage(
                                  endpoint: ApiEndpoints.homeCareProfilePic,
                                  queryParams: {
                                    'userId': _instId,
                                    'docType': 'InstitutePic',
                                  },
                                  placeholderAsset:
                                      'assets/images/homecare_default_profile_image.png',
                                  width: double.infinity,
                                  height: 170,
                                ),
                              ),
                              const Divider(
                                height: 1,
                                thickness: 1,
                                color: AppColors.cardStroke,
                              ),
                              if (_instituteDetail != null)
                                Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Text(
                                    _instituteDetail!['institute_name']
                                            ?.toString() ??
                                        '',
                                    style: const TextStyle(
                                      fontFamily: 'Montserrat',
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                      color: AppColors.blue,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      EvmCard(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const CircleIconBadge(
                              icon: Icons.location_on,
                              size: 24,
                              iconSize: 13,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    s.get('lblServingAddress'),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.greyDark,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${b['patient_address'] ?? '-'}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.black,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      EvmCard(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          children: [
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
                                    'Purchased: ${b['purchased_date'] ?? '-'}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.black,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                const CircleIconBadge(
                                  icon: Icons.event_available,
                                  size: 24,
                                  iconSize: 13,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Start: ${b['start_date'] ?? '-'}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.black,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (cancelReq == 1 || rejected == 1) ...[
                        const SizedBox(height: 10),
                        EvmCard(
                          padding: const EdgeInsets.all(14),
                          child: Text(
                            rejected == 1
                                ? s.get('lblPackageBookingRejected')
                                : (int.tryParse(
                                            b['cancellation_approval_status']
                                                    ?.toString() ??
                                                '0') ==
                                        1
                                    ? s.get('lblCancellationStatusAccepted')
                                    : s.get('lblCancellationStatusPending')),
                            style: const TextStyle(
                              color: AppColors.red,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      EvmCard(
                        padding: EdgeInsets.zero,
                        child: Theme(
                          data: Theme.of(context).copyWith(
                            dividerColor: Colors.transparent,
                          ),
                          child: ExpansionTile(
                            initiallyExpanded: true,
                            title: Text(
                              (_packageDetail?['display_name'] ??
                                      _packageDetail?['name'] ??
                                      '')
                                  .toString(),
                              style: const TextStyle(
                                fontFamily: 'Montserrat',
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                color: AppColors.blue,
                              ),
                            ),
                            children: [
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(14, 0, 14, 14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (desc.isNotEmpty) ...[
                                      const DashedDividerHorizontal(),
                                      const SizedBox(height: 6),
                                      Text(desc),
                                    ],
                                    if (bullets.isNotEmpty) ...[
                                      const SizedBox(height: 8),
                                      ...bullets
                                          .map((e) => Text('• ${e.trim()}')),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (cancelReq == 0 && rejected == 0) ...[
                        const SizedBox(height: 16),
                        EvmGradientButton(
                          text: s.get('lblRequestForCancellation'),
                          onPressed: _requestCancellation,
                        ),
                      ],
                    ],
                    if (_selectedTab == 1)
                      if (_visits.isEmpty)
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(s.get('lblNoVisitsScheduleCreated')),
                          ),
                        )
                      else
                        ..._visits.map((v) {
                          final comp = int.tryParse(
                                  v['completion_status']?.toString() ?? '0') ??
                              0;
                          final title =
                              '${v['provider_type_initial'] ?? ''} ${v['provider_name'] ?? ''}'
                                  .trim();
                          final dt = DateTimeUtils.formatAppointmentDateTime(
                              v['slot_datetime']?.toString());
                          final qualSpec = [
                            v['provider_qualification'],
                            v['provider_speciality'],
                          ]
                              .where((e) =>
                                  e != null &&
                                  e.toString().isNotEmpty &&
                                  e.toString() != 'null')
                              .join(' - ');
                          return EvmCard(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    const CircleIconBadge(
                                      icon: Icons.medical_services_outlined,
                                      size: 40,
                                      iconSize: 20,
                                    ),
                                    const SizedBox(width: 10),
                                    const DashedDividerVertical(height: 52),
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
                                              color: AppColors.blue,
                                            ),
                                          ),
                                          if (qualSpec.isNotEmpty)
                                            Text(
                                              qualSpec,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: AppColors.lightBlue,
                                              ),
                                            ),
                                          const SizedBox(height: 4),
                                          Row(
                                            children: [
                                              const CircleIconBadge(
                                                icon: Icons.calendar_today,
                                                size: 18,
                                                iconSize: 10,
                                              ),
                                              const SizedBox(width: 5),
                                              Expanded(
                                                child: Text(
                                                  dt,
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    color: AppColors.greyDark,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                comp == 0
                                    ? Container(
                                        height: 38,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: AppColors.grey,
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        child: Text(
                                          s.get('lblVisitPending'),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12.5,
                                            color: AppColors.black,
                                          ),
                                        ),
                                      )
                                    : EvmGradientButton(
                                        text: s.get('lblViewDetails'),
                                        height: 38,
                                        onPressed: () {
                                          Navigator.of(context).push(
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  HomeVisitDetailsScreen(
                                                detailsBundle: {
                                                  'isComeFromMainList': false,
                                                  'id': v['id'],
                                                  'list_id': _listId,
                                                  'institute_package_id':
                                                      _pkgId,
                                                  'institute_id': _instId,
                                                  'title': title,
                                                  'speciality':
                                                      v['provider_speciality'],
                                                  'dateTime': dt,
                                                  'desc': v['agenda'],
                                                },
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                              ],
                            ),
                          );
                        }),
                    if (_selectedTab == 2)
                      if (_docs.isEmpty)
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(s.get('lblNoDocsNotesUploadedYet')),
                          ),
                        )
                      else
                        ..._docs.map((d) {
                          final docId = int.tryParse(
                                  d['document_id']?.toString() ?? '0') ??
                              0;
                          final fileName = d['file_name']?.toString() ?? 'null';
                          final canDownload = docId != 0 &&
                              fileName.isNotEmpty &&
                              fileName != 'null';
                          final ts = DateTimeUtils.utcToEatFormatted(
                              d['created_timestamp']?.toString(),
                              outputPattern: 'MM/dd/yyyy');
                          return EvmCard(
                            margin: const EdgeInsets.only(bottom: 12),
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
                                          if ((d['description']?.toString() ??
                                                  '')
                                              .isNotEmpty)
                                            Text(
                                              d['description']?.toString() ??
                                                  '',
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
                                          errorBuilder: (_, __, ___) =>
                                              const Icon(Icons.download,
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
