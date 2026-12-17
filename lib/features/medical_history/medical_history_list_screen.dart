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
      backgroundColor: AppColors.background,
      body: Column(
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

                            return Card(
                              color: Colors.white,
                              margin: const EdgeInsets.only(bottom: 10),
                              child: ListTile(
                                title: Text(
                                  item['title']?.toString() ?? '',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.primary),
                                ),
                                subtitle: Text(item['note']?.toString() ?? ''),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (hasFile)
                                      IconButton(
                                        icon: const Icon(Icons.attachment,
                                            color: AppColors.lightBlue),
                                        onPressed: () =>
                                            _downloadAttachment(fileName),
                                      ),
                                    IconButton(
                                      icon: const Icon(Icons.edit,
                                          color: AppColors.darkBlue),
                                      onPressed: () async {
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
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () async {
                final added = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                    builder: (_) => const MedicalHistoryAddScreen(),
                  ),
                );
                if (added == true) _loadHistory();
              },
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF064E89), Color(0xFF2196BD)],
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Text(
                  s.get('lblAddMedicalHistory'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
