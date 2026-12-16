import 'package:flutter/material.dart';
import 'package:html/parser.dart' as html_parser;
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/widgets/common_widgets.dart';
import 'membership_payment_screen.dart';

/// Exact port of Android `Fragment_Membership_Plan_List.java`.
class MembershipPlanListScreen extends StatefulWidget {
  final VoidCallback onMenuPressed;
  final void Function(String destination, {Map<String, dynamic>? args})
      onNavigateDestination;

  const MembershipPlanListScreen({
    super.key,
    required this.onMenuPressed,
    required this.onNavigateDestination,
  });

  @override
  State<MembershipPlanListScreen> createState() =>
      _MembershipPlanListScreenState();
}

class _MembershipPlanListScreenState extends State<MembershipPlanListScreen> {
  final _searchCtrl = TextEditingController();
  List<Map<String, dynamic>> _plans = [];
  final Map<int, List<String>> _labTests = {};
  final Map<int, List<String>> _imagingTests = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadPlans();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadPlans() async {
    setState(() => _loading = true);
    try {
      final res =
          await ApiClient.instance.get(ApiEndpoints.getMembershipPlanList);
      if (!mounted) return;
      final list = res is List
          ? res.map((e) => Map<String, dynamic>.from(e as Map)).toList()
          : <Map<String, dynamic>>[];
      setState(() {
        _plans = list;
        _loading = false;
      });
      for (final p in list) {
        final id = int.tryParse(p['id']?.toString() ?? '0') ?? 0;
        _loadIncludedTests(id);
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadIncludedTests(int planId) async {
    try {
      final results = await Future.wait([
        ApiClient.instance.post(ApiEndpoints.getMembershipPlanLabTestList,
            body: {'membership_plan_id': planId}),
        ApiClient.instance.post(ApiEndpoints.getMembershipPlanImagingTestList,
            body: {'membership_plan_id': planId}),
      ]);
      if (!mounted) return;
      setState(() {
        if (results[0] is List) {
          _labTests[planId] = (results[0] as List)
              .map((e) => (e['lab_test_category_name'] ?? '').toString())
              .where((s) => s.isNotEmpty)
              .toList();
        }
        if (results[1] is List) {
          _imagingTests[planId] = (results[1] as List)
              .map((e) => (e['imaging_test_category_name'] ?? '').toString())
              .where((s) => s.isNotEmpty)
              .toList();
        }
      });
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = q.isEmpty
        ? _plans
        : _plans
            .where(
                (p) => (p['title']?.toString() ?? '').toLowerCase().contains(q))
            .toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          EvmAppHeader(
            title: s.get('lblMembershipPlanListTitle'),
            onMenu: widget.onMenuPressed,
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: s.get('lblSearch'),
                prefixIcon: const Icon(Icons.search),
                isDense: true,
                fillColor: Colors.white,
                filled: true,
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _loadPlans,
              child: _loading
                  ? const EvmShimmerList(count: 4, height: 140)
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      itemCount: filtered.length,
                      itemBuilder: (_, i) {
                        final p = filtered[i];
                        final id =
                            int.tryParse(p['id']?.toString() ?? '0') ?? 0;
                        final desc = html_parser
                                .parse(p['description']?.toString() ?? '')
                                .body
                                ?.text ??
                            '';
                        final labs = _labTests[id] ?? [];
                        final imgs = _imagingTests[id] ?? [];

                        return Card(
                          color: Colors.white,
                          margin: const EdgeInsets.only(bottom: 12),
                          child: ExpansionTile(
                            title: Text(
                              p['title']?.toString() ?? '',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppColors.primary,
                              ),
                            ),
                            subtitle: Text(
                              'ETB ${p['amount'] ?? 0} • ${p['duration'] ?? 0} Months • ${p['no_of_appointments'] ?? 0} Appointments',
                              style: const TextStyle(
                                  color: AppColors.darkBlue,
                                  fontWeight: FontWeight.w600),
                            ),
                            children: [
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(16, 0, 16, 16),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    if (desc.isNotEmpty) Text(desc),
                                    if (labs.isNotEmpty) ...[
                                      const SizedBox(height: 8),
                                      Text(s.get('lblLabTestIncluded'),
                                          style: const TextStyle(
                                              fontWeight: FontWeight.bold)),
                                      ...labs.map((t) => Text('• $t')),
                                    ],
                                    if (imgs.isNotEmpty) ...[
                                      const SizedBox(height: 8),
                                      Text(s.get('lblImagingScansIncluded'),
                                          style: const TextStyle(
                                              fontWeight: FontWeight.bold)),
                                      ...imgs.map((t) => Text('• $t')),
                                    ],
                                    const SizedBox(height: 12),
                                    ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppColors.darkBlue,
                                        foregroundColor: Colors.white,
                                      ),
                                      onPressed: () {
                                        Navigator.of(context).push(
                                          MaterialPageRoute(
                                            builder: (_) =>
                                                MembershipPaymentScreen(
                                              planBundle: {
                                                'id': id,
                                                'duration': p['duration'] ?? 1,
                                                'title': p['title'] ?? '',
                                                'description': desc,
                                                'amount':
                                                    p['amount']?.toString() ??
                                                        '0',
                                              },
                                              onNavigateDestination:
                                                  widget.onNavigateDestination,
                                            ),
                                          ),
                                        );
                                      },
                                      child: Text(s.get('lblPurchaseNow')),
                                    ),
                                  ],
                                ),
                              ),
                            ],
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
