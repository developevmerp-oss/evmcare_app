import 'package:flutter/material.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/widgets/circular_loader.dart';
import '../../core/widgets/common_widgets.dart';
import 'instant_consultation_payment_screen.dart';

/// Exact port of Android `Fragment_Show_Count.java`.
class InstantConsultationCountScreen extends StatefulWidget {
  final Map<String, dynamic>? purchasedPlanArgs;
  final VoidCallback onMenuPressed;
  final VoidCallback onBack;
  final void Function(String destination, {Map<String, dynamic>? args})
      onNavigateDestination;

  const InstantConsultationCountScreen({
    super.key,
    this.purchasedPlanArgs,
    required this.onMenuPressed,
    required this.onBack,
    required this.onNavigateDestination,
  });

  @override
  State<InstantConsultationCountScreen> createState() =>
      _InstantConsultationCountScreenState();
}

class _InstantConsultationCountScreenState
    extends State<InstantConsultationCountScreen> {
  String _doctorCount = '0';
  String _physicianCount = '0';
  String _nursingCount = '0';
  bool _loading = true;
  int _selectedType = 0;
  int _consultingFeesBundle = 45;
  int _purchasedPlanLabId = 0;
  int _membershipPlanId = 0;

  @override
  void initState() {
    super.initState();
    final args = widget.purchasedPlanArgs;
    if (args != null) {
      _purchasedPlanLabId =
          int.tryParse(args['purchasedPlanLabId']?.toString() ?? '0') ?? 0;
      _membershipPlanId =
          int.tryParse(args['membership_plan_id']?.toString() ?? '0') ?? 0;
      _consultingFeesBundle =
          (double.tryParse(args['amount']?.toString() ?? '45') ?? 45).round();
    }
    _loadCounts();
  }

  Future<void> _loadCounts() async {
    if (mounted) setState(() => _loading = true);
    try {
      final results = await Future.wait([
        ApiClient.instance
            .get(ApiEndpoints.doctorInstantConsultationCount, parseJson: false),
        ApiClient.instance.get(
            ApiEndpoints.physicianInstantConsultationCount,
            parseJson: false),
        ApiClient.instance
            .get(ApiEndpoints.nursingInstantConsultationCount, parseJson: false),
      ]);
      if (!mounted) return;
      setState(() {
        _doctorCount = results[0].toString().trim();
        _physicianCount = results[1].toString().trim();
        _nursingCount = results[2].toString().trim();
      });
    } on ApiException catch (e) {
      if (mounted) {
        showToast(context, e.jsonBody?['message']?.toString() ?? e.message);
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _onDoctorTap() async {
    final s = AppStrings.of(context);
    if ((int.tryParse(_doctorCount) ?? 0) <= 0) {
      _showUnavailableDialog(s.get('lblNoDoctorAvailableToast'));
      return;
    }

    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      final res = await ApiClient.instance.get(ApiEndpoints.specialityListInstant);
      if (!mounted) return;
      LoadingDialog.hide(context);
      final list = res is List
          ? res.map((e) => Map<String, dynamic>.from(e as Map)).toList()
          : <Map<String, dynamic>>[];
      if (list.isEmpty) {
        showToast(context, s.get('lblDataNotAvailable'));
        return;
      }
      await _showSpecialityBottomSheet(list);
    } catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.toString());
    }
  }

  Future<void> _showSpecialityBottomSheet(
      List<Map<String, dynamic>> specialities) async {
    final s = AppStrings.of(context);
    int selectedSpecId = 0;
    String selectedSpecName = '';
    int selectedAvailable = -1;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => SizedBox(
          height: MediaQuery.of(context).size.height * 0.75,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        s.get('lblSelectSpeciality'),
                        style: const TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppColors.lblBlue,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: AppColors.lblBlue),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
                const Divider(height: 12, color: AppColors.greyBorder),
                const SizedBox(height: 6),
                Expanded(
                  child: ListView.builder(
                    itemCount: specialities.length,
                    itemBuilder: (_, i) {
                      final sp = specialities[i];
                      final id =
                          int.tryParse(sp['id']?.toString() ?? '0') ?? 0;
                      final name = sp['name']?.toString() ?? '';
                      final count = int.tryParse(
                              sp['available_count']?.toString() ?? '0') ??
                          0;
                      final selected = selectedSpecId == id;

                      return InkWell(
                        onTap: () {
                          setS(() {
                            selectedSpecId = id;
                            selectedSpecName = name;
                            selectedAvailable = count;
                          });
                        },
                        child: EvmCard(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                          backgroundColor:
                              selected ? AppColors.cardStroke : Colors.white,
                          child: Row(
                            children: [
                              AuthNetworkImage(
                                endpoint: ApiEndpoints.specialityProfilePic,
                                queryParams: {
                                  'fileName': '$id',
                                  'docType': 'ProfilePic',
                                },
                                requestType: 'Admin',
                                placeholderAsset:
                                    'assets/images/doctor_profile.png',
                                width: 42,
                                height: 42,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name,
                                      style: const TextStyle(
                                        fontFamily: 'Montserrat',
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.blue,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '($count ${s.get('lblAvailable')})',
                                      style: const TextStyle(
                                        fontFamily: 'Montserrat',
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.lightBlue,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.arrow_forward_ios,
                                size: 16,
                                color: AppColors.lblBlue,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                if (selectedAvailable == 0)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      s.get('lblNoDoctorOnlineSpeciality'),
                      style: const TextStyle(
                        fontFamily: 'Montserrat',
                        color: AppColors.lightBlue,
                        fontWeight: FontWeight.w600,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                if (selectedAvailable > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: EvmGradientButton(
                      text: s.get('lblProceedToPay'),
                      uppercase: true,
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _goToPayment(
                          type: 1,
                          specialityId: selectedSpecId,
                          specialityName: selectedSpecName,
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _onPhysicianTap() {
    final s = AppStrings.of(context);
    if ((int.tryParse(_physicianCount) ?? 0) <= 0) {
      _showUnavailableDialog(s.get('lblNoPhysicianAvailableToast'));
      return;
    }
    setState(() => _selectedType = 2);
    _goToPayment(type: 2, specialityId: 0, specialityName: '');
  }

  void _onNursingTap() {
    final s = AppStrings.of(context);
    if ((int.tryParse(_nursingCount) ?? 0) <= 0) {
      _showUnavailableDialog(s.get('lblNoNursingAvailableToast'));
      return;
    }
    setState(() => _selectedType = 3);
    _goToPayment(type: 3, specialityId: 0, specialityName: '');
  }

  void _showUnavailableDialog(String message) {
    final s = AppStrings.of(context);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(s.get('lblOk')),
          ),
        ],
      ),
    );
  }

  void _goToPayment({
    required int type,
    required int specialityId,
    required String specialityName,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => InstantConsultationPaymentScreen(
          detailsBundle: {
            'type': type,
            'speciality_id': specialityId,
            'speciality_name': specialityName,
            'consulting_fees': '$_consultingFeesBundle',
            if (_purchasedPlanLabId != 0)
              'purchasedPlanLabId': _purchasedPlanLabId,
            if (_purchasedPlanLabId != 0)
              'membership_plan_id': _membershipPlanId,
          },
          onNavigateDestination: widget.onNavigateDestination,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final feeStr =
        _consultingFeesBundle > 0 ? 'ETB $_consultingFeesBundle' : '';

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          Positioned(
            right: 0,
            bottom: 0,
            child: Image.asset(
              'assets/images/plus_red.png',
              width: 160,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          ),
          Column(
            children: [
              EvmAppHeader(
                title: s.get('lblInstantVideoConsultation'),
                onMenu: widget.onMenuPressed,
                onBack: widget.onBack,
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _loadCounts,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Text(
                        s.get('lblHowVideoConsultationWorks'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'Montserrat',
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: AppColors.lblBlue,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF064E89), Color(0xFF2196BD)],
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        padding: const EdgeInsets.fromLTRB(20, 15, 20, 15),
                        child: SizedBox(
                          height: 100,
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Image.asset(
                              'assets/images/wallet_list.png',
                              height: 100,
                              fit: BoxFit.contain,
                              errorBuilder: (_, __, ___) =>
                                  const SizedBox.shrink(),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (_loading)
                        EvmShimmerList(
                          count: 3,
                          height: MediaQuery.sizeOf(context).width < 360
                              ? 86
                              : 98,
                        )
                      else ...[
                        _CountCard(
                          title: s.get('lblDoctors'),
                          asset: 'assets/images/doctor_profile.png',
                          subtitle: feeStr.isNotEmpty
                              ? '${s.get('lblConsultationFees')} : $feeStr'
                              : '',
                          count: _doctorCount,
                          availableLabel: s.get('lblAvailable'),
                          selected: _selectedType == 1,
                          onTap: _onDoctorTap,
                        ),
                        const SizedBox(height: 12),
                        _CountCard(
                          title: s.get('lblPhysicianAssistants'),
                          asset: 'assets/images/physician_profile.png',
                          subtitle: feeStr.isNotEmpty
                              ? '${s.get('lblConsultationFees')} : $feeStr'
                              : '',
                          count: _physicianCount,
                          availableLabel: s.get('lblAvailable'),
                          selected: _selectedType == 2,
                          onTap: _onPhysicianTap,
                        ),
                        const SizedBox(height: 12),
                        _CountCard(
                          title: s.get('lblNursingPractitioners'),
                          asset: 'assets/images/nursing_profile.png',
                          subtitle: feeStr.isNotEmpty
                              ? '${s.get('lblConsultationFees')} : $feeStr'
                              : '',
                          count: _nursingCount,
                          availableLabel: s.get('lblAvailable'),
                          selected: _selectedType == 3,
                          onTap: _onNursingTap,
                        ),
                      ],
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

class _CountCard extends StatelessWidget {
  final String title;
  final String asset;
  final String subtitle;
  final String count;
  final String availableLabel;
  final bool selected;
  final VoidCallback onTap;

  const _CountCard({
    required this.title,
    required this.asset,
    required this.subtitle,
    required this.count,
    required this.availableLabel,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cInt = int.tryParse(count) ?? 0;
    final countColor = cInt == 0 ? AppColors.red : AppColors.lblBlue;
    return InkWell(
      borderRadius: BorderRadius.circular(17),
      onTap: onTap,
      child: EvmCard(
        borderRadius: 17,
        backgroundColor: selected ? AppColors.blueLightStroke : Colors.white,
        borderColor: AppColors.cardStroke,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          children: [
            Image.asset(
              asset,
              width: 38,
              height: 40,
              fit: BoxFit.fill,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontFamily: 'Montserrat',
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: AppColors.primary,
                    ),
                  ),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontFamily: 'Montserrat',
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        color: AppColors.blue,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  count,
                  style: TextStyle(
                    color: countColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                Text(
                  availableLabel,
                  style: TextStyle(
                    color: countColor,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
