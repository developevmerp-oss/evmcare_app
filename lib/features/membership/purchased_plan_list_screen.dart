import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/widgets/common_widgets.dart';
import 'purchased_plan_details_screen.dart';

/// Exact port of Android `Fragment_Purchase_Plan_List.java`.
class PurchasedPlanListScreen extends StatefulWidget {
  final VoidCallback onMenuPressed;
  final void Function(String destination, {Map<String, dynamic>? args})
      onNavigateDestination;

  const PurchasedPlanListScreen({
    super.key,
    required this.onMenuPressed,
    required this.onNavigateDestination,
  });

  @override
  State<PurchasedPlanListScreen> createState() =>
      _PurchasedPlanListScreenState();
}

class _PurchasedPlanListScreenState extends State<PurchasedPlanListScreen> {
  final _searchCtrl = TextEditingController();
  List<Map<String, dynamic>> _plans = [];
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
          await ApiClient.instance.get(ApiEndpoints.getPurchasedMembershipPlan);
      if (!mounted) return;
      final list = res is List
          ? res.map((e) => Map<String, dynamic>.from(e as Map)).toList()
          : <Map<String, dynamic>>[];
      setState(() {
        _plans = list;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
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
            title: s.get('lblMyMembershipPlan'),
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
                  ? const EvmShimmerList(count: 4, height: 120)
                  : filtered.isEmpty
                      ? ListView(
                          children: [
                            const SizedBox(height: 100),
                            Center(child: Text(s.get('lblRecordNotFound'))),
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          itemCount: filtered.length,
                          itemBuilder: (_, i) {
                            final p = filtered[i];
                            final createdStr =
                                p['created_timestamp']?.toString() ?? '';
                            final duration = int.tryParse(
                                    p['duration']?.toString() ?? '0') ??
                                0;
                            String dateOnly = createdStr.split(' ').first;
                            String expiry = '';
                            try {
                              final dt = DateFormat('MM/dd/yyyy', 'en_US')
                                  .parse(dateOnly);
                              final expDt = DateTime(
                                      dt.year, dt.month + duration, dt.day)
                                  .subtract(const Duration(days: 1));
                              expiry = DateFormat('MM/dd/yyyy', 'en_US')
                                  .format(expDt);
                            } catch (_) {}

                            return Card(
                              color: Colors.white,
                              margin: const EdgeInsets.only(bottom: 10),
                              child: ListTile(
                                title: Text(
                                  p['title']?.toString() ?? '',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.primary),
                                ),
                                subtitle: Text(
                                  'Order: ${p['order_id'] ?? ''}\nDate: $dateOnly | Valid Till: $expiry\nPending Appointments: ${p['no_of_appointments_pending'] ?? 0}',
                                ),
                                trailing: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.darkBlue,
                                    foregroundColor: Colors.white,
                                  ),
                                  onPressed: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            PurchasedPlanDetailsScreen(
                                          planBundle: {
                                            'id': p['id'],
                                            'membership_plan_id':
                                                p['membership_plan_id'],
                                            'no_of_appointments_pending':
                                                p['no_of_appointments_pending'],
                                            'order_id': p['order_id'],
                                            'title': p['title'],
                                            'date': dateOnly,
                                            'description': p['description'],
                                            'amount': p['amount'],
                                            'expiry': expiry,
                                          },
                                          onNavigateDestination:
                                              widget.onNavigateDestination,
                                        ),
                                      ),
                                    );
                                  },
                                  child: Text(s.get('lblViewDetails')),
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
