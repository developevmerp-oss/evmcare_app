import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/storage/app_preferences.dart';
import '../../core/widgets/circular_loader.dart';
import '../../core/widgets/common_widgets.dart';

/// Exact port of Android `Fragment_Medical_History_Add.java`.
class MedicalHistoryAddScreen extends StatefulWidget {
  final Map<String, dynamic>? editItem;
  const MedicalHistoryAddScreen({super.key, this.editItem});

  @override
  State<MedicalHistoryAddScreen> createState() =>
      _MedicalHistoryAddScreenState();
}

class _MedicalHistoryAddScreenState extends State<MedicalHistoryAddScreen> {
  final _conditionCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  List<Map<String, dynamic>> _categories = [];
  int _selectedCategoryId = 0;
  File? _pickedFile;
  String? _fileName;

  @override
  void initState() {
    super.initState();
    if (widget.editItem != null) {
      _conditionCtrl.text = widget.editItem!['title']?.toString() ?? '';
      _descCtrl.text = widget.editItem!['note']?.toString() ?? '';
      _selectedCategoryId = int.tryParse(
              widget.editItem!['medical_category_id']?.toString() ?? '0') ??
          0;
    }
    _loadCategories();
  }

  @override
  void dispose() {
    _conditionCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadCategories() async {
    try {
      final res = await ApiClient.instance.get(ApiEndpoints.getMedicalCategory);
      if (!mounted) return;
      if (res is List) {
        setState(() {
          _categories =
              res.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        });
      }
    } catch (_) {}
  }

  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles();
    if (result != null && result.files.single.path != null && mounted) {
      setState(() {
        _pickedFile = File(result.files.single.path!);
        _fileName = result.files.single.name;
      });
    }
  }

  Future<void> _save() async {
    final s = AppStrings.of(context);
    if (_selectedCategoryId == 0) {
      showToast(context, s.get('lblPleaseSelectMedicalCategory'));
      return;
    }
    if (_conditionCtrl.text.trim().isEmpty) {
      showToast(context, s.get('lblEnterMedicalCondition'));
      return;
    }
    if (_descCtrl.text.trim().isEmpty) {
      showToast(context, s.get('lblPleaseEnterDescription'));
      return;
    }

    LoadingDialog.show(context, s.get('lblPleaseWait'));
    try {
      final body = <String, dynamic>{
        if (widget.editItem != null) 'id': widget.editItem!['id'],
        'title': _conditionCtrl.text.trim(),
        'note': _descCtrl.text.trim(),
        'medical_category_id': _selectedCategoryId,
        'patient_id': AppPreferences.instance.id,
        'status': 1,
        if (_fileName != null) 'file_name': _fileName,
      };
      final res = await ApiClient.instance.post(
        ApiEndpoints.saveMedicalHistoryWithoutAccess,
        body: body,
      );

      final savedId =
          (res is Map ? int.tryParse(res['id']?.toString() ?? '0') : null) ?? 0;

      if (_pickedFile != null && savedId != 0) {
        await ApiClient.instance.uploadFile(
          ApiEndpoints.uploadPatientProfile,
          file: _pickedFile!,
          docType: 'MedicalRecord$savedId',
        );
      }
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, s.get('lblMedicalHistorySavedSuccessfully'));
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      LoadingDialog.hide(context);
      showToast(context, e.jsonBody?['msg']?.toString() ?? e.message);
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
            title: widget.editItem != null
                ? s.get('lblUpdateMedicalHistory')
                : s.get('lblAddMedicalHistory'),
            onBack: () => Navigator.of(context).pop(false),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Card(
                color: Colors.white,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      RequiredLabel(s.get('lblMedicalCategory')),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<int>(
                        value: _categories.any((c) =>
                                int.tryParse(c['id']?.toString() ?? '0') ==
                                _selectedCategoryId)
                            ? _selectedCategoryId
                            : 0,
                        isExpanded: true,
                        items: [
                          DropdownMenuItem(
                              value: 0,
                              child: Text(s.get('lblPleaseSelectMedicalCategory'))),
                          ..._categories.map((c) => DropdownMenuItem(
                                value:
                                    int.tryParse(c['id']?.toString() ?? '0') ??
                                        0,
                                child: Text(c['name']?.toString() ?? ''),
                              )),
                        ],
                        onChanged: (v) =>
                            setState(() => _selectedCategoryId = v ?? 0),
                      ),
                      const SizedBox(height: 14),
                      RequiredLabel(s.get('lblMedicalCondition')),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _conditionCtrl,
                        decoration: InputDecoration(
                          hintText: s.get('lblEnterTitle'),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                      const SizedBox(height: 14),
                      RequiredLabel(s.get('lblMedicalDescription')),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _descCtrl,
                        maxLines: 3,
                        decoration: InputDecoration(
                          hintText: s.get('lblEnterDescription'),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                      const SizedBox(height: 14),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.upload_file),
                        label: Text(_fileName ?? s.get('lblUploadFile')),
                        onPressed: _pickFile,
                      ),
                      const SizedBox(height: 20),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.darkBlue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        onPressed: _save,
                        child: Text(s.get('lblSaveMedicalHistory')),
                      ),
                    ],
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
