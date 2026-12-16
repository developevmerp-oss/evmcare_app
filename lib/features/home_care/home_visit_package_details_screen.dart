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
  List<Map<String, dynamic>> _notes = [];
  List<Map<String, dynamic>> _docs = [];

  int _selectedTab = 0; // 0=Details, 1=Visits, 2=Notes, 3=Docs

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
              .toList();
        });
      }
    } else if (tab == 2 && _notes.isEmpty) {
      final res = await ApiClient.instance.post(
        ApiEndpoints.homeVisitPackageNoteList,
        body: {},
      );
      if (mounted && res is Map && res['obj'] is List) {
        setState(() {
          _notes = (res['obj'] as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
        });
      }
    } else if (tab == 3 && _docs.isEmpty) {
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
      body: Column(
        children: [
          EvmAppHeader(
            title: s.get('lblHomecarePackageDetails'),
            onBack: () => Navigator.of(context).pop(false),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ChoiceChip(
                    label: Text(s.get('lblViewDetails')),
                    selected: _selectedTab == 0,
                    onSelected: (_) => _loadTab(0),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: Text(s.get('lblVisits')),
                    selected: _selectedTab == 1,
                    onSelected: (_) => _loadTab(1),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Notes'),
                    selected: _selectedTab == 2,
                    onSelected: (_) => _loadTab(2),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Docs & Notes'),
                    selected: _selectedTab == 3,
                    onSelected: (_) => _loadTab(3),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(14),
              children: [
                if (_selectedTab == 0) ...[
                  Card(
                    color: Colors.white,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            (_packageDetail?['display_name'] ??
                                    _packageDetail?['name'] ??
                                    '')
                                .toString(),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: AppColors.primary,
                            ),
                          ),
                          if (_instituteDetail != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              _instituteDetail!['institute_name']?.toString() ??
                                  '',
                              style:
                                  const TextStyle(color: AppColors.lightBlue),
                            ),
                          ],
                          const SizedBox(height: 6),
                          Text('Address: ${b['patient_address'] ?? ''}'),
                          Text(
                              'Purchased: ${b['purchased_date'] ?? ''} | Start: ${b['start_date'] ?? ''}'),
                          if (desc.isNotEmpty) ...[
                            const Divider(),
                            Text(desc),
                          ],
                          if (bullets.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            ...bullets.map((e) => Text('• ${e.trim()}')),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (cancelReq == 0 && rejected == 0) ...[
                    const SizedBox(height: 16),
                    OutlinedButton(
                      style:
                          OutlinedButton.styleFrom(foregroundColor: AppColors.red),
                      onPressed: _requestCancellation,
                      child: Text(s.get('lblRequestForCancellation')),
                    ),
                  ],
                ],
                if (_selectedTab == 1)
                  ..._visits.map((v) {
                    final comp = int.tryParse(
                            v['completion_status']?.toString() ?? '0') ??
                        0;
                    final title =
                        '${v['provider_type_initial'] ?? ''} ${v['provider_name'] ?? ''}'
                            .trim();
                    final dt = DateTimeUtils.formatAppointmentDateTime(
                        v['slot_datetime']?.toString());
                    return Card(
                      color: Colors.white,
                      child: ListTile(
                        title: Text(title),
                        subtitle: Text('${v['provider_speciality'] ?? ''}\n$dt'),
                        trailing: ElevatedButton(
                          onPressed: comp == 0
                              ? null
                              : () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => HomeVisitDetailsScreen(
                                        detailsBundle: {
                                          'isComeFromMainList': false,
                                          'id': v['id'],
                                          'list_id': _listId,
                                          'institute_package_id': _pkgId,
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
                          child: Text(comp == 0
                              ? s.get('lblVisitPending')
                              : s.get('lblViewDetails')),
                        ),
                      ),
                    );
                  }),
                if (_selectedTab == 2)
                  ..._notes.map((n) => Card(
                        color: Colors.white,
                        child: ListTile(
                          title: Text(n['title']?.toString() ?? ''),
                          subtitle: Text(
                              '${n['note'] ?? ''}\n${n['provider_type_initial'] ?? ''} ${n['provider_name'] ?? ''} • ${n['visit_date'] ?? ''}'),
                        ),
                      )),
                if (_selectedTab == 3)
                  ..._docs.map((d) {
                    final docId =
                        int.tryParse(d['document_id']?.toString() ?? '0') ?? 0;
                    return Card(
                      color: Colors.white,
                      child: ListTile(
                        title: Text(d['title']?.toString() ?? ''),
                        subtitle: Text(d['description']?.toString() ?? ''),
                        trailing: docId != 0
                            ? IconButton(
                                icon: const Icon(Icons.download,
                                    color: AppColors.darkBlue),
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
