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
  final Set<String> _selectedTypes = {};
  bool _wasCleared = false;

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
      backgroundColor: AppColors.white,
      body: Stack(
        children: [
          const EvmPlusRedWatermark(),
          Column(
            children: [
              EvmAppHeader(
                title: s.get('lblFilters'),
                onBack: () => Navigator.of(context).pop(
                    _wasCleared ? <String, dynamic>{'_clear': true} : widget.existingFilter),
                rightText: s.get('lblClear'),
                onRightText: () {
                  setState(() {
                    _wasCleared = true;
                    _nameCtrl.clear();
                    _fromDate = 'From Date';
                    _toDate = 'To Date';
                    _selectedTypes.clear();
                  });
                },
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        s.get('lblAppointmentDate'),
                        style: const TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 13.5,
                          fontWeight: FontWeight.bold,
                          color: AppColors.red,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: () => _pickDate(isFrom: true),
                              borderRadius: BorderRadius.circular(11),
                              child: InputDecorator(
                                decoration: evmRoundedInputDecoration(
                                  hint: 'From Date',
                                  suffixIcon: const Icon(Icons.calendar_today,
                                      size: 16, color: AppColors.blue),
                                ),
                                child: Text(
                                  _fromDate,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: InkWell(
                              onTap: () => _pickDate(isFrom: false),
                              borderRadius: BorderRadius.circular(11),
                              child: InputDecorator(
                                decoration: evmRoundedInputDecoration(
                                  hint: 'To Date',
                                  suffixIcon: const Icon(Icons.calendar_today,
                                      size: 16, color: AppColors.blue),
                                ),
                                child: Text(
                                  _toDate,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _nameCtrl,
                        decoration: evmRoundedInputDecoration(
                          hint: s.get('lblSearchByName'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: EvmGradientButton(
                    text: s.get('lblApplyFilter').toUpperCase(),
                    onPressed: _apply,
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
