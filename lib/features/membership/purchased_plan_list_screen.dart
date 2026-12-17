import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/utils/date_time_utils.dart';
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
  List<Map<String, dynamic>> _plans = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadPlans();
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

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          const EvmPlusRedWatermark(),
          Column(
            children: [
              EvmAppHeader(
                title: s.get('lblMyMembershipPlan'),
                onMenu: widget.onMenuPressed,
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _loadPlans,
                  child: _loading
                      ? const EvmShimmerList(count: 4, height: 120)
                      : _plans.isEmpty
                          ? ListView(
                              children: [
                                const SizedBox(height: 100),
                                Center(child: Text(s.get('lblNoDataFound'))),
                              ],
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.all(12),
                              itemCount: _plans.length,
                              itemBuilder: (_, i) {
                                final p = _plans[i];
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

                                return EvmCard(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              'UID : ${p['uid'] ?? p['id'] ?? ''}',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: AppColors.lblBlue,
                                              ),
                                            ),
                                          ),
                                          Expanded(
                                            child: Text(
                                              'Order ID : ${p['order_id'] ?? ''}',
                                              textAlign: TextAlign.end,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: AppColors.lblBlue,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        'Plan Name : ${p['title'] ?? ''}',
                                        style: const TextStyle(
                                          fontFamily: 'Montserrat',
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Date of purchase : $dateOnly',
                                        style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.greyDark),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Date of expiry : $expiry',
                                        style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.greyDark),
                                      ),
                                      const SizedBox(height: 10),
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            'Amount : ${s.get('lblETB')} ${DateTimeUtils.formatAmount(p['amount'] ?? 0)}',
                                            style: const TextStyle(
                                              fontFamily: 'Montserrat',
                                              fontWeight: FontWeight.bold,
                                              fontSize: 14,
                                              color: AppColors.lblBlue,
                                            ),
                                          ),
                                          SizedBox(
                                            width: 140,
                                            child: EvmGradientButton(
                                              height: 36,
                                              text: s.get('lblViewDetails'),
                                              uppercase: true,
                                              onPressed: () {
                                                Navigator.of(context).push(
                                                  MaterialPageRoute(
                                                    builder: (_) =>
                                                        PurchasedPlanDetailsScreen(
                                                      planBundle: {
                                                        'id': p['id'],
                                                        'uid': p['uid'] ?? p['id'],
                                                        'membership_plan_id': p[
                                                            'membership_plan_id'],
                                                        'no_of_appointments_pending': p[
                                                            'no_of_appointments_pending'],
                                                        'order_id':
                                                            p['order_id'],
                                                        'title': p['title'],
                                                        'date': dateOnly,
                                                        'description':
                                                            p['description'],
                                                        'amount': p['amount'],
                                                        'expiry': expiry,
                                                      },
                                                      onNavigateDestination:
                                                          widget
                                                              .onNavigateDestination,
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
                              },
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
