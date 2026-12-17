import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/utils/date_time_utils.dart';
import '../../core/widgets/circular_loader.dart';
import '../../core/widgets/common_widgets.dart';

/// Exact port of Android `Fragment_Appointment_Lab_Reports` & `Fragment_Appointment_Imagine_Center_Reports`.
class AppointmentReportsScreen extends StatefulWidget {
  final bool isImaging;
  final Map<String, dynamic> args;

  const AppointmentReportsScreen({
    super.key,
    required this.isImaging,
    required this.args,
  });

  @override
  State<AppointmentReportsScreen> createState() =>
      _AppointmentReportsScreenState();
}

class _AppointmentReportsScreenState extends State<AppointmentReportsScreen> {
  List<Map<String, dynamic>> _reports = [];
  bool _loading = true;

  int get _bookingId =>
      int.tryParse(widget.args['id']?.toString() ?? '0') ?? 0;
  int get _centerId => int.tryParse((widget.isImaging
              ? widget.args['imaging_center_id']
              : widget.args['laboratory_id'])
          ?.toString() ??
      '0') ??
      0;

  @override
  void initState() {
    super.initState();
    _loadReports();
  }

  Future<void> _loadReports() async {
    setState(() => _loading = true);
    try {
      final res = await ApiClient.instance.post(
        widget.isImaging
            ? ApiEndpoints.getImagineCenterReports
            : ApiEndpoints.getLaboratoryReports,
        body: {
          widget.isImaging
              ? 'imagingcenter_slots_booking_id'
              : 'laboratory_slots_booking_id': _bookingId,
        },
      );
      if (!mounted) return;
      final list = res is List
          ? res.map((e) => Map<String, dynamic>.from(e as Map)).toList()
          : <Map<String, dynamic>>[];
      setState(() {
        _reports = list;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _downloadReport(String fileUid) async {
    final s = AppStrings.of(context);
    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      final file = await ApiClient.instance.downloadAndDetectFile(
        widget.isImaging
            ? ApiEndpoints.imagingProfilePic
            : ApiEndpoints.laboratoryProfilePic,
        queryParams: {
          'docType': Uri.encodeComponent(fileUid),
          'userId': _centerId,
        },
        baseFileName: '${utf8.encode(fileUid).length}_${fileUid}_Report',
      );
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, s.get('lblFileDownloadedSuccessfully'));
      final res = await OpenFilex.open(file.path);
      if (res.type != ResultType.done && mounted) {
        showToast(context, s.get('lblNoAppFoundToOpenFile'));
      }
    } catch (_) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, s.get('lblDownloadFailed'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final a = widget.args;
    final centerName = (widget.isImaging
                ? a['imagingcenter_name']
                : a['laboratory_name'])
            ?.toString() ??
        '';
    final amountStr = DateTimeUtils.formatAmount(a['amount'], oneDecimal: true);
    final slotDt =
        DateTimeUtils.formatAppointmentDateTime(a['slot_date']?.toString());

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          EvmAppHeader(
            title: a['ViewLabReportTitle']?.toString() ??
                s.get(widget.isImaging
                    ? 'lblImagingCenterReports'
                    : 'lblLaboratoryReports'),
            onBack: () => Navigator.of(context).pop(),
          ),
          Card(
            margin: const EdgeInsets.all(12),
            color: Colors.white,
            child: ListTile(
              leading: AuthNetworkImage(
                endpoint: widget.isImaging
                    ? ApiEndpoints.imagingProfilePic
                    : ApiEndpoints.laboratoryProfilePic,
                queryParams: {'userId': _centerId, 'docType': 'StorePic'},
                placeholderAsset: widget.isImaging
                    ? 'assets/images/imaging_profile.png'
                    : 'assets/images/laboratory_profile.png',
                width: 52,
                height: 52,
              ),
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    margin: const EdgeInsets.only(bottom: 4),
                    decoration: BoxDecoration(
                      color: AppColors.darkBlue.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      s.get(widget.isImaging
                          ? 'lblImagingCenter'
                          : 'lblLaboratoryCenter'),
                      style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: AppColors.darkBlue),
                    ),
                  ),
                  Text(centerName,
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ],
              ),
              subtitle: Text(
                '${a['location'] ?? ''}\n$slotDt\nConsultation Fees: ETB $amountStr',
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const EvmShimmerList(count: 4, height: 80)
                : _reports.isEmpty
                    ? Center(child: Text(s.get('lblRecordNotFound')))
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        itemCount: _reports.length,
                        itemBuilder: (_, i) {
                          final r = _reports[i];
                          final testName = (r[widget.isImaging
                                      ? 'imaging_test_category_name'
                                      : 'lab_test_category_name'] ??
                                  '')
                              .toString();
                          final fileUid = r['file_uid']?.toString() ?? '';
                          return Card(
                            color: Colors.white,
                            child: ListTile(
                              title: Text(testName,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600)),
                              trailing: fileUid.isNotEmpty && fileUid != 'null'
                                  ? IconButton(
                                      icon: const Icon(Icons.download,
                                          color: AppColors.darkBlue),
                                      onPressed: () => _downloadReport(fileUid),
                                    )
                                  : null,
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
