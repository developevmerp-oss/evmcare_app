import 'package:flutter/material.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/utils/date_time_utils.dart';
import '../../core/widgets/circular_loader.dart';
import '../../core/widgets/common_widgets.dart';
import '../medical_history/medical_history_add_screen.dart';

/// Exact port of Android `Fragment_Appointment_Grant_Medical_Access.java`.
class GrantMedicalAccessScreen extends StatefulWidget {
  final Map<String, dynamic> grantAccessBundle;
  final VoidCallback? onBack;
  const GrantMedicalAccessScreen({
    super.key,
    required this.grantAccessBundle,
    this.onBack,
  });

  @override
  State<GrantMedicalAccessScreen> createState() =>
      _GrantMedicalAccessScreenState();
}

class _GrantMedicalAccessScreenState extends State<GrantMedicalAccessScreen> {
  List<Map<String, dynamic>> _records = [];
  bool _loading = true;

  int get _listId =>
      int.tryParse(widget.grantAccessBundle['list_id']?.toString() ?? '0') ?? 0;
  int get _providerId =>
      int.tryParse(
          widget.grantAccessBundle['provider_id']?.toString() ?? '0') ??
      0;
  int get _type =>
      int.tryParse(widget.grantAccessBundle['type']?.toString() ?? '1') ?? 1;

  @override
  void initState() {
    super.initState();
    _loadMedicalHistory();
  }

  Future<void> _loadMedicalHistory() async {
    setState(() => _loading = true);
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.getMedicalHistory,
        body: {'slot_booking_id': _listId},
      );
      if (!mounted) return;
      final list = res is List
          ? res.map((e) => Map<String, dynamic>.from(e as Map)).toList()
          : <Map<String, dynamic>>[];
      setState(() {
        _records = list;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveAccess() async {
    final s = AppStrings.of(context);
    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      final payload = _records.map((r) {
        final copy = Map<String, dynamic>.from(r);
        copy['slot_booking_id'] = _listId;
        return copy;
      }).toList();

      final res = await ApiClient.instance.post(
        ApiEndpoints.saveMedicalHistory,
        body: payload,
      );
      if (!mounted) return;
      LoadingDialog.hide(context);
      if (res is Map && res.containsKey('msg')) {
        showToast(context, res['msg'].toString());
      }
      if (widget.onBack != null) {
        widget.onBack!();
      } else {
        Navigator.of(context).pop(true);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.message);
    }
  }

  String _picEndpoint() {
    if (_type == 2) return ApiEndpoints.physicianProfilePic;
    if (_type == 3) return ApiEndpoints.nursingProfilePic;
    if (_type == 6) return ApiEndpoints.homeCareProfilePic;
    return ApiEndpoints.doctorProfilePic;
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final b = widget.grantAccessBundle;

    return Scaffold(
      backgroundColor: AppColors.white,
      body: Stack(
        children: [
          const EvmPlusRedWatermark(),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              EvmAppHeader(
                title: s.get('lblgrantMedicalRecord'),
                onBack: widget.onBack ?? () => Navigator.of(context).pop(false),
              ),
              EvmCard(
                margin: const EdgeInsets.all(12),
                padding: const EdgeInsets.all(12),
                child: _type == 6
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: AuthNetworkImage(
                              endpoint: _picEndpoint(),
                              queryParams: {
                                'userId': _providerId,
                                'docType': 'InstitutePic',
                              },
                              placeholderAsset:
                                  'assets/images/homecare_default_profile_image.png',
                              width: 100,
                              height: 90,
                              circular: false,
                            ),
                          ),
                          const SizedBox(width: 10),
                          const DashedDividerVertical(height: 90),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  b['DoctorName']?.toString() ?? '',
                                  style: const TextStyle(
                                    fontFamily: 'Montserrat',
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                    color: AppColors.blue,
                                  ),
                                ),
                                if ((b['city']?.toString() ?? '').isNotEmpty ||
                                    (b['region']?.toString() ?? '').isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(
                                      [b['city'], b['region']]
                                          .where((e) =>
                                              e != null &&
                                              e.toString().isNotEmpty &&
                                              e.toString() != 'null')
                                          .join(', '),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.greyDark,
                                      ),
                                    ),
                                  ),
                                if ((b['home_care_date']?.toString() ?? '')
                                        .isNotEmpty ||
                                    (b['slot_date']?.toString() ?? '')
                                        .isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 6),
                                    child: Row(
                                      children: [
                                        const CircleIconBadge(
                                          icon: Icons.calendar_today,
                                          size: 20,
                                          iconSize: 11,
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            b['home_care_date']
                                                        ?.toString()
                                                        .isNotEmpty ==
                                                    true
                                                ? DateTimeUtils
                                                    .formatAppointmentDateTime(
                                                        b['home_care_date']
                                                            .toString())
                                                : DateTimeUtils
                                                    .formatAppointmentDateTime(
                                                        b['slot_date']
                                                            ?.toString()),
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.blue,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      )
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: AuthNetworkImage(
                              endpoint: _picEndpoint(),
                              queryParams: {
                                'userId': _providerId,
                                'docType': 'ProfilePic',
                              },
                              placeholderAsset: _type == 2
                                  ? 'assets/images/physician_profile.png'
                                  : _type == 3
                                      ? 'assets/images/nursing_profile.png'
                                      : 'assets/images/doctor_profile.png',
                              width: 100,
                              height: 90,
                              circular: false,
                            ),
                          ),
                          const SizedBox(width: 10),
                          const DashedDividerVertical(height: 90),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${b['provider_type_initial'] ?? ''} ${b['DoctorName'] ?? ''}'
                                      .trim(),
                                  style: const TextStyle(
                                    fontFamily: 'Montserrat',
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                    color: AppColors.blue,
                                  ),
                                ),
                                if ((b['qualification']?.toString() ?? '')
                                            .isNotEmpty &&
                                        b['qualification'].toString() !=
                                            'null' ||
                                    (b['speciality']?.toString() ?? '')
                                            .isNotEmpty &&
                                        b['speciality'].toString() != 'null')
                                  Text(
                                    [b['qualification'], b['speciality']]
                                        .where((e) =>
                                            e != null &&
                                            e.toString().isNotEmpty &&
                                            e.toString() != 'null')
                                        .join(' - '),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.lightBlue,
                                    ),
                                  ),
                                if ((b['slot_date']?.toString() ?? '')
                                    .isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 5),
                                    child: Row(
                                      children: [
                                        const CircleIconBadge(
                                          icon: Icons.calendar_today,
                                          size: 20,
                                          iconSize: 11,
                                        ),
                                        const SizedBox(width: 5),
                                        Expanded(
                                          child: Text(
                                            DateTimeUtils
                                                .formatAppointmentDateTime(
                                                    b['slot_date']?.toString()),
                                            style: const TextStyle(fontSize: 12),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                if ((b['Time']?.toString() ?? '').isNotEmpty &&
                                    b['Time'].toString() != 'null')
                                  Padding(
                                    padding: const EdgeInsets.only(top: 3),
                                    child: Text(
                                      b['Time'].toString(),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.blue,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
              ),
              Container(
                width: double.infinity,
                color: AppColors.blue,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Text(
                  s.get('lblMedicalHistory').toUpperCase(),
                  style: const TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _loadMedicalHistory,
                  child: _loading
                      ? const EvmShimmerList(count: 5, height: 80)
                      : _records.isEmpty
                          ? ListView(
                              children: [
                                const SizedBox(height: 80),
                                Center(child: Text(s.get('lblRecordNotFound'))),
                              ],
                            )
                          : ListView.builder(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              itemCount: _records.length,
                              itemBuilder: (_, i) {
                                final r = _records[i];
                                final granted = (int.tryParse(
                                            r['access_granted']?.toString() ??
                                                '0') ??
                                        0) ==
                                    1;
                                return EvmCard(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  child: CheckboxListTile(
                                    value: granted,
                                    contentPadding: EdgeInsets.zero,
                                    activeColor: AppColors.blue,
                                    title: Text(
                                      r['title']?.toString() ?? '',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.blue,
                                      ),
                                    ),
                                    subtitle:
                                        Text(r['note']?.toString() ?? ''),
                                    onChanged: (v) {
                                      setState(() {
                                        r['access_granted'] =
                                            (v == true) ? 1 : 0;
                                      });
                                    },
                                  ),
                                );
                              },
                            ),
                ),
              ),
              SafeArea(
                top: false,
                child: Builder(
                  builder: (ctx) {
                    final isSmall = MediaQuery.sizeOf(ctx).width < 360;
                    final btnHeight = isSmall ? 48.0 : 46.0;
                    return Padding(
                      padding: EdgeInsets.all(isSmall ? 12 : 14),
                      child: IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: EvmGradientButton(
                                text: s.get('lblAddMoreRecords'),
                                height: btnHeight,
                                onPressed: () async {
                                  final added =
                                      await Navigator.of(context).push<bool>(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          const MedicalHistoryAddScreen(),
                                    ),
                                  );
                                  if (added == true) _loadMedicalHistory();
                                },
                              ),
                            ),
                            SizedBox(width: isSmall ? 8 : 10),
                            Expanded(
                              child: EvmGradientButton(
                                text: s.get('lblGiveAccess'),
                                height: btnHeight,
                                onPressed: _saveAccess,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
