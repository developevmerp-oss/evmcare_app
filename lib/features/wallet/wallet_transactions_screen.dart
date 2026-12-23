import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/utils/date_time_utils.dart';
import '../../core/widgets/common_widgets.dart';

/// Exact port of Android `Fragment_Wallet_Transactions.java`.
class WalletTransactionsScreen extends StatefulWidget {
  final int walletId;
  final int patientId;

  const WalletTransactionsScreen({
    super.key,
    required this.walletId,
    required this.patientId,
  });

  @override
  State<WalletTransactionsScreen> createState() =>
      _WalletTransactionsScreenState();
}

class _WalletTransactionsScreenState extends State<WalletTransactionsScreen> {
  final _searchCtrl = TextEditingController();
  List<Map<String, dynamic>> _txs = [];
  Map<int, Map<String, dynamic>> _pkgBookingsById = {};
  final Map<int, String> _instituteNamesById = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadTxs();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadTxs() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait<dynamic>([
        ApiClient.instance.post(
          ApiEndpoints.walletTransactionsList,
          body: {'wallet_id': widget.walletId},
        ),
        ApiClient.instance
            .post(
              ApiEndpoints.homeVisitPackageList,
              body: {'patient_id': widget.patientId},
            )
            .catchError((_) => null),
      ]);
      if (!mounted) return;
      final res = results[0];
      final pkgRes = results[1];
      final list = res is List
          ? res.map((e) => Map<String, dynamic>.from(e as Map)).toList()
          : <Map<String, dynamic>>[];
      final pkgMap = <int, Map<String, dynamic>>{};
      if (pkgRes is Map && pkgRes['obj'] is List) {
        for (final item in pkgRes['obj'] as List) {
          if (item is Map) {
            final m = Map<String, dynamic>.from(item);
            final id = int.tryParse(m['id']?.toString() ?? '0') ?? 0;
            if (id > 0) pkgMap[id] = m;
          }
        }
      }
      setState(() {
        _txs = list;
        _pkgBookingsById = pkgMap;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _formatDateOnly(String? raw) {
    if (raw == null || raw.isEmpty || raw == 'null') return '';
    try {
      final dt = DateFormat('MM/dd/yyyy HH:mm:ss', 'en_US').parse(raw);
      return DateFormat('MM/dd/yyyy', 'en_US').format(dt);
    } catch (_) {
      return raw.split(' ').first;
    }
  }

  String? _cleanStr(dynamic v) {
    final str = v?.toString().trim() ?? '';
    if (str.isEmpty || str.toLowerCase() == 'null') return null;
    return str;
  }

  Future<String?> _resolveInstituteName(int providerId) async {
    if (providerId <= 0) return null;
    if (_instituteNamesById.containsKey(providerId)) {
      return _instituteNamesById[providerId];
    }
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.homeCareDetails,
        body: {'id': providerId},
      );
      if (res is Map && res['obj'] is Map) {
        final obj = res['obj'] as Map;
        final name = _cleanStr(obj['institute_name']) ??
            _cleanStr(obj['display_name']) ??
            _cleanStr(obj['name']);
        if (name != null) {
          _instituteNamesById[providerId] = name;
          return name;
        }
      }
    } catch (_) {}
    return null;
  }

  Future<void> _showInfoDialog(Map<String, dynamic> tx) async {
    final s = AppStrings.of(context);
    final isSmall = MediaQuery.sizeOf(context).width < 360;

    final type = int.tryParse(tx['type']?.toString() ?? '0') ?? 0;
    final pType = int.tryParse(tx['provider_type']?.toString() ?? '0') ?? 0;
    final providerId = int.tryParse(tx['provider_id']?.toString() ?? '0') ?? 0;
    final memId =
        int.tryParse(tx['membership_plan_purchased_id']?.toString() ?? '0') ??
            0;
    final isCredit = type == 1 || type == 3;
    final amt = DateTimeUtils.formatAmount(tx['amount']);

    final providerInfo = _cleanStr(tx['provider_info']);
    final membershipTitle = _cleanStr(tx['membership_plan_purchased_title']);
    final txName = _cleanStr(tx['name']);

    final pkg = memId > 0 ? _pkgBookingsById[memId] : null;
    final pkgName = pkg != null
        ? (_cleanStr(pkg['display_name']) ?? _cleanStr(pkg['name']))
        : null;
    var instituteName =
        pkg != null ? _cleanStr(pkg['institute_name']) : null;
    if (instituteName == null && providerInfo == null && pType == 6 && providerId > 0) {
      instituteName = await _resolveInstituteName(providerId);
      if (!mounted) return;
    }

    final actionLabel = type == 1
        ? (pType == 6
            ? s.get('lblHomecarePackageRefund')
            : s.get('lblAppointmentRefunds'))
        : type == 2
            ? s.get('lblCreditUsed')
            : type == 3
                ? s.get('lblWalletPopUp')
                : s.get('lblWalletTransactions');

    final primaryName = providerInfo ??
        pkgName ??
        membershipTitle ??
        instituteName ??
        txName ??
        actionLabel;

    final secondarySubtitle = (pkgName != null &&
            instituteName != null &&
            primaryName != instituteName)
        ? instituteName
        : null;

    final createdTs = _cleanStr(tx['created_timestamp']);
    final slotDatetime = _cleanStr(tx['slot_datetime']);
    final actionTimestamp = createdTs != null
        ? DateTimeUtils.addThreeHoursFormatted(createdTs)
        : '';
    final slotTimestamp = slotDatetime != null
        ? DateTimeUtils.utcToEatFormatted(slotDatetime)
        : '';
    final actionTimeLabel = type == 1
        ? 'Refund Time'
        : type == 2
            ? 'Debit Time'
            : type == 3
                ? 'Credit Time'
                : 'Transaction Time';
    final actionTimeIcon =
        type == 1 ? Icons.replay_rounded : Icons.access_time_rounded;

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        contentPadding: EdgeInsets.fromLTRB(
          isSmall ? 18 : 22,
          isSmall ? 18 : 22,
          isSmall ? 18 : 22,
          8,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              primaryName,
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: isSmall ? 14 : 15,
                fontWeight: FontWeight.w700,
                color: AppColors.blue,
              ),
            ),
            if (secondarySubtitle != null) ...[
              const SizedBox(height: 4),
              Text(
                secondarySubtitle,
                style: TextStyle(
                  fontFamily: 'Montserrat',
                  fontSize: isSmall ? 12.5 : 13,
                  fontWeight: FontWeight.w500,
                  color: AppColors.lightBlue,
                ),
              ),
            ],
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    actionLabel,
                    style: TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: isSmall ? 12 : 12.5,
                      color: AppColors.greyDark,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '$amt ${isCredit ? 'Cr' : 'Dr'}',
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: isSmall ? 13 : 13.5,
                    fontWeight: FontWeight.w700,
                    color: isCredit ? AppColors.green : AppColors.red,
                  ),
                ),
              ],
            ),
            if (slotTimestamp.isNotEmpty && slotTimestamp != actionTimestamp) ...[
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Icon(
                      Icons.event_available_outlined,
                      size: isSmall ? 15 : 16,
                      color: AppColors.lightBlue,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Appointment Time',
                          style: TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: isSmall ? 11 : 11.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.blue,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          slotTimestamp,
                          style: TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: isSmall ? 12 : 12.5,
                            color: AppColors.greyDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
            if (actionTimestamp.isNotEmpty) ...[
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Icon(
                      actionTimeIcon,
                      size: isSmall ? 15 : 16,
                      color: AppColors.lightBlue,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          actionTimeLabel,
                          style: TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: isSmall ? 11 : 11.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.blue,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          actionTimestamp,
                          style: TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: isSmall ? 12 : 12.5,
                            color: AppColors.greyDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              s.get('lblOk'),
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontWeight: FontWeight.w600,
                fontSize: isSmall ? 13 : 14,
                color: AppColors.blue,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final q = _searchCtrl.text.trim();
    final filtered = q.isEmpty
        ? _txs
        : _txs.where((tx) {
            final dateOnly = _formatDateOnly(tx['created_timestamp']?.toString());
            return dateOnly.contains(q);
          }).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          const EvmPlusRedWatermark(),
          Column(
            children: [
              EvmAppHeader(
                title: s.get('lblWalletTransactions'),
                onBack: () => Navigator.of(context).pop(),
              ),
              if (_txs.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: TextField(
                    controller: _searchCtrl,
                    decoration: evmRoundedInputDecoration(
                      hintText: s.get('lblSearch'),
                      prefixIcon: const Icon(Icons.search),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _loadTxs,
                  child: _loading
                      ? const EvmShimmerList(count: 6, height: 80)
                      : filtered.isEmpty
                          ? ListView(
                              children: [
                                const SizedBox(height: 100),
                                Center(
                                    child: Text(s.get(
                                        'lblWalletTransactionsNotAvailable'))),
                              ],
                            )
                          : ListView.builder(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              itemCount: filtered.length,
                              itemBuilder: (_, i) {
                                final tx = filtered[i];
                                final type = int.tryParse(
                                        tx['type']?.toString() ?? '0') ??
                                    0;
                                final pType = int.tryParse(
                                        tx['provider_type']?.toString() ??
                                            '0') ??
                                    0;
                                final isCredit = type == 1 || type == 3;
                                final dateOnly = _formatDateOnly(
                                    tx['created_timestamp']?.toString());
                                final mappedTitle = type == 1
                                    ? (pType == 6
                                        ? s.get('lblHomecarePackageRefund')
                                        : s.get('lblAppointmentRefunds'))
                                    : type == 2
                                        ? s.get('lblCreditUsed')
                                        : type == 3
                                            ? s.get('lblWalletPopUp')
                                            : (tx['name']?.toString() ?? '');

                                return EvmCard(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 12),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              dateOnly,
                                              style: const TextStyle(
                                                fontFamily: 'Montserrat',
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: AppColors.lblBlue,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              mappedTitle,
                                              style: const TextStyle(
                                                fontFamily: 'Montserrat',
                                                fontSize: 12,
                                                color: AppColors.greyDark,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        '${DateTimeUtils.formatAmount(tx['amount'] ?? 0)} ',
                                        style: const TextStyle(
                                          fontFamily: 'Montserrat',
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                          color: AppColors.lblBlue,
                                        ),
                                      ),
                                      Text(
                                        isCredit ? 'Cr' : 'Dr',
                                        style: TextStyle(
                                          fontFamily: 'Montserrat',
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                          color: isCredit
                                              ? AppColors.green
                                              : AppColors.red,
                                        ),
                                      ),
                                      if (type != 3) ...[
                                        const SizedBox(width: 8),
                                        InkWell(
                                          onTap: () => _showInfoDialog(tx),
                                          child: Image.asset(
                                            'assets/images/ic_info.png',
                                            width: 20,
                                            height: 20,
                                            color: AppColors.lblBlue,
                                            errorBuilder: (_, __, ___) =>
                                                const Icon(Icons.info_outline,
                                                    size: 20,
                                                    color: AppColors.lblBlue),
                                          ),
                                        ),
                                      ],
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
