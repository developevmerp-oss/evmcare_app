import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/widgets/circular_loader.dart';
import '../../core/widgets/common_widgets.dart';
import 'medical_history_add_screen.dart';

/// Exact port of Android `Fragment_Medical_History.java`.
class MedicalHistoryListScreen extends StatefulWidget {
  final VoidCallback onMenuPressed;
  const MedicalHistoryListScreen({super.key, required this.onMenuPressed});

  @override
  State<MedicalHistoryListScreen> createState() =>
      _MedicalHistoryListScreenState();
}

class _MedicalHistoryListScreenState extends State<MedicalHistoryListScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    setState(() => _loading = true);
    try {
      final res = await ApiClient.instance
          .post(ApiEndpoints.getMedicalHistory, body: {});
      if (!mounted) return;
      final list = res is List
          ? res.map((e) => Map<String, dynamic>.from(e as Map)).toList()
          : <Map<String, dynamic>>[];
      setState(() {
        _items = list;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _downloadAttachment(String fileName) async {
    final s = AppStrings.of(context);
    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      final file = await ApiClient.instance.downloadAndDetectFile(
        ApiEndpoints.getPatientProfile,
        queryParams: {'docType': fileName},
        baseFileName: '${fileName}_Medical_history',
      );
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, s.get('lblFileDownloadedSuccessfully'));
      await OpenFilex.open(file.path);
    } catch (_) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, s.get('lblDownloadFailed'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Scaffold(
      backgroundColor: AppColors.white,
      body: Stack(
        children: [
          const EvmPlusRedWatermark(),
          Column(
            children: [
              EvmAppHeader(
                title: s.get('lblMedicalHistoryListTitle'),
                onMenu: widget.onMenuPressed,
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _loadHistory,
                  child: _loading
                      ? const EvmShimmerList(count: 6, height: 90)
                      : _items.isEmpty
                          ? ListView(
                              children: [
                                const SizedBox(height: 100),
                                Center(child: Text(s.get('lblRecordNotFound'))),
                              ],
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.all(12),
                              itemCount: _items.length,
                              itemBuilder: (_, i) {
                                final item = _items[i];
                                final fileName =
                                    item['file_name']?.toString() ?? 'null';
                                final hasFile =
                                    fileName != 'null' && fileName.isNotEmpty;

                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      Expanded(
                                        child: EvmCard(
                                          borderRadius: 15,
                                          padding: const EdgeInsets.all(14),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Expanded(
                                                    child: Text(
                                                      (item['title']
                                                                  ?.toString() ??
                                                              '')
                                                          .toUpperCase(),
                                                      style: const TextStyle(
                                                        fontFamily:
                                                            'Montserrat',
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        fontSize: 14,
                                                        color: AppColors.blue,
                                                      ),
                                                    ),
                                                  ),
                                                  if (hasFile)
                                                    InkWell(
                                                      onTap: () =>
                                                          _downloadAttachment(
                                                              fileName),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              8),
                                                      child: Padding(
                                                        padding: EdgeInsets.all(
                                                          MediaQuery.sizeOf(
                                                                          context)
                                                                      .width <
                                                                  360
                                                              ? 5
                                                              : 6,
                                                        ),
                                                        child: Icon(
                                                          Icons
                                                              .download_outlined,
                                                          size: MediaQuery.sizeOf(
                                                                          context)
                                                                      .width <
                                                                  360
                                                              ? 24
                                                              : 26,
                                                          color:
                                                              AppColors.blue,
                                                        ),
                                                      ),
                                                    ),
                                                ],
                                              ),
                                              if ((item['note']?.toString() ??
                                                      '')
                                                  .isNotEmpty) ...[
                                                const SizedBox(height: 5),
                                                Text(
                                                  item['note']?.toString() ??
                                                      '',
                                                  style: const TextStyle(
                                                    fontFamily: 'Montserrat',
                                                    fontSize: 12.5,
                                                    fontWeight: FontWeight.w600,
                                                    color: AppColors.lblBlue,
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      InkWell(
                                        onTap: () async {
                                          final updated =
                                              await Navigator.of(context)
                                                  .push<bool>(
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  MedicalHistoryAddScreen(
                                                editItem: item,
                                              ),
                                            ),
                                          );
                                          if (updated == true) _loadHistory();
                                        },
                                        child: Padding(
                                          padding: const EdgeInsets.all(6),
                                          child: Image.asset(
                                            'assets/images/update.png',
                                            width: 24,
                                            height: 24,
                                            errorBuilder: (_, __, ___) =>
                                                const Icon(
                                              Icons.edit,
                                              color: AppColors.blue,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: EvmGradientButton(
                    text: s.get('lblAddMedicalHistory'),
                    onPressed: () async {
                      final added = await Navigator.of(context).push<bool>(
                        MaterialPageRoute(
                          builder: (_) => const MedicalHistoryAddScreen(),
                        ),
                      );
                      if (added == true) _loadHistory();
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
