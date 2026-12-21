import 'package:flutter/material.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/app_preferences.dart';
import '../../core/widgets/circular_loader.dart';
import '../../core/widgets/common_widgets.dart';

/// Exact port of Android `Fragment_Families_List.java`.
class FamiliesListScreen extends StatefulWidget {
  final VoidCallback onMenuPressed;
  const FamiliesListScreen({super.key, required this.onMenuPressed});

  @override
  State<FamiliesListScreen> createState() => _FamiliesListScreenState();
}

class _FamiliesListScreenState extends State<FamiliesListScreen> {
  static const Map<String, List<String>> _relationsMap = {
    'Son': ['Father', 'Mother'],
    'Daughter': ['Father', 'Mother'],
    'Father': ['Son', 'Daughter'],
    'Mother': ['Son', 'Daughter'],
    'Grandson': ['Grandfather', 'Grandmother'],
    'Granddaughter': ['Grandfather', 'Grandmother'],
    'Grandfather': ['Grandson', 'Granddaughter'],
    'Grandmother': ['Grandson', 'Granddaughter'],
    'Brother': ['Brother', 'Sister'],
    'Sister': ['Brother', 'Sister'],
    'Uncle': ['Niece', 'Nephew'],
    'Aunt': ['Niece', 'Nephew'],
    'Niece': ['Uncle', 'Aunt'],
    'Nephew': ['Uncle', 'Aunt'],
    'Cousin': ['Cousin'],
    'Son-in-law': ['Father-in-law', 'Mother-in-law'],
    'Daughter-in-law': ['Father-in-law', 'Mother-in-law'],
    'Father-in-law': ['Son-in-law', 'Daughter-in-law'],
    'Mother-in-law': ['Son-in-law', 'Daughter-in-law'],
    'Stepson': ['Stepfather', 'Stepmother'],
    'Stepdaughter': ['Stepfather', 'Stepmother'],
    'Stepfather': ['Stepson', 'Stepdaughter'],
    'Stepmother': ['Stepson', 'Stepdaughter'],
    'Half-brother': ['Half-brother', 'Half-sister'],
    'Half-sister': ['Half-brother', 'Half-sister'],
    'Husband': ['Wife'],
    'Wife': ['Husband'],
    'Guardian': ['Dependent'],
    'Dependent': ['Guardian'],
  };

  List<Map<String, dynamic>> _families = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadFamilies();
  }

  Future<void> _loadFamilies() async {
    setState(() => _loading = true);
    try {
      final res =
          await ApiClient.instance.post(ApiEndpoints.familyList, body: {});
      if (!mounted) return;
      final list = res is List
          ? res.map((e) => Map<String, dynamic>.from(e as Map)).toList()
          : <Map<String, dynamic>>[];
      setState(() {
        _families = list;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _callAction(String endpoint, int id) async {
    final s = AppStrings.of(context);
    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      final res = await ApiClient.instance.post(endpoint, body: {'id': id});
      if (!mounted) return;
      LoadingDialog.hide(context);
      final code = res is Map ? res['response_code']?.toString() : null;
      if (res is Map && (code == null || code == '200')) {
        if (res.containsKey('obj')) {
          showToast(context, res['obj'].toString());
        }
        _loadFamilies();
      } else if (res is Map) {
        showToast(
            context, (res['obj'] ?? res['msg'] ?? '').toString());
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.jsonBody?['obj']?.toString() ?? e.message);
    } catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.toString());
    }
  }

  Future<void> _openAddFamilySheet() async {
    final s = AppStrings.of(context);
    final nationalIdCtrl = TextEditingController();
    String selectedRel = '';
    String selectedCorr = '';
    final relationKeys = _relationsMap.keys.toList();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      s.get('lblLinkNewFamilyMember'),
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'Step 1: Search Family Member',
                style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: AppColors.blue),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: nationalIdCtrl,
                decoration: evmRoundedInputDecoration(
                  hint: s.get('lblNationalityIdOrMobileNumber'),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Step 2: My Relation with above person',
                style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: AppColors.blue),
              ),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                value: selectedRel.isEmpty ? null : selectedRel,
                hint: Text(s.get('lblRelation')),
                items: relationKeys
                    .map((rel) => DropdownMenuItem(
                          value: rel,
                          child: Text(rel),
                        ))
                    .toList(),
                onChanged: (v) {
                  setS(() {
                    selectedRel = v ?? '';
                    final options = _relationsMap[selectedRel] ?? const [];
                    selectedCorr = options.isNotEmpty ? options.first : '';
                  });
                },
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: (_relationsMap[selectedRel] ?? const [])
                        .contains(selectedCorr)
                    ? selectedCorr
                    : null,
                hint: const Text('Corresponding Relation'),
                items: (_relationsMap[selectedRel] ?? const <String>[])
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (v) => setS(() => selectedCorr = v ?? ''),
              ),
              const SizedBox(height: 16),
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () async {
                  if (selectedRel.trim().isEmpty ||
                      selectedCorr.trim().isEmpty) {
                    showToast(ctx, 'Select Relation');
                    return;
                  }
                  Navigator.of(ctx).pop();
                  LoadingDialog.show(context, s.get('lblPleaseWait'));
                  try {
                    final res = await ApiClient.instance.post(
                      ApiEndpoints.linkFamily,
                      body: {
                        'patient_national_id': nationalIdCtrl.text.trim(),
                        'patient_1_relation': selectedCorr,
                        'patient_2_relation': selectedRel,
                      },
                    );
                    if (!mounted) return;
                    LoadingDialog.hide(context);
                    final code =
                        res is Map ? res['response_code']?.toString() : null;
                    if (res is Map && (code == null || code == '200')) {
                      if (res.containsKey('obj')) {
                        showToast(context, res['obj'].toString());
                      }
                      _loadFamilies();
                    } else if (res is Map) {
                      showToast(
                          context, (res['obj'] ?? res['msg'] ?? '').toString());
                    }
                  } on ApiException catch (e) {
                    if (!mounted) return;
                    LoadingDialog.hide(context);
                    showToast(
                        context, e.jsonBody?['obj']?.toString() ?? e.message);
                  } catch (e) {
                    if (!mounted) return;
                    LoadingDialog.hide(context);
                    showToast(context, e.toString());
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF064E89), Color(0xFF2196BD)],
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    s.get('lblSendRequest'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final myId = AppPreferences.instance.id;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          const EvmPlusRedWatermark(),
          Column(
            children: [
              EvmAppHeader(
                title: s.get('lblFamilyLinking'),
                onMenu: widget.onMenuPressed,
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _loadFamilies,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.asset(
                          'assets/images/familty_list_image.png',
                          width: double.infinity,
                          height: (MediaQuery.sizeOf(context).height * 0.44)
                              .clamp(240.0, 440.0),
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (_loading)
                        const EvmShimmerList(count: 5, height: 100)
                      else if (_families.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 70),
                          child: Center(
                            child: Text(
                              s.get('lblNoFamiliesRegisteredForSelectedFilterOptions'),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      else
                        ..._families.map((f) {
                          final id =
                              int.tryParse(f['id']?.toString() ?? '0') ?? 0;
                          final patientId = int.tryParse(
                                  f['patient_id']?.toString() ?? '0') ??
                              0;
                          final p1 = int.tryParse(
                                  f['patient_id_1']?.toString() ?? '0') ??
                              0;
                          final approval = int.tryParse(
                                  f['approval_status']?.toString() ?? '0') ??
                              0;

                          return EvmCard(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: AuthNetworkImage(
                                    endpoint:
                                        ApiEndpoints.getPatientProfileFamily,
                                    queryParams: {
                                      'userId': patientId,
                                      'docType': 'ProfilePic',
                                    },
                                    placeholderAsset:
                                        'assets/images/doctor_selection_inactive.png',
                                    width: 70,
                                    height: 70,
                                    circular: false,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                const DashedDividerVertical(height: 70),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        f['patient']?.toString() ?? '',
                                        style: const TextStyle(
                                          fontFamily: 'Montserrat',
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                          color: AppColors.blue,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${s.get('lblRelation')} : ${f['patient_relation'] ?? ''}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.greyDark,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      if (approval == 1)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 10, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: AppColors.greenPillBg,
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            s.get('lblConnected'),
                                            style: const TextStyle(
                                              color: AppColors.green,
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        )
                                      else if (p1 == myId)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 10, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: Colors.orange
                                                .withValues(alpha: 0.14),
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            s.get('lblPending'),
                                            style: const TextStyle(
                                              color: Colors.orange,
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        )
                                      else
                                        Wrap(
                                          spacing: 8,
                                          children: [
                                            InkWell(
                                              onTap: () async {
                                                final ok =
                                                    await showDialog<bool>(
                                                  context: context,
                                                  builder: (ctx) => AlertDialog(
                                                    content: Text(
                                                        '${s.get('lblAccept')} ${f['patient'] ?? ''}?'),
                                                    actions: [
                                                      TextButton(
                                                        onPressed: () =>
                                                            Navigator.of(ctx)
                                                                .pop(false),
                                                        child: Text(
                                                            s.get('lblNo')),
                                                      ),
                                                      TextButton(
                                                        onPressed: () =>
                                                            Navigator.of(ctx)
                                                                .pop(true),
                                                        child: Text(
                                                            s.get('lblYes')),
                                                      ),
                                                    ],
                                                  ),
                                                );
                                                if (ok == true) {
                                                  _callAction(
                                                      ApiEndpoints
                                                          .approveFamily,
                                                      id);
                                                }
                                              },
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 12,
                                                        vertical: 4),
                                                decoration: BoxDecoration(
                                                  color: AppColors.blue,
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                ),
                                                child: Text(
                                                  s.get('lblAccept'),
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                            ),
                                            InkWell(
                                              onTap: () async {
                                                final ok =
                                                    await showDialog<bool>(
                                                  context: context,
                                                  builder: (ctx) => AlertDialog(
                                                    content: Text(
                                                        '${s.get('lblReject')} ${f['patient'] ?? ''}?'),
                                                    actions: [
                                                      TextButton(
                                                        onPressed: () =>
                                                            Navigator.of(ctx)
                                                                .pop(false),
                                                        child: Text(
                                                            s.get('lblNo')),
                                                      ),
                                                      TextButton(
                                                        onPressed: () =>
                                                            Navigator.of(ctx)
                                                                .pop(true),
                                                        child: Text(
                                                            s.get('lblYes')),
                                                      ),
                                                    ],
                                                  ),
                                                );
                                                if (ok == true) {
                                                  _callAction(
                                                      ApiEndpoints.rejectFamily,
                                                      id);
                                                }
                                              },
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 12,
                                                        vertical: 4),
                                                decoration: BoxDecoration(
                                                  color: AppColors.red,
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                ),
                                                child: Text(
                                                  s.get('lblReject'),
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline,
                                      color: AppColors.red),
                                  onPressed: () async {
                                    final ok = await showDialog<bool>(
                                      context: context,
                                      builder: (ctx) => AlertDialog(
                                        content: Text(s.get(
                                            'lblAreYouSureYouWantToDeleteThisFamily')),
                                        actions: [
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.of(ctx).pop(false),
                                            child: Text(s.get('lblCancel')),
                                          ),
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.of(ctx).pop(true),
                                            child: Text(s.get('lblYes')),
                                          ),
                                        ],
                                      ),
                                    );
                                    if (ok == true) {
                                      _callAction(
                                          ApiEndpoints.delinkFamily, id);
                                    }
                                  },
                                ),
                              ],
                            ),
                          );
                        }),
                    ],
                  ),
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: EvmGradientButton(
                    text: s.get('lblLinkNewFamilyMember'),
                    onPressed: _openAddFamilySheet,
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
