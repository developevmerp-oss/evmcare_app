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
              Text(
                s.get('lblLinkNewFamilyMember'),
                style:
                    const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nationalIdCtrl,
                decoration: InputDecoration(
                  labelText: s.get('lblNationalID'),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: selectedRel.isEmpty ? null : selectedRel,
                hint: const Text('Select Relation'),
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
              if (selectedCorr.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text('Corresponding Relation: $selectedCorr',
                    style: const TextStyle(color: AppColors.greyDark)),
              ],
              const SizedBox(height: 16),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.darkBlue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: () async {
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
                child: Text(s.get('lblLink')),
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
            actions: [
              IconButton(
                icon: const Icon(Icons.person_add, color: Colors.white),
                onPressed: _openAddFamilySheet,
              ),
            ],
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
                                          'assets/images/doctor_profile.png',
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
                                            '${f['patient_relation'] ?? ''} • ${f['patient_national_id'] ?? ''}',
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
                                                  onPressed: () => _callAction(
                                                      ApiEndpoints.approveFamily,
                                                      id),
                                                  child:
                                                      Text(s.get('lblAccept')),
                                                ),
                                                TextButton(
                                                  style: TextButton.styleFrom(
                                                      foregroundColor:
                                                          AppColors.red),
                                                  onPressed: () => _callAction(
                                                      ApiEndpoints.rejectFamily,
                                                      id),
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
        ],
      ),
    );
  }
}
