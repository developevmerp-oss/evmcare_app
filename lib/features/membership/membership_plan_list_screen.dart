import 'package:flutter/material.dart';
import 'package:html/parser.dart' as html_parser;
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/utils/date_time_utils.dart';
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
  List<Map<String, dynamic>> _plans = [];
  final Map<int, List<String>> _labTests = {};
  final Map<int, List<String>> _imagingTests = {};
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

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          const EvmPlusRedWatermark(),
          Column(
            children: [
              EvmAppHeader(
                title: s.get('lblMembershipPlanListTitle'),
                onMenu: widget.onMenuPressed,
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _loadPlans,
                  child: _loading
                      ? const EvmShimmerList(count: 4, height: 140)
                      : ListView.builder(
                          padding: const EdgeInsets.all(12),
                          itemCount: _plans.length + 1,
                          itemBuilder: (_, idx) {
                            if (idx == 0) {
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Image.asset(
                                    'assets/images/membership_plan_list_image.png',
                                    width: double.infinity,
                                    fit: BoxFit.fitWidth,
                                    errorBuilder: (_, __, ___) =>
                                        const SizedBox.shrink(),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    '*Each report is available for a single redemption only.',
                                    style: const TextStyle(
                                      fontFamily: 'Montserrat',
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.blue,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                ],
                              );
                            }
                            final p = _plans[idx - 1];
                            final id =
                                int.tryParse(p['id']?.toString() ?? '0') ?? 0;
                            final desc = html_parser
                                    .parse(p['description']?.toString() ?? '')
                                    .body
                                    ?.text ??
                                '';
                            final labs = _labTests[id] ?? [];
                            final imgs = _imagingTests[id] ?? [];
                            final rawAmount = double.tryParse(
                                    p['amount']?.toString() ?? '0') ??
                                0;
                            final discountPct = double.tryParse(
                                    p['discount']?.toString() ?? '0') ??
                                0;
                            final apiFinal = double.tryParse(
                                p['final_amount']?.toString() ?? '');
                            final finalAmount = apiFinal ??
                                (discountPct > 0
                                    ? (rawAmount -
                                        (rawAmount * discountPct / 100))
                                    : rawAmount);
                            final hasDiscount =
                                discountPct > 0 && finalAmount < rawAmount;
                            final isSmall =
                                MediaQuery.sizeOf(context).width < 360;

                            return Container(
                              margin: const EdgeInsets.only(bottom: 14),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [Color(0xFF064E89), Color(0xFF2196BD)],
                                ),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Theme(
                                data: Theme.of(context)
                                    .copyWith(dividerColor: Colors.transparent),
                                child: ExpansionTile(
                                  iconColor: Colors.white,
                                  collapsedIconColor: Colors.white,
                                  title: Text(
                                    p['title']?.toString() ?? '',
                                    style: const TextStyle(
                                      fontFamily: 'Montserrat',
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                  subtitle: Text(
                                    'Instant Video Consultation included: ${p['no_of_appointments'] ?? 0}',
                                    style: const TextStyle(
                                      fontFamily: 'Montserrat',
                                      fontSize: 12,
                                      color: Colors.white70,
                                    ),
                                  ),
                                  children: [
                                    Container(
                                      width: double.infinity,
                                      margin: const EdgeInsets.fromLTRB(
                                          10, 0, 10, 10),
                                      padding: const EdgeInsets.all(14),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          if (desc.isNotEmpty) Text(desc),
                                          if (labs.isNotEmpty) ...[
                                            const SizedBox(height: 8),
                                            Text(s.get('lblLabTestIncluded'),
                                                style: const TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    color: AppColors.lblBlue)),
                                            ...labs.map((t) => Text('→ $t')),
                                          ],
                                          if (imgs.isNotEmpty) ...[
                                            const SizedBox(height: 8),
                                            Text(
                                                s.get('lblImagingScansIncluded'),
                                                style: const TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    color: AppColors.lblBlue)),
                                            ...imgs.map((t) => Text('→ $t')),
                                          ],
                                          const SizedBox(height: 12),
                                          Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.center,
                                            children: [
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Wrap(
                                                      crossAxisAlignment:
                                                          WrapCrossAlignment
                                                              .center,
                                                      spacing: 6,
                                                      runSpacing: 2,
                                                      children: [
                                                        Text(
                                                          '${s.get('lblETB')} ${DateTimeUtils.formatAmount(finalAmount)}',
                                                          style: TextStyle(
                                                            fontFamily:
                                                                'Montserrat',
                                                            fontSize: isSmall
                                                                ? 15
                                                                : 16,
                                                            fontWeight:
                                                                FontWeight.bold,
                                                            color:
                                                                AppColors.blue,
                                                          ),
                                                        ),
                                                        if (hasDiscount)
                                                          Text(
                                                            '${s.get('lblETB')} ${DateTimeUtils.formatAmount(rawAmount)}',
                                                            style: TextStyle(
                                                              fontFamily:
                                                                  'Montserrat',
                                                              fontSize: isSmall
                                                                  ? 11.5
                                                                  : 12.5,
                                                              decoration:
                                                                  TextDecoration
                                                                      .lineThrough,
                                                              color: AppColors
                                                                  .greyDark,
                                                            ),
                                                          ),
                                                      ],
                                                    ),
                                                    if (hasDiscount)
                                                      Padding(
                                                        padding:
                                                            const EdgeInsets
                                                                .only(top: 2),
                                                        child: Container(
                                                          padding:
                                                              const EdgeInsets
                                                                  .symmetric(
                                                                  horizontal: 6,
                                                                  vertical: 2),
                                                          decoration:
                                                              BoxDecoration(
                                                            color: const Color(
                                                                0xFFE8F5E9),
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(
                                                                        4),
                                                          ),
                                                          child: Text(
                                                            '${DateTimeUtils.formatAmount(discountPct)}% ${s.get('lblDiscount')}',
                                                            style: TextStyle(
                                                              fontFamily:
                                                                  'Montserrat',
                                                              fontSize: isSmall
                                                                  ? 10
                                                                  : 10.5,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700,
                                                              color:
                                                                  const Color(
                                                                      0xFF2E7D32),
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      '${s.get('lblValidity')}: ${p['duration'] ?? 0} Months',
                                                      style: TextStyle(
                                                        fontSize: isSmall
                                                            ? 11
                                                            : 12,
                                                        color:
                                                            AppColors.greyDark,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: EvmGradientButton(
                                                  text: s.get('lblPurchaseNow'),
                                                  uppercase: true,
                                                  onPressed: () {
                                                    Navigator.of(context).push(
                                                      MaterialPageRoute(
                                                        builder: (_) =>
                                                            MembershipPaymentScreen(
                                                          planBundle: {
                                                            'id': id,
                                                            'duration':
                                                                p['duration'] ??
                                                                    1,
                                                            'title':
                                                                p['title'] ?? '',
                                                            'description': desc,
                                                            'amount':
                                                                finalAmount
                                                                    .toString(),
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
        ],
      ),
    );
  }
}
