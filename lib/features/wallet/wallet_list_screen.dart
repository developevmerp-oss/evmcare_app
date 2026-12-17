import 'package:carousel_slider/carousel_slider.dart';
import 'package:flutter/material.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/app_preferences.dart';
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
  int _sliderIdx = 0;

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
          ? res
              .map((e) => Map<String, dynamic>.from(e as Map))
              .where((w) {
                final cid =
                    int.tryParse(w['country_id']?.toString() ?? '0') ?? 0;
                return cid == 1 || cid == 62 || cid == 63;
              })
              .toList()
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
      body: Stack(
        children: [
          const EvmPlusRedWatermark(),
          Column(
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
                          onPageChanged: (i, _) =>
                              setState(() => _sliderIdx = i),
                        ),
                        items: const [
                          'assets/images/wallet_slider_1.png',
                          'assets/images/wallet_slider_2.png',
                          'assets/images/wallet_slider_3.png',
                        ].map((asset) {
                          return ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Image.asset(
                              asset,
                              width: double.infinity,
                              fit: BoxFit.contain,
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
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(
                          3,
                          (i) => Container(
                            width: 8,
                            height: 8,
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _sliderIdx == i
                                  ? AppColors.darkBlue
                                  : AppColors.greyBorder,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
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
                          final id =
                              int.tryParse(w['id']?.toString() ?? '0') ?? 0;
                          final pid = int.tryParse(
                                  w['patient_id']?.toString() ?? '0') ??
                              0;
                          final cid = int.tryParse(
                                  w['country_id']?.toString() ?? '1') ??
                              1;
                          final curr = cid == 1 ? s.get('lblETB') : 'USD';
                          return EvmCard(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 14),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${w['country'] ?? ''} ${s.get('lblWallet')}',
                                        style: const TextStyle(
                                          fontFamily: 'Montserrat',
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                          color: AppColors.primary,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '$curr ${w['amount'] ?? '0'}',
                                        style: const TextStyle(
                                          fontFamily: 'Montserrat',
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.lblBlue,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.transparent,
                                    shadowColor: Colors.transparent,
                                    padding: EdgeInsets.zero,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                  onPressed: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            WalletTransactionsScreen(
                                          walletId: id,
                                          patientId: pid,
                                        ),
                                      ),
                                    );
                                  },
                                  child: Ink(
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        colors: [
                                          Color(0xFF064E89),
                                          Color(0xFF2196BD)
                                        ],
                                      ),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 10),
                                    child: Text(
                                      s.get('lblViewTransactions').toUpperCase(),
                                      style: const TextStyle(
                                        fontFamily: 'Montserrat',
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                    ],
                  ),
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
                  child: EvmGradientButton(
                    text: s.get('lblAddWalletAmount'),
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
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
