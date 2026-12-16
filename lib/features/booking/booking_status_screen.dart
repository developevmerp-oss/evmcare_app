import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/constants/api_endpoints.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/network/api_client.dart';
import '../../core/utils/date_time_utils.dart';
import '../../core/widgets/circular_loader.dart';

/// Exact port of Android `Activity_Booking_Status.java`.
class BookingStatusScreen extends StatefulWidget {
  final Map<String, dynamic> bookingBundle;
  final void Function(String destination, {Map<String, dynamic>? args}) onNavigateDestination;

  const BookingStatusScreen({
    super.key,
    required this.bookingBundle,
    required this.onNavigateDestination,
  });

  @override
  State<BookingStatusScreen> createState() => _BookingStatusScreenState();
}

class _BookingStatusScreenState extends State<BookingStatusScreen> {
  late bool _isAmount0;
  late String _orderId;
  late String _status;
  late int _selectedBookingType;
  late int _type;
  late int _isInstantConsultation;
  late int _isFamilyBooking;
  bool _isComeFromSlotListPage = false;

  String _bookingStatusTitle = '';
  String _doctorText = '';
  String _dateLabel = '';
  String _appointmentDateText = '';
  String _appointmentTypeText = '-';
  bool _showAppointmentType = true;
  bool _showDateLabel = true;
  bool _showMainCard = true;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    final b = widget.bookingBundle;
    _isAmount0 = b['is_amount_0'] == true;
    _orderId = b['order_id']?.toString() ?? '';
    _status = b['status']?.toString() ?? '';
    _selectedBookingType =
        int.tryParse(b['selected_booking_type']?.toString() ?? '0') ?? 0;
    _type = int.tryParse(b['type']?.toString() ?? '0') ?? 0;
    _isInstantConsultation =
        int.tryParse(b['is_instant_consultation']?.toString() ?? '0') ?? 0;
    _isFamilyBooking =
        int.tryParse(b['is_family_booking']?.toString() ?? '0') ?? 0;
    _isComeFromSlotListPage = b['isComeFromSlotListPage'] == true;

    WidgetsBinding.instance.addPostFrameCallback((_) => _initDisplay());
  }

  Future<void> _initDisplay() async {
    final s = AppStrings.of(context);
    final b = widget.bookingBundle;

    if (_isAmount0) {
      final providerName = b['provider_name']?.toString() ?? '';
      final appointmentDate = b['appointment_date']?.toString() ?? '';

      setState(() {
        _bookingStatusTitle = s.get('lblPaymentSuccessful');
        if (_selectedBookingType == 1) {
          _appointmentTypeText = s.get('lblVideoConsultation');
        } else if (_selectedBookingType == 2) {
          _appointmentTypeText = s.get('lblInPersonAppointment');
        } else {
          _appointmentTypeText = '-';
        }

        if (_type < 4 && _isInstantConsultation == 0) {
          _doctorText = '${s.get('lblHealthcareProvider')}: $providerName';
          _dateLabel = '${s.get('lblAppointment')}: ';
          _appointmentDateText = appointmentDate;
        } else if (_type == 4 && _isInstantConsultation == 0) {
          _doctorText = '${s.get('lblLabCenter')}: $providerName';
          _showAppointmentType = false;
          _dateLabel = '${s.get('lblAppointment')}: ';
          _appointmentDateText = appointmentDate;
        } else if (_type == 5 && _isInstantConsultation == 0) {
          _doctorText = '${s.get('lblImagingCenter')}: $providerName';
          _showAppointmentType = false;
          _dateLabel = '${s.get('lblAppointment')}: ';
          _appointmentDateText = appointmentDate;
        } else if (_type < 4 && _isInstantConsultation == 1) {
          _doctorText = s.get('lblInstantAwaitingAllocation');
          _dateLabel = '${s.get('lblAppointment')}: ';
          _appointmentDateText = appointmentDate;
        } else if (_type == 6) {
          _showAppointmentType = false;
          _doctorText = '${s.get('lblHealthcarePlan')}: $providerName';
          if (_status == 'success') {
            _dateLabel = '${s.get('lblValidTill')}: ';
            _appointmentDateText = appointmentDate;
          } else {
            _showDateLabel = false;
          }
        } else if (_type == 7) {
          _doctorText = '${s.get('lblWallet')}: $providerName';
          if (_status == 'success') {
            _appointmentDateText = appointmentDate;
          } else {
            _showDateLabel = false;
          }
        } else if (_type == 8) {
          _showAppointmentType = false;
          if (_status == 'success') {
            if (_isComeFromSlotListPage) {
              _doctorText =
                  '${s.get('lblHomecareFreeConsultation')}: $providerName';
              _dateLabel = '${s.get('lblSlotDateTime')}: ';
              _appointmentDateText = b['slot_datetimeBoth']?.toString() ?? '';
              _bookingStatusTitle = s.get('lblBookingSuccessful');
            } else {
              _doctorText = '${s.get('lblHomecarePackage')}: $providerName';
              _dateLabel = '${s.get('lblStartDate')}: ';
              _appointmentDateText = appointmentDate;
            }
          } else {
            _showDateLabel = false;
          }
        }
      });

      if (b['callUpdate'] == true) {
        await _callUpdateTransactionStatus();
      }
    } else {
      setState(() {
        _bookingStatusTitle = _status == 'success'
            ? s.get('lblPaymentSuccessful')
            : s.get('lblPaymentFailed');
      });
      await _callUpdateTransactionStatus();
    }
  }

  Future<void> _callUpdateTransactionStatus() async {
    final s = AppStrings.of(context);
    setState(() => _loading = true);
    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.updatePaymentTransactionStatus,
        body: {'order_id': _orderId, 'status': _status},
      );
      if (!mounted) return;
      if (res is Map<String, dynamic> && res['obj'] is Map) {
        final obj = Map<String, dynamic>.from(res['obj'] as Map);
        final providerName = obj['provider_name']?.toString() ?? '';
        final slotDatetimeStr = obj['slot_datetime']?.toString() ?? '';
        final providerType =
            int.tryParse(obj['provider_type']?.toString() ?? '0') ?? 0;
        final isInstant =
            int.tryParse(obj['is_instant_consultation']?.toString() ?? '0') ?? 0;

        _type = providerType;
        _isInstantConsultation = isInstant;

        final eatFormatted = DateTimeUtils.utcToEatFormatted(slotDatetimeStr);

        setState(() {
          if (_type == 1 && isInstant == 0) {
            _doctorText = '${s.get('lblHealthcareProvider')}: Dr. $providerName';
            _dateLabel = '${s.get('lblAppointment')}: ';
            _appointmentDateText = eatFormatted;
          } else if (_type == 2 && isInstant == 0) {
            _doctorText =
                '${s.get('lblHealthcareProvider')}: P.A. $providerName';
            _dateLabel = '${s.get('lblAppointment')}: ';
            _appointmentDateText = eatFormatted;
          } else if (_type == 3 && isInstant == 0) {
            _doctorText =
                '${s.get('lblHealthcareProvider')}: N.P. $providerName';
            _dateLabel = '${s.get('lblAppointment')}: ';
            _appointmentDateText = eatFormatted;
          } else if (_type < 4 && isInstant == 1) {
            _doctorText = s.get('lblInstantAwaitingAllocation');
            _dateLabel = '${s.get('lblAppointment')}: ';
            _appointmentDateText = eatFormatted;
          } else if (_type == 4) {
            _doctorText = '${s.get('lblLabCenter')}: $providerName';
            _dateLabel = '${s.get('lblAppointment')}: ';
            _appointmentDateText = eatFormatted;
          } else if (_type == 5) {
            _doctorText = '${s.get('lblImagingCenter')}: $providerName';
            _dateLabel = '${s.get('lblAppointment')}: ';
            _appointmentDateText = eatFormatted;
          } else if (_type == 6) {
            _showAppointmentType = false;
            _doctorText = '${s.get('lblHealthcarePlan')}: $providerName';
            if (_status == 'success') {
              _dateLabel = '${s.get('lblValidTill')}: ';
              try {
                final d = DateFormat('MM/dd/yyyy hh:mm a', 'en_US')
                    .parse(eatFormatted)
                    .subtract(const Duration(days: 1));
                _appointmentDateText =
                    DateFormat('MM/dd/yyyy', 'en_US').format(d);
              } catch (_) {
                _appointmentDateText = eatFormatted;
              }
            } else {
              _showDateLabel = false;
            }
          } else if (_type == 7) {
            final amount =
                double.tryParse(obj['total_amount']?.toString() ?? '0') ?? 0;
            final currencyCode = obj['currency_code']?.toString() ?? '';
            _doctorText = '${s.get('lblWallet')}: $providerName';
            _dateLabel = _status == 'success'
                ? '${s.get('lblAmountCredited')}: '
                : '${s.get('lblAmountNotCredited')}: ';
            _appointmentDateText = '$currencyCode $amount ';
          } else if (_type == 8) {
            _showAppointmentType = false;
            if (_status == 'success') {
              if (_isComeFromSlotListPage) {
                _doctorText =
                    '${s.get('lblHomecareFreeConsultation')}: $providerName';
                _dateLabel = '${s.get('lblSlotDateTime')}: ';
                _appointmentDateText =
                    widget.bookingBundle['slot_datetimeBoth']?.toString() ?? '';
                _bookingStatusTitle = s.get('lblBookingSuccessful');
              } else {
                _doctorText = '${s.get('lblHomecarePackage')}: $providerName';
                _dateLabel = '${s.get('lblStartDate')}: ';
                _appointmentDateText = eatFormatted;
              }
            } else {
              _showDateLabel = false;
            }
          }
        });
      }
    } catch (_) {
      if (mounted) setState(() => _showMainCard = false);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _onClosePressed() {
    if (_type == 1 || _type == 2 || _type == 3) {
      if (_status == 'success') {
        widget.onNavigateDestination(
          'ProfessionalAppointmentList',
          args: {'show_family_bookings': '$_isFamilyBooking'},
        );
      } else if (_isInstantConsultation == 0) {
        if (_type == 1) {
          widget.onNavigateDestination('DoctorList');
        } else if (_type == 2) {
          widget.onNavigateDestination('PhysicianList');
        } else {
          widget.onNavigateDestination('NursingList');
        }
      } else {
        widget.onNavigateDestination('InstantConsultation');
      }
    } else if (_type == 4 || _type == 5) {
      if (_status == 'success') {
        widget.onNavigateDestination('InstituteAppointmentList');
      } else if (_type == 4) {
        widget.onNavigateDestination('LaboratoryList');
      } else {
        widget.onNavigateDestination('ImagingList');
      }
    } else if (_type == 6) {
      widget.onNavigateDestination(
        _status == 'success'
            ? 'MembershipPlanPurchasedList'
            : 'MembershipPlanList',
      );
    } else if (_type == 7) {
      widget.onNavigateDestination('EVMWalletList');
    } else if (_type == 8) {
      widget.onNavigateDestination(
        _isComeFromSlotListPage
            ? 'ProfessionalAppointmentList'
            : 'PackageBookingHomeCareList',
      );
    } else {
      widget.onNavigateDestination('ProfessionalAppointmentList');
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final isSuccess = _status == 'success';

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: _loading
              ? const Center(child: CircularLoader())
              : Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_showMainCard)
                          Card(
                            color: Colors.white,
                            elevation: 4,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Image.asset(
                                    isSuccess
                                        ? 'assets/images/gif_right.gif'
                                        : 'assets/images/gif_cancel.gif',
                                    width: 110,
                                    height: 110,
                                    errorBuilder: (_, __, ___) => Icon(
                                      isSuccess
                                          ? Icons.check_circle
                                          : Icons.cancel,
                                      size: 88,
                                      color: isSuccess
                                          ? AppColors.green
                                          : AppColors.red,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    _bookingStatusTitle,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontFamily: 'Montserrat',
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: isSuccess
                                          ? AppColors.green
                                          : AppColors.red,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  if (_doctorText.isNotEmpty)
                                    Text(
                                      _doctorText,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontFamily: 'Montserrat',
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  if (_showAppointmentType) ...[
                                    const SizedBox(height: 8),
                                    Text(
                                      _appointmentTypeText,
                                      style: const TextStyle(
                                        fontFamily: 'Montserrat',
                                        fontSize: 13,
                                        color: AppColors.darkBlue,
                                      ),
                                    ),
                                  ],
                                  if (_showDateLabel &&
                                      _appointmentDateText.isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    Text(
                                      '$_dateLabel$_appointmentDateText',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontFamily: 'Montserrat',
                                        fontSize: 13,
                                        color: AppColors.greyDark,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 8),
                                  Text(
                                    _status.toUpperCase(),
                                    style: TextStyle(
                                      fontFamily: 'Montserrat',
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: isSuccess
                                          ? AppColors.green
                                          : AppColors.red,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        const SizedBox(height: 24),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.darkBlue,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: _onClosePressed,
                            child: Text(
                              s.get('lblClose'),
                              style: const TextStyle(
                                fontFamily: 'Montserrat',
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}
