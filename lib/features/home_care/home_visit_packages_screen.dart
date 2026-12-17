import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/app_preferences.dart';
import '../../core/widgets/circular_loader.dart';
import '../../core/widgets/common_widgets.dart';
import '../appointments/bank_list_screen.dart';
import 'home_visit_package_details_screen.dart';

/// Exact port of Android `Fragment_Home_Visit_Packages.java`.
class HomeVisitPackagesScreen extends StatefulWidget {
  final VoidCallback onMenuPressed;
  final void Function(String destination, {Map<String, dynamic>? args})
      onNavigateDestination;

  const HomeVisitPackagesScreen({
    super.key,
    required this.onMenuPressed,
    required this.onNavigateDestination,
  });

  @override
  State<HomeVisitPackagesScreen> createState() =>
      _HomeVisitPackagesScreenState();
}

class _HomeVisitPackagesScreenState extends State<HomeVisitPackagesScreen> {
  final List<Map<String, dynamic>> _items = [];
  final Set<int> _openClaimRows = {};
  bool _loading = true;
  bool _hasMore = false;
  int _currentPage = 1;

  @override
  void initState() {
    super.initState();
    _loadPackages(isFirstLoad: true);
  }

  Future<void> _loadPackages({required bool isFirstLoad}) async {
    if (isFirstLoad) {
      setState(() {
        _loading = true;
        _currentPage = 1;
        _items.clear();
      });
    }
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.homeVisitPackageList,
        body: {
          'patient_id': AppPreferences.instance.id,
          'page_no': _currentPage,
        },
      );
      if (!mounted) return;
      final list = (res is Map && res['obj'] is List)
          ? (res['obj'] as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList()
          : <Map<String, dynamic>>[];
      setState(() {
        _items.addAll(list);
        _hasMore = list.length >= 10;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _refundToWallet(int id, int institutePackageId) async {
    final s = AppStrings.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(s.get('lblAreYouSureRefundToWallet')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(s.get('lblCancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(s.get('lblYes')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.homeCareRefundWallet,
        body: {'id': id, 'institute_package_id': institutePackageId},
      );
      if (!mounted) return;
      LoadingDialog.hide(context);
      if (res is Map && res['response_code']?.toString() == '200') {
        await _loadPackages(isFirstLoad: true);
        if (!mounted) return;
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            content: Text(res['obj']?.toString() ?? ''),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(s.get('lblOk')),
              ),
            ],
          ),
        );
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.jsonBody?['msg']?.toString() ?? e.message);
    }
  }

  String _formatStartDate(String? raw) {
    if (raw == null || raw.isEmpty || raw == 'null') return 'N/A';
    try {
      final d = DateFormat('yyyy-MM-dd').parse(raw);
      return DateFormat('MM/dd/yyyy').format(d);
    } catch (_) {
      return raw;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          EvmAppHeader(
            title: s.get('lblMyHomecarePackages'),
            onMenu: widget.onMenuPressed,
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                await AppPreferences.instance.remove('doctor_data');
                await _loadPackages(isFirstLoad: true);
              },
              child: _loading
                  ? const EvmShimmerList(count: 6, height: 150)
                  : _items.isEmpty
                      ? ListView(
                          children: [
                            const SizedBox(height: 100),
                            Center(child: Text(s.get('lblRecordNotFound'))),
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(12),
                          itemCount: _items.length + (_hasMore ? 1 : 0),
                          itemBuilder: (_, i) {
                            if (i == _items.length) {
                              return ElevatedButton(
                                onPressed: () {
                                  _currentPage++;
                                  _loadPackages(isFirstLoad: false);
                                },
                                child: Text(s.get('lblLoadMore')),
                              );
                            }

                            final item = _items[i];
                            final id =
                                int.tryParse(item['id']?.toString() ?? '0') ??
                                    0;
                            final instId = int.tryParse(
                                    item['institute_id']?.toString() ?? '0') ??
                                0;
                            final pkgId = int.tryParse(
                                    item['institute_package_id']?.toString() ??
                                        '0') ??
                                0;
                            final cancelReq = int.tryParse(
                                    item['cancellation_request_status']
                                            ?.toString() ??
                                        '0') ??
                                0;
                            final cancelApp = int.tryParse(
                                    item['cancellation_approval_status']
                                            ?.toString() ??
                                        '0') ??
                                0;
                            final rejected = int.tryParse(
                                    item['rejected']?.toString() ?? '0') ??
                                0;
                            final refundedAmount = double.tryParse(
                                    item['refunded_amount']?.toString() ??
                                        '0') ??
                                0;
                            final paymentStatus = int.tryParse(
                                    item['payment_status']?.toString() ??
                                        '0') ??
                                0;
                            final refundType =
                                item['refund_type']?.toString() ?? '';
                            final refundAcc =
                                item['refund_account_number']?.toString() ?? '';
                            final cancelReason =
                                item['cancellation_reason']?.toString() ?? '';
                            final rejectedReason =
                                item['rejected_reason']?.toString() ?? '';
                            final pkgPrice =
                                (item['package_price'] ?? item['price'] ?? 0)
                                    .toString();
                            final purchasedDate =
                                (item['created_timestamp']?.toString() ?? '')
                                    .split(' ')
                                    .first;
                            final startDate = _formatStartDate(
                                item['start_date']?.toString());
                            final phone = item['institute_public_contact_no']
                                    ?.toString() ??
                                '';

                            final showClaim = ((cancelApp == 1 &&
                                        refundedAmount != 0) ||
                                    rejected == 1) &&
                                paymentStatus == 1;
                            final claimOpen = _openClaimRows.contains(id);

                            return Card(
                              color: Colors.white,
                              margin: const EdgeInsets.only(bottom: 12),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14)),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        AuthNetworkImage(
                                          endpoint:
                                              ApiEndpoints.homeCareProfilePic,
                                          queryParams: {
                                            'userId': instId,
                                            'docType': 'PackagePic$pkgId',
                                          },
                                          placeholderAsset:
                                              'assets/images/homecare_default_profile_image.png',
                                          width: 56,
                                          height: 56,
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Expanded(
                                                    child: Text(
                                                      item['display_name']
                                                              ?.toString() ??
                                                          '',
                                                      style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        fontSize: 15,
                                                        color:
                                                            AppColors.primary,
                                                      ),
                                                    ),
                                                  ),
                                                  if (cancelReq == 0 &&
                                                      rejected == 0)
                                                    Container(
                                                      padding: const EdgeInsets
                                                          .symmetric(
                                                          horizontal: 8,
                                                          vertical: 2),
                                                      decoration: BoxDecoration(
                                                        color: AppColors.green,
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(10),
                                                      ),
                                                      child: Text(
                                                        s.get('lblActive'),
                                                        style: const TextStyle(
                                                          color: Colors.white,
                                                          fontSize: 11,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                        ),
                                                      ),
                                                    ),
                                                ],
                                              ),
                                              Text(
                                                item['institute_name']
                                                        ?.toString() ??
                                                    '',
                                                style: const TextStyle(
                                                    fontSize: 12,
                                                    color: AppColors.lightBlue),
                                              ),
                                              Text(
                                                '${s.get('lblETB')} $pkgPrice',
                                                style: const TextStyle(
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.bold,
                                                  color: AppColors.darkBlue,
                                                ),
                                              ),
                                              Text(
                                                'Purchased: $purchasedDate | Start: $startDate',
                                                style: const TextStyle(
                                                    fontSize: 11,
                                                    color: AppColors.greyDark),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (phone.isNotEmpty && phone != 'null')
                                          IconButton(
                                            icon: const Icon(Icons.call,
                                                color: AppColors.green),
                                            onPressed: () => launchUrl(
                                                Uri.parse('tel:$phone')),
                                          ),
                                      ],
                                    ),
                                    if (cancelReq == 1)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 6),
                                        child: Text(
                                          cancelApp == 1
                                              ? s.get(
                                                  'lblCancellationStatusAccepted')
                                              : s.get(
                                                  'lblCancellationStatusPending'),
                                          style: const TextStyle(
                                              color: AppColors.red,
                                              fontWeight: FontWeight.w600),
                                        ),
                                      )
                                    else if (rejected == 1)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 6),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              s.get(
                                                  'lblPackageBookingRejected'),
                                              style: const TextStyle(
                                                  color: AppColors.red,
                                                  fontWeight: FontWeight.w600),
                                            ),
                                            if (rejectedReason.isNotEmpty &&
                                                rejectedReason != 'null')
                                              Text(
                                                'Rejected Reason: $rejectedReason',
                                                style: const TextStyle(
                                                    fontSize: 12),
                                              ),
                                          ],
                                        ),
                                      ),
                                    if (cancelReason.isNotEmpty &&
                                        cancelReason != 'null')
                                      Text(cancelReason,
                                          style: const TextStyle(fontSize: 12)),
                                    if (cancelApp == 1 && refundedAmount == 0)
                                      Text(
                                        s.get('lblNotEligibleForRefund'),
                                        style: const TextStyle(
                                            color: AppColors.greyDark),
                                      ),
                                    if (paymentStatus == -1 ||
                                        paymentStatus == -2)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 6),
                                        child: Text(
                                          refundType == '1'
                                              ? '${refundAcc.replaceAll(RegExp(r'.(?=.{4})'), 'x')} ${paymentStatus == -1 ? '(Pending)' : '(Success)'}'
                                              : s.get(
                                                  'lblRefundToWalletSuccess'),
                                          style: const TextStyle(
                                              color: AppColors.green,
                                              fontWeight: FontWeight.w600),
                                        ),
                                      ),
                                    const SizedBox(height: 8),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        if (showClaim)
                                          OutlinedButton(
                                            onPressed: () {
                                              setState(() {
                                                if (claimOpen) {
                                                  _openClaimRows.remove(id);
                                                } else {
                                                  _openClaimRows.add(id);
                                                }
                                              });
                                            },
                                            child: Text(
                                                '${s.get('lblClaimRefundCAPS')} (${s.get('lblETB')} $refundedAmount)'),
                                          ),
                                        const SizedBox(width: 8),
                                        ElevatedButton(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: AppColors.darkBlue,
                                            foregroundColor: Colors.white,
                                          ),
                                          onPressed: () async {
                                            final changed =
                                                await Navigator.of(context)
                                                    .push<bool>(
                                              MaterialPageRoute(
                                                builder: (_) =>
                                                    HomeVisitPackageDetailsScreen(
                                                  detailsBundle: {
                                                    'list_id': id,
                                                    'institute_id': instId,
                                                    'institute_package_id':
                                                        pkgId,
                                                    'patient_address':
                                                        item['patient_address'],
                                                    'purchased_date':
                                                        purchasedDate,
                                                    'start_date': startDate,
                                                    'cancellation_request_status':
                                                        cancelReq,
                                                    'cancellation_approval_status':
                                                        cancelApp,
                                                    'rejected': rejected,
                                                  },
                                                ),
                                              ),
                                            );
                                            if (changed == true) {
                                              _loadPackages(isFirstLoad: true);
                                            }
                                          },
                                          child: Text(s.get('lblViewDetails')),
                                        ),
                                      ],
                                    ),
                                    if (showClaim && claimOpen) ...[
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: OutlinedButton(
                                              onPressed: () async {
                                                final done =
                                                    await Navigator.of(context)
                                                        .push<bool>(
                                                  MaterialPageRoute(
                                                    builder: (_) =>
                                                        BankListScreen(
                                                      refundBundleHomeVisitPackage:
                                                          jsonEncode(item),
                                                    ),
                                                  ),
                                                );
                                                if (done == true) {
                                                  _loadPackages(
                                                      isFirstLoad: true);
                                                }
                                              },
                                              child: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Text(s.get('lblRefundToBank')),
                                                  Text(
                                                    s.get('lblWithin7Days'),
                                                    style: const TextStyle(
                                                        fontSize: 10),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: ElevatedButton(
                                              onPressed: () =>
                                                  _refundToWallet(id, pkgId),
                                              child: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Text(s.get(
                                                      'lblRefundToWallet')),
                                                  Text(
                                                    s.get('lblInstantRefund'),
                                                    style: const TextStyle(
                                                        fontSize: 10),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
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
