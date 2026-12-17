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
  static const List<Map<String, String>> _relations = [
    {'relation': 'Father', 'corresponding': 'Son/Daughter'},
    {'relation': 'Mother', 'corresponding': 'Son/Daughter'},
    {'relation': 'Son', 'corresponding': 'Father/Mother'},
    {'relation': 'Daughter', 'corresponding': 'Father/Mother'},
    {'relation': 'Husband', 'corresponding': 'Wife'},
    {'relation': 'Wife', 'corresponding': 'Husband'},
    {'relation': 'Brother', 'corresponding': 'Brother/Sister'},
    {'relation': 'Sister', 'corresponding': 'Brother/Sister'},
    {'relation': 'Grandfather', 'corresponding': 'Grandchild'},
    {'relation': 'Grandmother', 'corresponding': 'Grandchild'},
    {'relation': 'Grandson', 'corresponding': 'Grandparent'},
    {'relation': 'Granddaughter', 'corresponding': 'Grandparent'},
    {'relation': 'Uncle', 'corresponding': 'Nephew/Niece'},
    {'relation': 'Aunt', 'corresponding': 'Nephew/Niece'},
    {'relation': 'Nephew', 'corresponding': 'Uncle/Aunt'},
    {'relation': 'Niece', 'corresponding': 'Uncle/Aunt'},
    {'relation': 'Cousin', 'corresponding': 'Cousin'},
    {'relation': 'Father-in-law', 'corresponding': 'Son/Daughter-in-law'},
    {'relation': 'Mother-in-law', 'corresponding': 'Son/Daughter-in-law'},
    {'relation': 'Son-in-law', 'corresponding': 'Father/Mother-in-law'},
    {'relation': 'Daughter-in-law', 'corresponding': 'Father/Mother-in-law'},
    {'relation': 'Brother-in-law', 'corresponding': 'Brother/Sister-in-law'},
    {'relation': 'Sister-in-law', 'corresponding': 'Brother/Sister-in-law'},
    {'relation': 'Guardian', 'corresponding': 'Dependent'},
    {'relation': 'Dependent', 'corresponding': 'Guardian'},
  ];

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
      if (res is Map && res.containsKey('obj')) {
        showToast(context, res['obj'].toString());
      }
      _loadFamilies();
    } on ApiException catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.message);
    }
  }

  Future<void> _openAddFamilySheet() async {
    final s = AppStrings.of(context);
    final nationalIdCtrl = TextEditingController();
    String selectedRel = '';
    String selectedCorr = '';
    final corrOptions = _relations
        .map((r) => r['corresponding']!)
        .toSet()
        .toList();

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
                'Step 1',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppColors.lightBlue),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: nationalIdCtrl,
                decoration: InputDecoration(
                  labelText: s.get('lblNationalityIdOrMobileNumber'),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Step 2',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppColors.lightBlue),
              ),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                value: selectedRel.isEmpty ? null : selectedRel,
                hint: Text(s.get('lblRelation')),
                items: _relations
                    .map((r) => DropdownMenuItem(
                          value: r['relation'],
                          child: Text(r['relation']!),
                        ))
                    .toList(),
                onChanged: (v) {
                  setS(() {
                    selectedRel = v ?? '';
                    selectedCorr = _relations.firstWhere(
                      (r) => r['relation'] == selectedRel,
                      orElse: () => {'corresponding': ''},
                    )['corresponding']!;
                  });
                },
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: corrOptions.contains(selectedCorr) ? selectedCorr : null,
                hint: const Text('Corresponding Relation'),
                items: corrOptions
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (v) => setS(() => selectedCorr = v ?? ''),
              ),
              const SizedBox(height: 16),
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () async {
                  if (selectedRel.trim().isEmpty) {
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
                    if (res is Map && res.containsKey('obj')) {
                      showToast(context, res['obj'].toString());
                    }
                    _loadFamilies();
                  } on ApiException catch (e) {
                    if (!mounted) return;
                    LoadingDialog.hide(context);
                    showToast(context, e.message);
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
      body: Column(
        children: [
          EvmAppHeader(
            title: s.get('lblFamilyLinking'),
            onMenu: widget.onMenuPressed,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.asset(
                'assets/images/familty_list_image.png',
                width: double.infinity,
                height: 110,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _loadFamilies,
              child: _loading
                  ? const EvmShimmerList(count: 5, height: 100)
                  : _families.isEmpty
                      ? ListView(
                          children: [
                            const SizedBox(height: 100),
                            Center(
                                child: Text(s.get('lblNoFamiliesRegisteredForSelectedFilterOptions'))),
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(12),
                          itemCount: _families.length,
                          itemBuilder: (_, i) {
                            final f = _families[i];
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

                            return Card(
                              color: Colors.white,
                              margin: const EdgeInsets.only(bottom: 10),
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Row(
                                  children: [
                                    AuthNetworkImage(
                                      endpoint:
                                          ApiEndpoints.getPatientProfileFamily,
                                      queryParams: {
                                        'userId': patientId,
                                        'docType': 'ProfilePic',
                                      },
                                      placeholderAsset:
                                          'assets/images/doctor_selection_inactive.png',
                                      width: 52,
                                      height: 52,
                                      circular: true,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            f['patient']?.toString() ?? '',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 15,
                                            ),
                                          ),
                                          Text(
                                            '${s.get('lblRelation')} : ${f['patient_relation'] ?? ''}',
                                            style: const TextStyle(
                                                fontSize: 12,
                                                color: AppColors.greyDark),
                                          ),
                                          const SizedBox(height: 4),
                                          if (approval == 1)
                                            Text(s.get('lblConnected'),
                                                style: const TextStyle(
                                                    color: AppColors.green,
                                                    fontWeight:
                                                        FontWeight.w600))
                                          else if (p1 == myId)
                                            Text(s.get('lblPending'),
                                                style: const TextStyle(
                                                    color: Colors.orange,
                                                    fontWeight:
                                                        FontWeight.w600))
                                          else
                                            Row(
                                              children: [
                                                TextButton(
                                                  onPressed: () async {
                                                    final ok =
                                                        await showDialog<bool>(
                                                      context: context,
                                                      builder: (ctx) =>
                                                          AlertDialog(
                                                        content: Text(
                                                            '${s.get('lblAccept')} ${f['patient'] ?? ''}?'),
                                                        actions: [
                                                          TextButton(
                                                            onPressed: () =>
                                                                Navigator.of(
                                                                        ctx)
                                                                    .pop(false),
                                                            child: Text(
                                                                s.get('lblNo')),
                                                          ),
                                                          TextButton(
                                                            onPressed: () =>
                                                                Navigator.of(
                                                                        ctx)
                                                                    .pop(true),
                                                            child: Text(s.get(
                                                                'lblYes')),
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
                                                  child:
                                                      Text(s.get('lblAccept')),
                                                ),
                                                TextButton(
                                                  style: TextButton.styleFrom(
                                                      foregroundColor:
                                                          AppColors.red),
                                                  onPressed: () async {
                                                    final ok =
                                                        await showDialog<bool>(
                                                      context: context,
                                                      builder: (ctx) =>
                                                          AlertDialog(
                                                        content: Text(
                                                            '${s.get('lblReject')} ${f['patient'] ?? ''}?'),
                                                        actions: [
                                                          TextButton(
                                                            onPressed: () =>
                                                                Navigator.of(
                                                                        ctx)
                                                                    .pop(false),
                                                            child: Text(
                                                                s.get('lblNo')),
                                                          ),
                                                          TextButton(
                                                            onPressed: () =>
                                                                Navigator.of(
                                                                        ctx)
                                                                    .pop(true),
                                                            child: Text(s.get(
                                                                'lblYes')),
                                                          ),
                                                        ],
                                                      ),
                                                    );
                                                    if (ok == true) {
                                                      _callAction(
                                                          ApiEndpoints
                                                              .rejectFamily,
                                                          id);
                                                    }
                                                  },
                                                  child:
                                                      Text(s.get('lblReject')),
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
                                            content: Text(
                                                s.get('lblAreYouSureYouWantToDeleteThisFamily')),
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
                              ),
                            );
                          },
                        ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: _openAddFamilySheet,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF064E89), Color(0xFF2196BD)],
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Text(
                  s.get('lblLinkNewFamilyMember'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
