import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/app_preferences.dart';
import '../../core/utils/date_time_utils.dart';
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
  bool _loadingMore = false;
  bool _hasMore = false;
  int _currentPage = 1;

  @override
  void initState() {
    super.initState();
    _loadPackages(isFirstLoad: true);
  }

  Future<void> _loadPackages({required bool isFirstLoad}) async {
    if (!isFirstLoad && (_loadingMore || !_hasMore || _loading)) return;
    if (isFirstLoad) {
      setState(() {
        _loading = true;
        _loadingMore = false;
        _currentPage = 1;
        _items.clear();
      });
    } else {
      setState(() {
        _loadingMore = true;
        _currentPage++;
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
        _loadingMore = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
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
                      : EvmInfiniteScrollListener(
                          hasMore: _hasMore,
                          isLoading: _loadingMore,
                          onLoadMore: () => _loadPackages(isFirstLoad: false),
                          child: ListView.builder(
                            padding: const EdgeInsets.all(12),
                            itemCount: _items.length + (_loadingMore ? 1 : 0),
                            itemBuilder: (_, i) {
                              if (i == _items.length) {
                                return const EvmLoadMoreShimmer();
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
                            final hasCancelReason = cancelReason.isNotEmpty &&
                                cancelReason.toLowerCase() != 'null';
                            final isRejected = rejected == 1 ||
                                (cancelReq == 0 && hasCancelReason);
                            final pkgStatusRaw = item['package_status']
                                    ?.toString()
                                    .trim()
                                    .toLowerCase() ??
                                '';
                            final statusRaw = item['status']
                                    ?.toString()
                                    .trim()
                                    .toLowerCase() ??
                                '';
                            final visitsStatusRaw = item['home_visits_status']
                                    ?.toString()
                                    .trim()
                                    .toLowerCase() ??
                                '';
                            final completedVisits = int.tryParse(
                                    item['completed_home_visits_count']
                                            ?.toString() ??
                                        '0') ??
                                0;
                            final assignedVisits = int.tryParse(
                                    item['assigned_home_visits_count']
                                            ?.toString() ??
                                        '0') ??
                                0;
                            final pendingVisits = int.tryParse(
                                    item['pending_home_visits_count']
                                            ?.toString() ??
                                        '0') ??
                                0;
                            final isCompleted = !isRejected &&
                                cancelReq == 0 &&
                                (pkgStatusRaw == '2' ||
                                    pkgStatusRaw == '3' ||
                                    pkgStatusRaw == 'completed' ||
                                    statusRaw == '2' ||
                                    statusRaw == '3' ||
                                    statusRaw == 'completed' ||
                                    visitsStatusRaw == 'completed' ||
                                    (completedVisits > 0 &&
                                        pendingVisits == 0 &&
                                        assignedVisits == 0));
                            final pkgPrice = DateTimeUtils.formatAmount(
                                item['package_price'] ?? item['price'] ?? 0);
                            final purchasedDate = DateTimeUtils.formatDateOnly(
                                item['created_timestamp']?.toString());
                            final startDate = _formatStartDate(
                                item['start_date']?.toString());
                            final phone = item['institute_public_contact_no']
                                    ?.toString() ??
                                '';

                            final showClaim = !isCompleted &&
                                ((cancelApp == 1 && refundedAmount != 0) ||
                                    isRejected) &&
                                paymentStatus == 1;
                            final claimAmount = refundedAmount > 0
                                ? DateTimeUtils.formatAmount(refundedAmount)
                                : pkgPrice;
                            final claimOpen = _openClaimRows.contains(id);

                            return EvmCard(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: EdgeInsets.zero,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(13),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Stack(
                                      children: [
                                        SizedBox(
                                          height: 200,
                                          width: double.infinity,
                                          child: AuthNetworkImage(
                                            endpoint:
                                                ApiEndpoints.homeCareProfilePic,
                                            queryParams: {
                                              'userId': instId,
                                              'docType': 'PackagePic$pkgId',
                                            },
                                            placeholderAsset:
                                                'assets/images/homecare_default_profile_image.png',
                                            width: double.infinity,
                                            height: 200,
                                          ),
                                        ),
                                        if (cancelReq == 0 && rejected == 0)
                                          Positioned(
                                            top: 10,
                                            right: 10,
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 4),
                                              decoration: BoxDecoration(
                                                color: Colors.white,
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                                border: Border.all(
                                                    color: AppColors.lightBlue),
                                              ),
                                              child: Text(
                                                s.get('lblActive'),
                                                style: const TextStyle(
                                                  color: AppColors.lightBlue,
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                    const Divider(
                                      height: 1,
                                      thickness: 1,
                                      color: AppColors.cardStroke,
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.all(14),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            item['display_name']?.toString() ??
                                                '',
                                            style: const TextStyle(
                                              fontFamily: 'Montserrat',
                                              fontWeight: FontWeight.bold,
                                              fontSize: 15.5,
                                              color: AppColors.blue,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            item['institute_name']
                                                    ?.toString() ??
                                                '',
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              color: AppColors.lightBlue,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          const SizedBox(height: 10),
                                          Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.center,
                                            children: [
                                              Expanded(
                                                child: Column(
                                                  children: [
                                                    Row(
                                                      children: [
                                                        const CircleIconBadge(
                                                          icon: Icons
                                                              .calendar_today,
                                                          size: 20,
                                                          iconSize: 11,
                                                        ),
                                                        const SizedBox(width: 6),
                                                        Expanded(
                                                          child: Text(
                                                            'Purchased: $purchasedDate',
                                                            style:
                                                                const TextStyle(
                                                              fontSize: 11.5,
                                                              color: AppColors
                                                                  .greyDark,
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                    const SizedBox(height: 5),
                                                    Row(
                                                      children: [
                                                        const CircleIconBadge(
                                                          icon: Icons
                                                              .event_available,
                                                          size: 20,
                                                          iconSize: 11,
                                                        ),
                                                        const SizedBox(width: 6),
                                                        Expanded(
                                                          child: Text(
                                                            'Start: $startDate',
                                                            style:
                                                                const TextStyle(
                                                              fontSize: 11.5,
                                                              color: AppColors
                                                                  .greyDark,
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                '${s.get('lblETB')} $pkgPrice',
                                                style: const TextStyle(
                                                  fontFamily: 'Montserrat',
                                                  fontSize: 18,
                                                  fontWeight: FontWeight.bold,
                                                  color: AppColors.blue,
                                                ),
                                              ),
                                            ],
                                          ),
                                          if (cancelReq == 1)
                                            Padding(
                                              padding:
                                                  const EdgeInsets.only(top: 8),
                                              child: Text(
                                                cancelApp == 1
                                                    ? s.get(
                                                        'lblCancellationStatusAccepted')
                                                    : s.get(
                                                        'lblCancellationStatusPending'),
                                                style: const TextStyle(
                                                  color: AppColors.red,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            )
                                          else if (isRejected)
                                            Padding(
                                              padding:
                                                  const EdgeInsets.only(top: 8),
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    s.get(
                                                        'lblPackageBookingRejected'),
                                                    style: const TextStyle(
                                                      color: AppColors.red,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                  if (rejectedReason
                                                          .isNotEmpty &&
                                                      rejectedReason != 'null')
                                                    Text(
                                                      '${s.get('lblRejectedReason')}: $rejectedReason',
                                                      style: const TextStyle(
                                                          fontSize: 12),
                                                    )
                                                  else if (hasCancelReason)
                                                    Text(
                                                      '${s.get('lblRejectedReason')}: $cancelReason',
                                                      style: const TextStyle(
                                                          fontSize: 12),
                                                    ),
                                                ],
                                              ),
                                            )
                                          else if (isCompleted)
                                            Padding(
                                              padding:
                                                  const EdgeInsets.only(top: 8),
                                              child: Text(
                                                s.get('lblPackageCompleted'),
                                                style: TextStyle(
                                                  color: AppColors.green,
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: MediaQuery.sizeOf(
                                                                  context)
                                                              .width <
                                                          360
                                                      ? 12.5
                                                      : 13.5,
                                                ),
                                              ),
                                            ),
                                          if (!isRejected && hasCancelReason)
                                            Padding(
                                              padding:
                                                  const EdgeInsets.only(top: 4),
                                              child: Text(cancelReason,
                                                  style: const TextStyle(
                                                      fontSize: 12)),
                                            ),
                                          if (cancelApp == 1 &&
                                              !isRejected &&
                                              refundedAmount == 0)
                                            Padding(
                                              padding:
                                                  const EdgeInsets.only(top: 4),
                                              child: Text(
                                                s.get(
                                                    'lblNotEligibleForRefund'),
                                                style: const TextStyle(
                                                    color: AppColors.greyDark),
                                              ),
                                            ),
                                          if (paymentStatus == -1 ||
                                              paymentStatus == -2)
                                            Padding(
                                              padding:
                                                  const EdgeInsets.only(top: 6),
                                              child: Text(
                                                refundType == '1'
                                                    ? '${refundAcc.replaceAll(RegExp(r'.(?=.{4})'), 'x')} ${paymentStatus == -1 ? '(Pending)' : '(Success)'}'
                                                    : s.get(
                                                        'lblRefundToWalletSuccess'),
                                                style: const TextStyle(
                                                  color: AppColors.green,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          const SizedBox(height: 12),
                                          Row(
                                            children: [
                                              Expanded(
                                                flex: 85,
                                                child: EvmGradientButton(
                                                  text: s.get('lblViewDetails'),
                                                  height: 40,
                                                  onPressed: () async {
                                                    final changed =
                                                        await Navigator.of(
                                                                context)
                                                            .push<bool>(
                                                      MaterialPageRoute(
                                                        builder: (_) =>
                                                            HomeVisitPackageDetailsScreen(
                                                          detailsBundle: {
                                                            'list_id': id,
                                                            'institute_id':
                                                                instId,
                                                            'institute_package_id':
                                                                pkgId,
                                                            'patient_address': item[
                                                                'patient_address'],
                                                            'purchased_date':
                                                                '${s.get('lblPurchasedDate')}: $purchasedDate',
                                                            'start_date':
                                                                '${s.get('lblStartDate')}: $startDate',
                                                            'cancellation_request_status':
                                                                cancelReq,
                                                            'cancellation_approval_status':
                                                                cancelApp,
                                                            'rejected':
                                                                isRejected
                                                                    ? 1
                                                                    : 0,
                                                            'is_completed':
                                                                isCompleted
                                                                    ? 1
                                                                    : 0,
                                                            'rejected_reason':
                                                                rejectedReason,
                                                            'cancellation_reason':
                                                                cancelReason,
                                                            'refunded_amount':
                                                                refundedAmount,
                                                            'payment_status':
                                                                paymentStatus,
                                                            'refund_type':
                                                                refundType,
                                                            'refund_account_number':
                                                                refundAcc,
                                                            'refund_bank_name':
                                                                item['refund_bank_name']
                                                                        ?.toString() ??
                                                                    '',
                                                          },
                                                        ),
                                                      ),
                                                    );
                                                    if (changed == true) {
                                                      _loadPackages(
                                                          isFirstLoad: true);
                                                    }
                                                  },
                                                ),
                                              ),
                                              if (phone.isNotEmpty &&
                                                  phone != 'null') ...[
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  flex: 15,
                                                  child: InkWell(
                                                    onTap: () => launchUrl(
                                                        Uri.parse('tel:$phone')),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            8),
                                                    child: Container(
                                                      height: 40,
                                                      decoration: BoxDecoration(
                                                        color: Colors.white,
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(8),
                                                        border: Border.all(
                                                            color: AppColors
                                                                .cardStroke),
                                                      ),
                                                      child: const Icon(
                                                        Icons.call,
                                                        color: AppColors.green,
                                                        size: 20,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                          if (showClaim) ...[
                                            const SizedBox(height: 8),
                                            EvmGradientButton(
                                              text:
                                                  '${s.get('lblClaimRefundCAPS')} (${s.get('lblETB')} $claimAmount)',
                                              height: 38,
                                              onPressed: () {
                                                setState(() {
                                                  if (claimOpen) {
                                                    _openClaimRows.remove(id);
                                                  } else {
                                                    _openClaimRows.add(id);
                                                  }
                                                });
                                              },
                                            ),
                                          ],
                                          if (showClaim && claimOpen) ...[
                                            const SizedBox(height: 8),
                                            IntrinsicHeight(
                                              child: Row(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.stretch,
                                                children: [
                                                Expanded(
                                                  child: EvmGradientButton(
                                                    height: MediaQuery.sizeOf(
                                                                    context)
                                                                .width <
                                                            360
                                                        ? 48
                                                        : 44,
                                                    text:
                                                        '${s.get('lblRefundToWallet')}\n(${s.get('lblInstantRefund')})',
                                                    onPressed: () =>
                                                        _refundToWallet(
                                                            id, pkgId),
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  child: EvmGradientButton(
                                                    height: MediaQuery.sizeOf(
                                                                    context)
                                                                .width <
                                                            360
                                                        ? 48
                                                        : 44,
                                                    text:
                                                        '${s.get('lblRefundToBank')}\n(${s.get('lblWithin7Days')})',
                                                    onPressed: () async {
                                                      final done =
                                                          await Navigator.of(
                                                                  context)
                                                              .push<bool>(
                                                        MaterialPageRoute(
                                                          builder: (_) =>
                                                              BankListScreen(
                                                            refundBundleHomeVisitPackage:
                                                                jsonEncode(
                                                                    item),
                                                          ),
                                                        ),
                                                      );
                                                      if (done == true) {
                                                        _loadPackages(
                                                            isFirstLoad: true);
                                                      }
                                                    },
                                                  ),
                                                ),
                                              ],
                                            ),
                                            ),
                                          ],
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
          ),
        ],
      ),
    );
  }
}
