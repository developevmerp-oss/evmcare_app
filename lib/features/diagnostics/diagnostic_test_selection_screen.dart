import 'package:flutter/material.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/app_preferences.dart';
import '../../core/widgets/common_widgets.dart';
import 'diagnostic_center_list_screen.dart';

/// Exact port of `Fragment_Laboratory_Filtered_List` and `Fragment_Imagine_Filtered_List`.
class DiagnosticTestSelectionScreen extends StatefulWidget {
  final bool isImaging;
  final List<int>? initialKeys;
  final List<String>? initialValues;
  final VoidCallback onMenuPressed;
  final void Function(String destination, {Map<String, dynamic>? args})
      onNavigateDestination;

  const DiagnosticTestSelectionScreen({
    super.key,
    required this.isImaging,
    this.initialKeys,
    this.initialValues,
    required this.onMenuPressed,
    required this.onNavigateDestination,
  });

  @override
  State<DiagnosticTestSelectionScreen> createState() =>
      _DiagnosticTestSelectionScreenState();
}

class _DiagnosticTestSelectionScreenState
    extends State<DiagnosticTestSelectionScreen> {
  final _searchCtrl = TextEditingController();
  final Map<int, String> _selectedItems = {};
  List<Map<String, dynamic>> _allTests = [];
  bool _loading = true;

  String get _prefix => widget.isImaging ? 'imaging' : 'laboratory';

  @override
  void initState() {
    super.initState();
    if (widget.initialKeys != null && widget.initialValues != null) {
      for (var i = 0; i < widget.initialKeys!.length; i++) {
        if (i < widget.initialValues!.length) {
          _selectedItems[widget.initialKeys![i]] = widget.initialValues![i];
        }
      }
    }
    _loadTests();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadTests() async {
    setState(() => _loading = true);
    final prefs = AppPreferences.instance;
    final cityId = prefs.getInt('${_prefix}_filter_selected_city_id', 0);
    final regionId = prefs.getInt('${_prefix}_filter_selected_region_id', 0);

    try {
      final res = await ApiClient.instance.post(
        widget.isImaging
            ? ApiEndpoints.imagingTestCategoriesFilteredList
            : ApiEndpoints.labTestCategoriesFilteredList,
        body: {
          'city_id': cityId,
          'region_id': regionId,
          if (widget.isImaging) ...{'status': 1, 'approved': 1},
        },
      );
      if (!mounted) return;
      final list = res is List
          ? res.map((e) => Map<String, dynamic>.from(e as Map)).toList()
          : <Map<String, dynamic>>[];
      setState(() {
        _allTests = list;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _apply() {
    final s = AppStrings.of(context);
    if (_selectedItems.isEmpty) {
      showToast(
        context,
        widget.isImaging
            ? s.get('lblPleaseSelectAtLeastOneImageScan')
            : s.get('lblSelectAtLeastOneTestCategory'),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DiagnosticCenterListScreen(
          isImaging: widget.isImaging,
          selectedKeys: _selectedItems.keys.toList(),
          selectedValues: _selectedItems.values.toList(),
          onMenuPressed: widget.onMenuPressed,
          onNavigateDestination: widget.onNavigateDestination,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final q = _searchCtrl.text.trim().toLowerCase();
    final filtered = q.isEmpty
        ? _allTests
        : _allTests
            .where((t) =>
                (t['name']?.toString() ?? '').toLowerCase().contains(q))
            .toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          EvmAppHeader(
            title: widget.isImaging
                ? s.get('lblImagineCenterListTitle')
                : s.get('lblLaboratoryListTitle'),
            onMenu: widget.onMenuPressed,
            onBack: () => Navigator.of(context).pop(),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: s.get('lblSearch'),
                prefixIcon: const Icon(Icons.search),
                isDense: true,
                fillColor: Colors.white,
                filled: true,
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _loadTests,
              child: _loading
                  ? const EvmShimmerList(count: 6, height: 80)
                  : filtered.isEmpty
                      ? ListView(
                          children: [
                            const SizedBox(height: 100),
                            Center(child: Text(s.get('lblRecordNotFound'))),
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          itemCount: filtered.length,
                          itemBuilder: (_, i) {
                            final t = filtered[i];
                            final id =
                                int.tryParse(t['id']?.toString() ?? '0') ?? 0;
                            final name = t['name']?.toString() ?? '';
                            final desc = t['description']?.toString() ?? '';
                            final checked = _selectedItems.containsKey(id);

                            return Card(
                              color: Colors.white,
                              child: CheckboxListTile(
                                value: checked,
                                activeColor: AppColors.darkBlue,
                                title: Text(
                                  name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600),
                                ),
                                subtitle: desc.isNotEmpty && desc != 'null'
                                    ? Text(desc,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis)
                                    : null,
                                onChanged: (v) {
                                  setState(() {
                                    if (v == true) {
                                      _selectedItems[id] = name;
                                    } else {
                                      _selectedItems.remove(id);
                                    }
                                  });
                                },
                              ),
                            );
                          },
                        ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.darkBlue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: _apply,
                child: Text(s.get('lblApplyFilter')),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
