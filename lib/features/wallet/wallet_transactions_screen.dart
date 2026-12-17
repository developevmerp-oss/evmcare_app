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
      final res = await ApiClient.instance.post(
        ApiEndpoints.walletTransactionsList,
        body: {'wallet_id': widget.walletId},
      );
      if (!mounted) return;
      final list = res is List
          ? res.map((e) => Map<String, dynamic>.from(e as Map)).toList()
          : <Map<String, dynamic>>[];
      setState(() {
        _txs = list;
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

  void _showInfoDialog(Map<String, dynamic> tx) {
    final s = AppStrings.of(context);
    final type = int.tryParse(tx['type']?.toString() ?? '0') ?? 0;
    final pType = int.tryParse(tx['provider_type']?.toString() ?? '0') ?? 0;
    final slotBookingId =
        int.tryParse(tx['slot_booking_id']?.toString() ?? '0') ?? 0;
    final memId =
        int.tryParse(tx['membership_plan_purchased_id']?.toString() ?? '0') ??
            0;
    final slotDatetime = tx['slot_datetime']?.toString() ?? '';
    final providerInfo = tx['provider_info']?.toString() ?? '';

    String dateLabel;
    if (type == 2 &&
        slotBookingId != 0 &&
        (slotDatetime == 'null' || slotDatetime.isEmpty)) {
      dateLabel = DateTimeUtils.addThreeHoursFormatted(
          tx['created_timestamp']?.toString());
    } else {
      dateLabel = DateTimeUtils.utcToEatFormatted(slotDatetime);
    }

    String msg = '';
    if (type == 1) {
      if (pType == 6) {
        msg = '${s.get('lblRefundForHomecarePackage')}\n$providerInfo';
      } else {
        msg = '$providerInfo\n$dateLabel';
      }
    } else if (type == 2 && slotBookingId != 0) {
      if (pType == 6) {
        msg = '${s.get('lblCreditUsedForHomecarePackage')}\n$providerInfo';
      } else if (slotDatetime == 'null' || slotDatetime.isEmpty) {
        msg =
            '${s.get('lblCreditUsedForInstantConsultation')} - $dateLabel';
      } else {
        msg = '$providerInfo\n$dateLabel';
      }
    } else if (type == 2 && memId != 0) {
      if (pType == 6) {
        msg = '${s.get('lblCreditUsedForHomecarePackage')} $providerInfo';
      } else {
        msg =
            '${s.get('txtTransactionType2Alt2')}${tx['membership_plan_purchased_title'] ?? ''}';
      }
    }

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(msg.trim()),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(s.get('lblOk')),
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
