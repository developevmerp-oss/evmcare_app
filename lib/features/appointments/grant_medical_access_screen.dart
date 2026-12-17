import 'package:flutter/material.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/widgets/circular_loader.dart';
import '../../core/widgets/common_widgets.dart';
import '../medical_history/medical_history_add_screen.dart';

/// Exact port of Android `Fragment_Appointment_Grant_Medical_Access.java`.
class GrantMedicalAccessScreen extends StatefulWidget {
  final Map<String, dynamic> grantAccessBundle;
  const GrantMedicalAccessScreen({super.key, required this.grantAccessBundle});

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
      Navigator.of(context).pop(true);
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
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          EvmAppHeader(
            title: s.get('lblgrantMedicalRecord'),
            onBack: () => Navigator.of(context).pop(false),
          ),
          Card(
            margin: const EdgeInsets.all(12),
            color: Colors.white,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: _type == 6
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AuthNetworkImage(
                          endpoint: _picEndpoint(),
                          queryParams: {
                            'userId': _providerId,
                            'docType': 'InstitutePic',
                          },
                          placeholderAsset:
                              'assets/images/homecare_default_profile_image.png',
                          width: 68,
                          height: 68,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                b['DoctorName']?.toString() ?? '',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                  color: AppColors.primary,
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
                                  (b['slot_date']?.toString() ?? '').isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    b['home_care_date']?.toString().isNotEmpty ==
                                            true
                                        ? b['home_care_date'].toString()
                                        : (b['slot_date']?.toString() ?? ''),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.darkBlue,
                                    ),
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
                        AuthNetworkImage(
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
                          width: 56,
                          height: 56,
                          circular: true,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${b['provider_type_initial'] ?? ''} ${b['DoctorName'] ?? ''}'
                                    .trim(),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                  color: AppColors.primary,
                                ),
                              ),
                              if ((b['qualification']?.toString() ?? '')
                                          .isNotEmpty &&
                                      b['qualification'].toString() != 'null' ||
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
                              if ((b['slot_date']?.toString() ?? '').isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 3),
                                  child: Text(
                                    b['slot_date'].toString(),
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                              if ((b['Time']?.toString() ?? '').isNotEmpty &&
                                  b['Time'].toString() != 'null')
                                Text(
                                  b['Time'].toString(),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.darkBlue,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
          ),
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
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          itemCount: _records.length,
                          itemBuilder: (_, i) {
                            final r = _records[i];
                            final granted = (int.tryParse(
                                        r['access_granted']?.toString() ??
                                            '0') ??
                                    0) ==
                                1;
                            return Card(
                              color: Colors.white,
                              child: CheckboxListTile(
                                value: granted,
                                activeColor: AppColors.darkBlue,
                                title: Text(
                                  r['title']?.toString() ?? '',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600),
                                ),
                                subtitle: Text(r['note']?.toString() ?? ''),
                                onChanged: (v) {
                                  setState(() {
                                    r['access_granted'] = (v == true) ? 1 : 0;
                                  });
                                },
                              ),
                            );
                          },
                        ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () async {
                      final added = await Navigator.of(context).push<bool>(
                        MaterialPageRoute(
                          builder: (_) => const MedicalHistoryAddScreen(),
                        ),
                      );
                      if (added == true) _loadMedicalHistory();
                    },
                    child: Text(s.get('lblAddMoreRecords')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.darkBlue,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _saveAccess,
                    child: Text(s.get('lblGiveAccess')),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
