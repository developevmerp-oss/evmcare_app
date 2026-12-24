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
  Map<String, dynamic>? _instituteStats;
  List<Map<String, dynamic>> _visits = [];
  List<Map<String, dynamic>> _docs = [];

  int _selectedTab = 0; // 0=Info, 1=Visits, 2=Docs/Notes
  bool _loadingHeader = true;
  bool _loadingVisits = false;
  bool _loadingDocs = false;
  bool _visitsLoadedOnce = false;
  bool _docsLoadedOnce = false;

  int get _listId =>
      int.tryParse(widget.detailsBundle['list_id']?.toString() ?? '0') ?? 0;
  int get _instId =>
      int.tryParse(widget.detailsBundle['institute_id']?.toString() ?? '0') ??
      0;
  int get _pkgId =>
      int.tryParse(
        widget.detailsBundle['institute_package_id']?.toString() ?? '0',
      ) ??
      0;

  @override
  void initState() {
    super.initState();
    _loadHeaderData();
  }

  Future<void> _loadHeaderData() async {
    if (_packageDetail == null && mounted) {
      setState(() => _loadingHeader = true);
    }
    try {
      final results = await Future.wait([
        ApiClient.instance.post(
          ApiEndpoints.homeVisitPackageDetail,
          body: {'id': _pkgId, 'deleted': 0, 'status': 1},
        ),
        ApiClient.instance.post(
          ApiEndpoints.homeCareDetails,
          body: {'id': _instId},
        ),
        ApiClient.instance.post(
          ApiEndpoints.homeCareState,
          body: {'id': _instId},
        ),
      ]);
      if (!mounted) return;
      setState(() {
        if (results[0] is Map && results[0]['obj'] is Map) {
          _packageDetail = Map<String, dynamic>.from(results[0]['obj'] as Map);
        }
        if (results[1] is Map && results[1]['obj'] is Map) {
          _instituteDetail = Map<String, dynamic>.from(
            results[1]['obj'] as Map,
          );
        }
        if (results[2] is Map && results[2]['obj'] is Map) {
          _instituteStats = Map<String, dynamic>.from(results[2]['obj'] as Map);
        }
      });
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingHeader = false);
    }
  }

  Future<void> _fetchVisits() async {
    if (mounted) setState(() => _loadingVisits = true);
    try {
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
    } catch (_) {
    } finally {
      if (mounted) {
        setState(() {
          _loadingVisits = false;
          _visitsLoadedOnce = true;
        });
      }
    }
  }

  Future<void> _fetchDocs() async {
    if (mounted) setState(() => _loadingDocs = true);
    try {
      if (!_visitsLoadedOnce && !_loadingVisits) {
        await _fetchVisits();
      }
      final visitIds = _visits
          .map((v) => int.tryParse(v['id']?.toString() ?? '0') ?? 0)
          .where((id) => id > 0)
          .toSet()
          .toList();

      final futures = <Future<({bool isNote, dynamic res})>>[
        ApiClient.instance
            .post(
              ApiEndpoints.homeVisitPackageDocList,
              body: {'institute_package_bookings_id': _listId},
            )
            .then((r) => (isNote: false, res: r))
            .catchError((_) => (isNote: false, res: null)),
        ApiClient.instance
            .post(
              ApiEndpoints.homeVisitPackageNoteList,
              body: {'institute_package_bookings_id': _listId},
            )
            .then((r) => (isNote: true, res: r))
            .catchError((_) => (isNote: true, res: null)),
        for (final vid in visitIds) ...[
          ApiClient.instance
              .post(
                ApiEndpoints.homeVisitPackageDocList,
                body: {'institute_home_visit_id': vid},
              )
              .then((r) => (isNote: false, res: r))
              .catchError((_) => (isNote: false, res: null)),
          ApiClient.instance
              .post(
                ApiEndpoints.homeVisitPackageNoteList,
                body: {'institute_home_visit_id': vid},
              )
              .then((r) => (isNote: true, res: r))
              .catchError((_) => (isNote: true, res: null)),
        ],
      ];

      final responses = await Future.wait(futures);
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

      final sorted = merged.values.toList()
        ..sort((a, b) {
          final aId = int.tryParse(a['id']?.toString() ?? '0') ?? 0;
          final bId = int.tryParse(b['id']?.toString() ?? '0') ?? 0;
          return bId.compareTo(aId);
        });

      setState(() {
        _docs = sorted;
      });
    } catch (_) {
    } finally {
      if (mounted) {
        setState(() {
          _loadingDocs = false;
          _docsLoadedOnce = true;
        });
      }
    }
  }

  Future<void> _onRefresh() async {
    if (_selectedTab == 0) {
      await _loadHeaderData();
    } else if (_selectedTab == 1) {
      await Future.wait([_loadHeaderData(), _fetchVisits()]);
    } else {
      await Future.wait([_loadHeaderData(), _fetchDocs()]);
    }
  }

  Future<void> _loadTab(int tab) async {
    setState(() => _selectedTab = tab);
    if (tab == 1 && !_visitsLoadedOnce && !_loadingVisits) {
      await _fetchVisits();
    } else if (tab == 2 && !_docsLoadedOnce && !_loadingDocs) {
      await _fetchDocs();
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

  Future<void> _downloadDoc(Map<String, dynamic> doc) async {
    final s = AppStrings.of(context);
    final fileName = doc['file_name']?.toString().trim() ?? '';
    final docId =
        int.tryParse((doc['document_id'] ?? doc['id'])?.toString() ?? '0') ?? 0;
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
    final cancelReq =
        int.tryParse(b['cancellation_request_status']?.toString() ?? '0') ?? 0;
    final rawRejected = int.tryParse(b['rejected']?.toString() ?? '0') ?? 0;
    final rawCancelReason = b['cancellation_reason']?.toString() ?? '';
    final rawRejectedReason = b['rejected_reason']?.toString() ?? '';
    final hasCancelReason = rawCancelReason.isNotEmpty &&
        rawCancelReason.toLowerCase() != 'null';
    final hasRejectedReason = rawRejectedReason.isNotEmpty &&
        rawRejectedReason.toLowerCase() != 'null';
    final rejected = (rawRejected == 1 ||
            (cancelReq == 0 && (hasCancelReason || hasRejectedReason)))
        ? 1
        : 0;
    final isCompleted = rejected == 0 &&
        cancelReq == 0 &&
        (int.tryParse(b['is_completed']?.toString() ?? '0') ?? 0) == 1;

    final desc =
        html_parser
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
                child: RefreshIndicator(
                  color: AppColors.blue,
                  backgroundColor: AppColors.white,
                  onRefresh: _onRefresh,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      MediaQuery.sizeOf(context).width < 360 ? 12 : 14,
                      14,
                      MediaQuery.sizeOf(context).width < 360 ? 12 : 14,
                      MediaQuery.paddingOf(context).bottom + 16,
                    ),
                    children: [
                      if (_selectedTab == 0)
                        if (_loadingHeader && _packageDetail == null)
                          EvmShimmerList(
                            count: MediaQuery.sizeOf(context).width < 360
                                ? 4
                                : 5,
                            height: MediaQuery.sizeOf(context).width < 360
                                ? 120
                                : 140,
                          )
                        else ...[
                          EvmCard(
                            padding: EdgeInsets.zero,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(13),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Stack(
                                    children: [
                                      SizedBox(
                                        height:
                                            MediaQuery.sizeOf(context).width <
                                                360
                                            ? 185
                                            : 220,
                                        width: double.infinity,
                                        child: AuthNetworkImage(
                                          endpoint:
                                              ApiEndpoints.homeCareProfilePic,
                                          queryParams: {
                                            'userId': _instId,
                                            'docType': 'PackagePic$_pkgId',
                                          },
                                          placeholderAsset: 'assets/images/homecare_default_profile_image.png',
                                          width: double.infinity,
                                          height:
                                              MediaQuery.sizeOf(context).width <
                                                  360
                                              ? 185
                                              : 220,
                                        ),
                                      ),
                                      const Positioned(
                                        top: 10,
                                        right: 10,
                                        child: VerifiedProfileBadge(),
                                      ),
                                    ],
                                  ),
                                  const Divider(
                                    height: 1,
                                    thickness: 1,
                                    color: AppColors.cardStroke,
                                  ),
                                  if (_instituteDetail != null)
                                    _buildInstituteInfoCardContent(context, s),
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
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        s.get('lblServingAddress'),
                                        style: TextStyle(
                                          fontFamily: 'Montserrat',
                                          fontSize:
                                              MediaQuery.sizeOf(context).width <
                                                  360
                                              ? 12.5
                                              : 13,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.black,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${b['patient_address'] ?? '-'}',
                                        style: TextStyle(
                                          fontFamily: 'Montserrat',
                                          fontSize:
                                              MediaQuery.sizeOf(context).width <
                                                  360
                                              ? 12.5
                                              : 13.5,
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
                                        '${b['purchased_date'] ?? '-'}',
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
                                        '${b['start_date'] ?? '-'}',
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
                          if (cancelReq == 1 ||
                              rejected == 1 ||
                              isCompleted) ...[
                            const SizedBox(height: 10),
                            Builder(
                              builder: (ctx) {
                                final isSmall =
                                    MediaQuery.sizeOf(ctx).width < 360;
                                final cancelApp = int.tryParse(
                                        b['cancellation_approval_status']
                                                ?.toString() ??
                                            '0') ??
                                    0;
                                final refundedAmount = double.tryParse(
                                        b['refunded_amount']?.toString() ??
                                            '0') ??
                                    0;
                                final paymentStatus = int.tryParse(
                                        b['payment_status']?.toString() ??
                                            '0') ??
                                    0;
                                final refundType =
                                    b['refund_type']?.toString() ?? '';
                                final refundAcc =
                                    b['refund_account_number']?.toString() ??
                                        '';
                                final rejectedReason =
                                    b['rejected_reason']?.toString() ?? '';
                                final cancelReason =
                                    b['cancellation_reason']?.toString() ?? '';
                                final effectiveRejectReason =
                                    (rejectedReason.isNotEmpty &&
                                            rejectedReason != 'null')
                                        ? rejectedReason
                                        : ((cancelReason.isNotEmpty &&
                                                cancelReason != 'null')
                                            ? cancelReason
                                            : '');

                                return EvmCard(
                                  padding: EdgeInsets.all(isSmall ? 12 : 14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        rejected == 1
                                            ? s.get('lblPackageBookingRejected')
                                            : isCompleted
                                                ? s.get('lblPackageCompleted')
                                                : (cancelApp == 1
                                                    ? s.get(
                                                        'lblCancellationStatusAccepted')
                                                    : s.get(
                                                        'lblCancellationStatusPending')),
                                        style: TextStyle(
                                          color: isCompleted
                                              ? AppColors.green
                                              : AppColors.red,
                                          fontWeight: FontWeight.bold,
                                          fontSize: isSmall ? 13 : 14,
                                        ),
                                      ),
                                      if (rejected == 1 &&
                                          effectiveRejectReason.isNotEmpty) ...[
                                        const SizedBox(height: 6),
                                        Text(
                                          '${s.get('lblRejectedReason')}: $effectiveRejectReason',
                                          style: TextStyle(
                                            fontSize: isSmall ? 12 : 12.5,
                                            color: AppColors.greyDark,
                                          ),
                                        ),
                                      ] else if (rejected != 1 &&
                                          cancelReason.isNotEmpty &&
                                          cancelReason != 'null') ...[
                                        const SizedBox(height: 6),
                                        Text(
                                          cancelReason,
                                          style: TextStyle(
                                            fontSize: isSmall ? 12 : 12.5,
                                            color: AppColors.greyDark,
                                          ),
                                        ),
                                      ],
                                      if (cancelApp == 1 &&
                                          rejected != 1 &&
                                          refundedAmount == 0) ...[
                                        const SizedBox(height: 6),
                                        Text(
                                          s.get('lblNotEligibleForRefund'),
                                          style: TextStyle(
                                            fontSize: isSmall ? 12 : 12.5,
                                            color: AppColors.greyDark,
                                          ),
                                        ),
                                      ],
                                      if (!isCompleted &&
                                          (paymentStatus == -1 ||
                                              paymentStatus == -2)) ...[
                                        const SizedBox(height: 6),
                                        Text(
                                          refundType == '1'
                                              ? '${refundAcc.replaceAll(RegExp(r'.(?=.{4})'), 'x')} ${paymentStatus == -1 ? '(Pending)' : '(Success)'}'
                                              : s.get(
                                                  'lblRefundToWalletSuccess'),
                                          style: TextStyle(
                                            color: AppColors.green,
                                            fontWeight: FontWeight.w600,
                                            fontSize: isSmall ? 12.5 : 13,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                );
                              },
                            ),
                          ],
                          const SizedBox(height: 10),
                          EvmCard(
                            padding: EdgeInsets.zero,
                            child: Theme(
                              data: Theme.of(context)
                                  .copyWith(dividerColor: Colors.transparent),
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
                                subtitle:
                                    (_packageDetail?['institute_package_category_name']
                                                ?.toString() ??
                                            '')
                                        .isNotEmpty
                                    ? Text(
                                        _packageDetail!['institute_package_category_name']
                                            .toString(),
                                        style: const TextStyle(
                                          fontFamily: 'Montserrat',
                                          fontWeight: FontWeight.w600,
                                          fontSize: 12.5,
                                          color: AppColors.black,
                                        ),
                                      )
                                    : null,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      14,
                                      0,
                                      14,
                                      14,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        if (desc.isNotEmpty) ...[
                                          const DashedDividerHorizontal(),
                                          const SizedBox(height: 6),
                                          Text(desc),
                                        ],
                                        if (bullets.isNotEmpty) ...[
                                          const SizedBox(height: 8),
                                          ...bullets.map(
                                            (e) => Text('• ${e.trim()}'),
                                          ),
                                        ],
                                        ..._buildPackageVisitRows(context, s),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (cancelReq == 0 &&
                              rejected == 0 &&
                              !isCompleted) ...[
                            const SizedBox(height: 16),
                            EvmGradientButton(
                              text: s.get('lblRequestForCancellation'),
                              onPressed: _requestCancellation,
                            ),
                          ],
                        ],
                      if (_selectedTab == 1)
                        if (_loadingVisits && _visits.isEmpty)
                          EvmShimmerList(
                            count: 5,
                            height: MediaQuery.sizeOf(context).width < 360
                                ? 115
                                : 130,
                          )
                        else if (_visits.isEmpty)
                          Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Text(s.get('lblNoVisitsScheduleCreated')),
                            ),
                          )
                        else
                          ..._visits.map((v) {
                            final comp =
                                int.tryParse(
                                  v['completion_status']?.toString() ?? '0',
                                ) ??
                                0;
                            final title =
                                '${v['provider_type_initial'] ?? ''} ${v['provider_name'] ?? ''}'
                                    .trim();
                            final dt = DateTimeUtils.formatAppointmentDateTime(
                              v['slot_datetime']?.toString(),
                            );
                            final qualSpec =
                                [
                                      v['provider_qualification'],
                                      v['provider_speciality'],
                                    ]
                                    .where(
                                      (e) =>
                                          e != null &&
                                          e.toString().isNotEmpty &&
                                          e.toString() != 'null',
                                    )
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
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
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
                                                        'isComeFromMainList':
                                                            false,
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
                        if (_loadingDocs && _docs.isEmpty)
                          EvmShimmerList(
                            count: 4,
                            height: MediaQuery.sizeOf(context).width < 360
                                ? 95
                                : 110,
                          )
                        else if (_docs.isEmpty)
                          Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Text(s.get('lblNoDocsNotesUploadedYet')),
                            ),
                          )
                        else
                          ..._docs.map((d) {
                            final fileName =
                                d['file_name']?.toString().trim() ?? '';
                            final canDownload =
                                fileName.isNotEmpty &&
                                fileName.toLowerCase() != 'null';
                            final ts = DateTimeUtils.formatDateOnly(
                              d['created_timestamp']?.toString(),
                            );
                            return EvmCard(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Image.asset(
                                        'assets/images/pdf.png',
                                        width: 34,
                                        height: 34,
                                        errorBuilder: (_, __, ___) =>
                                            const Icon(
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
                                      if (canDownload) ...[
                                        const SizedBox(width: 8),
                                        InkWell(
                                          onTap: () => _downloadDoc(d),
                                          borderRadius: BorderRadius.circular(
                                            20,
                                          ),
                                          child: Container(
                                            padding: EdgeInsets.symmetric(
                                              horizontal:
                                                  MediaQuery.sizeOf(context)
                                                          .width <
                                                      360
                                                  ? 10
                                                  : 12,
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
                                                if (MediaQuery.sizeOf(context)
                                                        .width >=
                                                    360) ...[
                                                  const SizedBox(width: 4),
                                                  const Text(
                                                    'Download',
                                                    style: TextStyle(
                                                      fontFamily: 'Montserrat',
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.bold,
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
                                  const DashedDividerHorizontal(
                                    marginVertical: 8,
                                  ),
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
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _buildPackageVisitRows(BuildContext context, AppStrings s) {
    final pkg = _packageDetail;
    if (pkg == null) return const [];
    final isSmall = MediaQuery.sizeOf(context).width < 360;
    final docVisits =
        int.tryParse(pkg['doctor_visits_count']?.toString() ?? '0') ?? 0;
    final paVisits =
        int.tryParse(
          pkg['physician_assistant_visits_count']?.toString() ?? '0',
        ) ??
        0;
    final npVisits =
        int.tryParse(pkg['nursing_provider_visits_count']?.toString() ?? '0') ??
        0;

    final rows = <Widget>[];
    for (final entry in <(String, int)>[
      (s.get('lblDoctorVisits'), docVisits),
      (s.get('lblPhysicianAssistantVisits'), paVisits),
      (s.get('lblNursingPractitionerVisits'), npVisits),
    ]) {
      if (entry.$2 <= 0) continue;
      rows.add(const SizedBox(height: 8));
      rows.add(
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: isSmall ? 12 : 14,
            vertical: isSmall ? 11 : 13,
          ),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.cardStroke),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  entry.$1,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: isSmall ? 12 : 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.blue,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${entry.$2}',
                style: TextStyle(
                  fontFamily: 'Montserrat',
                  fontSize: isSmall ? 12 : 12.5,
                  fontWeight: FontWeight.bold,
                  color: AppColors.blue,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return rows;
  }

  Widget _buildInstituteInfoCardContent(BuildContext context, AppStrings s) {
    final inst = _instituteDetail!;
    final isSmall = MediaQuery.sizeOf(context).width < 360;
    final name = inst['institute_name']?.toString() ?? '';
    final subType = inst['institute_subtype_name']?.toString() ?? '';
    final rawSpecs = inst['institute_specialities'];
    final specText = rawSpecs is List
        ? rawSpecs
              .map(
                (e) =>
                    (e is Map ? (e['display_name'] ?? e['name']) : e)
                        ?.toString() ??
                    '',
              )
              .where((t) => t.isNotEmpty && t != 'null')
              .join(' • ')
        : (rawSpecs?.toString() ?? '');
    final address =
        [inst['street'], inst['city'], inst['region'], inst['country']]
            .where(
              (e) =>
                  e != null &&
                  e.toString().isNotEmpty &&
                  e.toString() != 'null',
            )
            .join(', ');

    final profCount =
        (inst['linked_providers_count'] ??
                _instituteStats?['linked_providers_count'] ??
                0)
            .toString();
    final treatedCount =
        (inst['patients_treated_count'] ??
                _instituteStats?['patients_treated_count'] ??
                0)
            .toString();

    return Padding(
      padding: EdgeInsets.all(isSmall ? 12 : 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            name,
            style: TextStyle(
              fontFamily: 'Montserrat',
              fontWeight: FontWeight.bold,
              fontSize: isSmall ? 15 : 16,
              color: AppColors.blue,
            ),
          ),
          if (subType.isNotEmpty && subType != 'null') ...[
            const SizedBox(height: 2),
            Text(
              subType,
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: isSmall ? 12 : 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.lightBlue,
              ),
            ),
          ],
          if (specText.isNotEmpty && specText != 'null') ...[
            const SizedBox(height: 6),
            Text(
              specText,
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: isSmall ? 11.5 : 12.5,
                color: AppColors.black,
              ),
            ),
          ],
          const SizedBox(height: 10),
          IntrinsicHeight(
            child: Row(
              children: [
                Expanded(
                  child: RichText(
                    text: TextSpan(
                      style: TextStyle(
                        fontFamily: 'Montserrat',
                        fontSize: isSmall ? 11.5 : 12.5,
                        color: AppColors.black,
                      ),
                      children: [
                        TextSpan(
                          text: '$profCount ',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppColors.lightBlue,
                          ),
                        ),
                        TextSpan(text: s.get('lblMedicalProfessionals')),
                      ],
                    ),
                  ),
                ),
                const VerticalDivider(
                  width: 16,
                  thickness: 1,
                  color: AppColors.cardStroke,
                ),
                Expanded(
                  child: RichText(
                    text: TextSpan(
                      style: TextStyle(
                        fontFamily: 'Montserrat',
                        fontSize: isSmall ? 11.5 : 12.5,
                        color: AppColors.black,
                      ),
                      children: [
                        TextSpan(
                          text: '$treatedCount ',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppColors.lightBlue,
                          ),
                        ),
                        const TextSpan(text: 'Patients Treated'),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (address.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const CircleIconBadge(
                  icon: Icons.location_on,
                  size: 22,
                  iconSize: 12,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    address,
                    style: TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: isSmall ? 11.5 : 12.5,
                      color: AppColors.black,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
