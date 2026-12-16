import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/widgets/common_widgets.dart';

/// Exact port of Android `Fragment_Appointment_filter.java`.
class AppointmentFilterScreen extends StatefulWidget {
  final bool isProfessional;
  final Map<String, dynamic>? existingFilter;

  const AppointmentFilterScreen({
    super.key,
    required this.isProfessional,
    this.existingFilter,
  });

  @override
  State<AppointmentFilterScreen> createState() =>
      _AppointmentFilterScreenState();
}

class _AppointmentFilterScreenState extends State<AppointmentFilterScreen> {
  final _nameCtrl = TextEditingController();
  String _fromDate = 'From Date';
  String _toDate = 'To Date';
  String _selectedStatus = 'schedule';
  final Set<String> _selectedTypes = {};

  @override
  void initState() {
    super.initState();
    final f = widget.existingFilter;
    if (f != null) {
      _nameCtrl.text = f['NameOfAll']?.toString() ?? '';
      if ((f['filter_slot_date_start']?.toString() ?? '').isNotEmpty) {
        _fromDate = f['filter_slot_date_start'].toString();
      }
      if ((f['filter_slot_date_end']?.toString() ?? '').isNotEmpty) {
        _toDate = f['filter_slot_date_end'].toString();
      }
      final sel = (f['selected_appointments']?.toString() ?? '').split(',');
      for (final s in sel) {
        if (s.trim().isNotEmpty) _selectedTypes.add(s.trim());
      }
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool isFrom}) async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 3),
    );
    if (d != null && mounted) {
      final formatted = DateFormat('MM/dd/yyyy').format(d);
      setState(() {
        if (isFrom) {
          _fromDate = formatted;
        } else {
          _toDate = formatted;
        }
      });
    }
  }

  void _apply() {
    final s = AppStrings.of(context);
    final name = _nameCtrl.text.trim();
    if (name.isEmpty && _toDate == 'To Date' && _fromDate == 'From Date') {
      showToast(context, s.get('lblPleaseEnterAtLeastOneField'));
      return;
    }
    Navigator.of(context).pop(<String, dynamic>{
      'NameOfAll': name,
      'filter_slot_date_start': _fromDate == 'From Date' ? '' : _fromDate,
      'filter_slot_date_end': _toDate == 'To Date' ? '' : _toDate,
      'selected_appointments': _selectedTypes.join(','),
      'isProfessionalAppointment': widget.isProfessional,
      'isInstituteAppointment': !widget.isProfessional,
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          EvmAppHeader(
            title: s.get('lblFilters'),
            onBack: () => Navigator.of(context).pop(widget.existingFilter),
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
                      TextField(
                        controller: _nameCtrl,
                        decoration: InputDecoration(
                          labelText: s.get('lblSearchByName'),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        value: _selectedStatus,
                        decoration: InputDecoration(
                          labelText: s.get('lblStatus'),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                        items: const [
                          DropdownMenuItem(
                              value: 'schedule', child: Text('Schedule')),
                          DropdownMenuItem(
                              value: 'pending', child: Text('Pending')),
                          DropdownMenuItem(
                              value: 'completed', child: Text('Completed')),
                          DropdownMenuItem(
                              value: 'cancelled', child: Text('Cancelled')),
                        ],
                        onChanged: (v) =>
                            setState(() => _selectedStatus = v ?? 'schedule'),
                      ),
                      const SizedBox(height: 12),
                      ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                          side: const BorderSide(color: AppColors.grey),
                        ),
                        title: const Text('From Date'),
                        trailing: Text(_fromDate,
                            style:
                                const TextStyle(fontWeight: FontWeight.bold)),
                        onTap: () => _pickDate(isFrom: true),
                      ),
                      const SizedBox(height: 10),
                      ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                          side: const BorderSide(color: AppColors.grey),
                        ),
                        title: const Text('To Date'),
                        trailing: Text(_toDate,
                            style:
                                const TextStyle(fontWeight: FontWeight.bold)),
                        onTap: () => _pickDate(isFrom: false),
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () {
                                Navigator.of(context)
                                    .pop(<String, dynamic>{'_clear': true});
                              },
                              child: Text(s.get('lblClearFilter')),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.darkBlue,
                                foregroundColor: Colors.white,
                              ),
                              onPressed: _apply,
                              child: Text(s.get('lblApplyFilter')),
                            ),
                          ),
                        ],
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
