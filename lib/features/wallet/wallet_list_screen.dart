import 'package:carousel_slider/carousel_slider.dart';
import 'package:flutter/material.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/app_preferences.dart';
import '../../core/utils/date_time_utils.dart';
import '../../core/widgets/common_widgets.dart';
import 'wallet_add_screen.dart';
import 'wallet_transactions_screen.dart';

/// Exact port of Android `Fragment_Wallet_List.java`.
class WalletListScreen extends StatefulWidget {
  final VoidCallback onMenuPressed;
  final void Function(String destination, {Map<String, dynamic>? args})
      onNavigateDestination;

  const WalletListScreen({
    super.key,
    required this.onMenuPressed,
    required this.onNavigateDestination,
  });

  @override
  State<WalletListScreen> createState() => _WalletListScreenState();
}

class _WalletListScreenState extends State<WalletListScreen> {
  List<Map<String, dynamic>> _wallets = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadWallets();
  }

  Future<void> _loadWallets() async {
    setState(() => _loading = true);
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.walletList,
        body: {'patient_id': AppPreferences.instance.id},
      );
      if (!mounted) return;
      final list = res is List
          ? res.map((e) => Map<String, dynamic>.from(e as Map)).toList()
          : <Map<String, dynamic>>[];
      setState(() {
        _wallets = list;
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
      body: Column(
        children: [
          EvmAppHeader(
            title: s.get('lblSearchWallet'),
            onMenu: widget.onMenuPressed,
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _loadWallets,
              child: ListView(
                padding: const EdgeInsets.all(14),
                children: [
                  CarouselSlider(
                    options: CarouselOptions(
                      aspectRatio: 1.54,
                      autoPlay: true,
                      viewportFraction: 1.0,
                    ),
                    items: const [
                      'assets/images/slider_1.png',
                      'assets/images/slider_2.png',
                      'assets/images/slider_3.png',
                    ].map((asset) {
                      return ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.asset(
                          asset,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            color: AppColors.darkBlue,
                            child: const Center(
                              child: Icon(Icons.account_balance_wallet,
                                  color: Colors.white, size: 54),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    color: Colors.white,
                    child: ExpansionTile(
                      title: Text(
                        s.get('lblWalletRefundInfo'),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(14),
                          child: Text(s.get('lblWalletPopUp')),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_loading)
                    const EvmShimmerList(count: 2, height: 90)
                  else if (_wallets.isEmpty)
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(s.get('lblWalletNotAvailable')),
                      ),
                    )
                  else
                    ..._wallets.map((w) {
                      final id = int.tryParse(w['id']?.toString() ?? '0') ?? 0;
                      final pid =
                          int.tryParse(w['patient_id']?.toString() ?? '0') ?? 0;
                      final cid =
                          int.tryParse(w['country_id']?.toString() ?? '1') ?? 1;
                      final curr = DateTimeUtils.currencyForCountryId(cid);
                      return Card(
                        color: Colors.white,
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          title: Text(
                            w['country']?.toString() ?? '',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            '$curr ${w['amount'] ?? '0'}',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: AppColors.green,
                            ),
                          ),
                          trailing: TextButton(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => WalletTransactionsScreen(
                                    walletId: id,
                                    patientId: pid,
                                  ),
                                ),
                              );
                            },
                            child: Text(s.get('lblViewDetails')),
                          ),
                        ),
                      );
                    }),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.darkBlue,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    icon: const Icon(Icons.add),
                    label: Text(s.get('lblAddWalletAmount')),
                    onPressed: () async {
                      final added = await Navigator.of(context).push<bool>(
                        MaterialPageRoute(
                          builder: (_) => WalletAddScreen(
                            onNavigateDestination: widget.onNavigateDestination,
                          ),
                        ),
                      );
                      if (added == true) _loadWallets();
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
