import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/utils/date_time_utils.dart';
import '../../core/widgets/circular_loader.dart';
import '../../core/widgets/common_widgets.dart';
import 'appointment_filter_screen.dart';
import 'appointment_reports_screen.dart';
import 'bank_list_screen.dart';

/// Exact port of Android `Fragment_Institute_Appointment_List.java`.
class InstituteAppointmentListScreen extends StatefulWidget {
  final VoidCallback onMenuPressed;
  const InstituteAppointmentListScreen({super.key, required this.onMenuPressed});

  @override
  State<InstituteAppointmentListScreen> createState() =>
      _InstituteAppointmentListScreenState();
}

class _InstituteAppointmentListScreenState
    extends State<InstituteAppointmentListScreen> {
  final List<Map<String, dynamic>> _items = [];
  int _status = 0; // 0=Scheduled, 1=Completed/Cancelled, -1=Missed
  int _approved = 2;
  int _closed = 2;
  String _filterProviderType = '4,5';
  int _showFamilyBookings = 0;

  Map<String, dynamic>? _filterBundle;
  bool _loading = true;
  bool _hasMore = false;
  int _currentPage = 1;

  @override
  void initState() {
    super.initState();
    _loadAppointments(isFirstLoad: true);
  }

  Future<void> _loadAppointments({required bool isFirstLoad}) async {
    if (isFirstLoad) {
      setState(() {
        _loading = true;
        _currentPage = 1;
        _items.clear();
      });
    }

    final body = <String, dynamic>{
      'status': _status,
      if (_approved != 2) 'approved': _approved,
      if (_closed != 2) 'closed': _closed,
      'filter_provider_type': _filterProviderType,
      'page_no': _currentPage,
      'show_family_bookings': _showFamilyBookings,
    };

    if (_filterBundle != null) {
      final sDate = _filterBundle!['filter_slot_date_start']?.toString() ?? '';
      final eDate = _filterBundle!['filter_slot_date_end']?.toString() ?? '';
      final name = _filterBundle!['NameOfAll']?.toString() ?? '';
      if (sDate.isNotEmpty) body['filter_start_date'] = sDate;
      if (eDate.isNotEmpty) body['filter_end_date'] = eDate;
      if (name.isNotEmpty) body['filter_provider_name'] = name;
    }

    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.appointmentListForAll,
        body: body,
      );
      if (!mounted) return;
      final list = res is List
          ? res.map((e) => Map<String, dynamic>.from(e as Map)).toList()
          : <Map<String, dynamic>>[];
      setState(() {
        _items.addAll(list);
        _hasMore = list.length >= 10;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _cancelAppointment(Map<String, dynamic> appt) async {
    final s = AppStrings.of(context);
    LoadingDialog.show(context, s.get('lblPleaseWait'));
    List<Map<String, dynamic>> reasons = [];
    try {
      final res = await ApiClient.instance
          .get(ApiEndpoints.reasonList, paramString: 'type=5');
      if (res is List) {
        reasons = res.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      }
    } catch (_) {}
    if (!mounted) return;
    LoadingDialog.hide(context);

    int selectedReasonId =
        reasons.isNotEmpty ? (int.tryParse(reasons.first['id']?.toString() ?? '0') ?? 0) : 0;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(s.get('lblCancelAppointment')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(s.get('lblAreYouSureToCancelAppointment')),
              const SizedBox(height: 10),
              if (reasons.isNotEmpty)
                DropdownButtonFormField<int>(
                  value: selectedReasonId,
                  isExpanded: true,
                  items: reasons
                      .map((r) => DropdownMenuItem(
                            value: int.tryParse(r['id']?.toString() ?? '0') ?? 0,
                            child: Text(r['text']?.toString() ?? ''),
                          ))
                      .toList(),
                  onChanged: (v) => setS(() => selectedReasonId = v ?? 0),
                ),
            ],
          ),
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
      ),
    );
    if (confirm != true || !mounted) return;

    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      await ApiClient.instance.post(
        ApiEndpoints.appointmentCancelForAll,
        body: {
          'id': appt['id'],
          'slot_id': appt['slot_id'],
          'reason': selectedReasonId,
        },
      );
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, s.get('lblAppointmentCancelledSuccessfully'));
      _loadAppointments(isFirstLoad: true);
    } on ApiException catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.jsonBody?['msg']?.toString() ?? e.message);
    }
  }

  Future<void> _refundToWallet(int id, int status) async {
    final s = AppStrings.of(context);
    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      final res = await ApiClient.instance
          .post(ApiEndpoints.refundToWallet, body: {'id': id});
      if (!mounted) return;
      LoadingDialog.hide(context);
      if (res is Map && res['response_code']?.toString() == '200') {
        final msg = (status == -3 || status == -4)
            ? s.get('lblRefundToWalletCancelled')
            : s.get('lblRefundToWalletMissed');
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            content: Text(msg),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(s.get('lblOk')),
              ),
            ],
          ),
        );
        _loadAppointments(isFirstLoad: true);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          EvmAppHeader(
            title: s.get('InstituteAppointment'),
            onMenu: widget.onMenuPressed,
            actions: [
              IconButton(
                icon: const Icon(Icons.filter_alt, color: Colors.white),
                onPressed: () async {
                  final res = await Navigator.of(context)
                      .push<Map<String, dynamic>>(
                    MaterialPageRoute(
                      builder: (_) => AppointmentFilterScreen(
                        isProfessional: false,
                        existingFilter: _filterBundle,
                      ),
                    ),
                  );
                  if (res != null) {
                    setState(() {
                      _filterBundle = res['_clear'] == true ? null : res;
                    });
                    _loadAppointments(isFirstLoad: true);
                  }
                },
              ),
            ],
          ),
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Column(
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _InstPill(
                        label: s.get('schedule'),
                        selected: _status == 0,
                        onTap: () {
                          setState(() {
                            _status = 0;
                            _approved = 2;
                            _closed = 2;
                          });
                          _loadAppointments(isFirstLoad: true);
                        },
                      ),
                      _InstPill(
                        label: s.get('completed'),
                        selected: _status == 1 && _approved == 1,
                        onTap: () {
                          setState(() {
                            _status = 1;
                            _approved = 1;
                            _closed = 2;
                          });
                          _loadAppointments(isFirstLoad: true);
                        },
                      ),
                      _InstPill(
                        label: s.get('cancelled'),
                        selected: _status == 1 && _approved == 0,
                        onTap: () {
                          setState(() {
                            _status = 1;
                            _approved = 0;
                            _closed = 2;
                          });
                          _loadAppointments(isFirstLoad: true);
                        },
                      ),
                      _InstPill(
                        label: s.get('lblMissed'),
                        selected: _status == -1,
                        onTap: () {
                          setState(() {
                            _status = -1;
                            _approved = 2;
                            _closed = 2;
                          });
                          _loadAppointments(isFirstLoad: true);
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        label: Text(s.get('lblMyBookings')),
                        selected: _showFamilyBookings == 0,
                        onSelected: (_) {
                          setState(() => _showFamilyBookings = 0);
                          _loadAppointments(isFirstLoad: true);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ChoiceChip(
                        label: Text(s.get('lblFamilyBooking')),
                        selected: _showFamilyBookings == 1,
                        onSelected: (_) {
                          setState(() => _showFamilyBookings = 1);
                          _loadAppointments(isFirstLoad: true);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    _InstPill(
                      label: s.get('lblAll'),
                      selected: _filterProviderType == '4,5',
                      onTap: () {
                        setState(() => _filterProviderType = '4,5');
                        _loadAppointments(isFirstLoad: true);
                      },
                    ),
                    _InstPill(
                      label: s.get('lblDashboardLaboratoryCenters'),
                      selected: _filterProviderType == '4',
                      onTap: () {
                        setState(() => _filterProviderType = '4');
                        _loadAppointments(isFirstLoad: true);
                      },
                    ),
                    _InstPill(
                      label: s.get('lblDashboardImagingCenters'),
                      selected: _filterProviderType == '5',
                      onTap: () {
                        setState(() => _filterProviderType = '5');
                        _loadAppointments(isFirstLoad: true);
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => _loadAppointments(isFirstLoad: true),
              child: _loading
                  ? const EvmShimmerList(count: 6, height: 145)
                  : _items.isEmpty
                      ? ListView(
                          children: [
                            const SizedBox(height: 100),
                            Center(child: Text(s.get('lblRecordNotFound'))),
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(12),
                          itemCount: _items.length + (_hasMore ? 1 : 0),
                          itemBuilder: (_, i) {
                            if (i == _items.length) {
                              return ElevatedButton(
                                onPressed: () {
                                  _currentPage++;
                                  _loadAppointments(isFirstLoad: false);
                                },
                                child: Text(s.get('lblLoadMore')),
                              );
                            }

                            final item = _items[i];
                            final id =
                                int.tryParse(item['id']?.toString() ?? '0') ??
                                    0;
                            final slotId = int.tryParse(
                                    item['slot_id']?.toString() ?? '0') ??
                                0;
                            final pType = int.tryParse(
                                    item['provider_type']?.toString() ?? '4') ??
                                4;
                            final providerId = int.tryParse(
                                    item['provider_id']?.toString() ?? '0') ??
                                0;
                            final status = int.tryParse(
                                    item['status']?.toString() ?? '0') ??
                                0;
                            final approved = int.tryParse(
                                    item['approved']?.toString() ?? '0') ??
                                0;
                            final paymentStatus = int.tryParse(
                                    item['payment_status']?.toString() ??
                                        '0') ??
                                0;
                            final isImaging = pType == 5 ||
                                item['provider_type_title']?.toString() ==
                                    'imagingcenter';
                            final formattedDate =
                                DateTimeUtils.formatAppointmentDateTime(
                                    item['slot_date']?.toString());
                            final geo = item['geo_location']?.toString() ?? '';

                            final showCancel =
                                status == 0 && (approved == 0 || approved == 1);
                            final showReports = status == 1 && approved == 1;
                            final showClaim = (status == -2 ||
                                    status == -3 ||
                                    status == -4 ||
                                    status == -6) &&
                                paymentStatus == 1;

                            return Card(
                              color: Colors.white,
                              margin: const EdgeInsets.only(bottom: 12),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14)),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        AuthNetworkImage(
                                          endpoint: isImaging
                                              ? ApiEndpoints.imagingProfilePic
                                              : ApiEndpoints
                                                  .laboratoryProfilePic,
                                          queryParams: {
                                            'userId': providerId,
                                            'docType': 'StorePic',
                                          },
                                          placeholderAsset: isImaging
                                              ? 'assets/images/imaging_profile.png'
                                              : 'assets/images/laboratory_profile.png',
                                          width: 56,
                                          height: 56,
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                item['provider_name']
                                                        ?.toString() ??
                                                    '',
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 15,
                                                  color: AppColors.primary,
                                                ),
                                              ),
                                              Text(
                                                'ETB ${DateTimeUtils.formatAmount(item['total_amount'], oneDecimal: true)}',
                                                style: const TextStyle(
                                                    fontSize: 12,
                                                    color: AppColors.lightBlue),
                                              ),
                                              Text(
                                                formattedDate,
                                                style: const TextStyle(
                                                    fontSize: 12,
                                                    color: AppColors.greyDark),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (geo.isNotEmpty && geo != 'null')
                                          IconButton(
                                            icon: const Icon(Icons.location_on,
                                                color: AppColors.red),
                                            onPressed: () {
                                              final parts = geo.split(',');
                                              if (parts.length == 2) {
                                                launchUrl(
                                                  Uri.parse(
                                                      'https://maps.google.com/?q=${parts[0].trim()},${parts[1].trim()}'),
                                                  mode: LaunchMode
                                                      .externalApplication,
                                                );
                                              }
                                            },
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 8,
                                      children: [
                                        if (showCancel)
                                          TextButton(
                                            style: TextButton.styleFrom(
                                                foregroundColor: AppColors.red),
                                            onPressed: () =>
                                                _cancelAppointment(item),
                                            child: Text(s.get('lblCancel')),
                                          ),
                                        if (showReports)
                                          ElevatedButton(
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor:
                                                  AppColors.darkBlue,
                                              foregroundColor: Colors.white,
                                            ),
                                            onPressed: () {
                                              Navigator.of(context).push(
                                                MaterialPageRoute(
                                                  builder: (_) =>
                                                      AppointmentReportsScreen(
                                                    isImaging: isImaging,
                                                    args: {
                                                      'id': id,
                                                      'laboratory_id':
                                                          providerId,
                                                      'imaging_center_id':
                                                          providerId,
                                                      'laboratory_name':
                                                          item['provider_name'],
                                                      'imagingcenter_name':
                                                          item['provider_name'],
                                                      'location': item[
                                                          'provider_address'],
                                                      'amount':
                                                          item['total_amount'],
                                                      'slot_date':
                                                          item['slot_date'],
                                                      'ViewLabReportTitle':
                                                          s.get('lblReports'),
                                                    },
                                                  ),
                                                ),
                                              );
                                            },
                                            child: Text(s.get(isImaging
                                                ? 'lblViewImagineCenterReports'
                                                : 'lblViewLabReports')),
                                          ),
                                        if (showClaim) ...[
                                          OutlinedButton(
                                            onPressed: () async {
                                              final done =
                                                  await Navigator.of(context)
                                                      .push<bool>(
                                                MaterialPageRoute(
                                                  builder: (_) => BankListScreen(
                                                    refundBundle: {
                                                      'id': id,
                                                      'slot_id': slotId,
                                                      'type': pType,
                                                      'status': status,
                                                    },
                                                  ),
                                                ),
                                              );
                                              if (done == true) {
                                                _loadAppointments(
                                                    isFirstLoad: true);
                                              }
                                            },
                                            child:
                                                Text(s.get('lblRefundToBank')),
                                          ),
                                          ElevatedButton(
                                            onPressed: () =>
                                                _refundToWallet(id, status),
                                            child: Text(
                                                s.get('lblRefundToWallet')),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InstPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _InstPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(label, style: const TextStyle(fontSize: 12)),
        selected: selected,
        selectedColor: AppColors.darkBlue,
        labelStyle: TextStyle(color: selected ? Colors.white : AppColors.black),
        onSelected: (_) => onTap(),
      ),
    );
  }
}
