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
  bool _fromSearchProfessionals = false;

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
    _status = (b['status']?.toString() ?? '').trim().toLowerCase();
    _selectedBookingType =
        int.tryParse(b['selected_booking_type']?.toString() ?? '0') ?? 0;
    _type = int.tryParse(b['type']?.toString() ?? '0') ?? 0;
    _isInstantConsultation =
        int.tryParse(b['is_instant_consultation']?.toString() ?? '0') ?? 0;
    _isFamilyBooking =
        int.tryParse(b['is_family_booking']?.toString() ?? '0') ?? 0;
    _isComeFromSlotListPage = b['isComeFromSlotListPage'] == true;
    _fromSearchProfessionals = b['from_search_professionals'] == true;

    const AssetImage('assets/images/gif_right.gif').evict();
    const AssetImage('assets/images/gif_cancel.gif').evict();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initDisplay());
  }

  Future<void> _initDisplay() async {
    final s = AppStrings.of(context);
    final b = widget.bookingBundle;

    final providerName = b['provider_name']?.toString() ?? '';
    final appointmentDate = b['appointment_date']?.toString() ?? '';

    void applyFallbackDetails() {
      if (_selectedBookingType == 1) {
        _appointmentTypeText = s.get('lblVideoConsultation');
      } else if (_selectedBookingType == 2) {
        _appointmentTypeText = s.get('lblInPersonAppointment');
      } else {
        _appointmentTypeText = '-';
      }

      if (_type < 4 && _isInstantConsultation == 0) {
        if (providerName.isNotEmpty) {
          _doctorText = '${s.get('lblHealthcareProvider')}: $providerName';
        }
        if (appointmentDate.isNotEmpty) {
          _dateLabel = '${s.get('lblAppointment')}: ';
          _appointmentDateText = appointmentDate;
        }
      } else if (_type == 4 && _isInstantConsultation == 0) {
        if (providerName.isNotEmpty) {
          _doctorText = '${s.get('lblLabCenter')}: $providerName';
        }
        _showAppointmentType = false;
        if (appointmentDate.isNotEmpty) {
          _dateLabel = '${s.get('lblAppointment')}: ';
          _appointmentDateText = appointmentDate;
        }
      } else if (_type == 5 && _isInstantConsultation == 0) {
        if (providerName.isNotEmpty) {
          _doctorText = '${s.get('lblImagingCenter')}: $providerName';
        }
        _showAppointmentType = false;
        if (appointmentDate.isNotEmpty) {
          _dateLabel = '${s.get('lblAppointment')}: ';
          _appointmentDateText = appointmentDate;
        }
      } else if (_type < 4 && _isInstantConsultation == 1) {
        _doctorText = s.get('lblInstantAwaitingAllocation');
        if (appointmentDate.isNotEmpty) {
          _dateLabel = '${s.get('lblAppointment')}: ';
          _appointmentDateText = appointmentDate;
        }
      } else if (_type == 6) {
        _showAppointmentType = false;
        if (providerName.isNotEmpty) {
          _doctorText = '${s.get('lblHealthcarePlan')}: $providerName';
        }
        if (_status == 'success') {
          _dateLabel = '${s.get('lblValidTill')}: ';
          _appointmentDateText = appointmentDate;
        } else {
          _showDateLabel = false;
        }
      } else if (_type == 7) {
        if (providerName.isNotEmpty) {
          _doctorText = '${s.get('lblWallet')}: $providerName';
        }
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
    }

    if (_isAmount0) {
      setState(() {
        _bookingStatusTitle = s.get('lblPaymentSuccessful');
        applyFallbackDetails();
      });

      if (b['callUpdate'] == true) {
        await _callUpdateTransactionStatus();
      }
    } else {
      setState(() {
        _bookingStatusTitle = _status == 'success'
            ? s.get('lblPaymentSuccessful')
            : s.get('lblPaymentFailed');
        applyFallbackDetails();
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
        final apiBookingType = int.tryParse(
                (obj['video_or_in_person'] ?? obj['type'] ?? '')
                    .toString()) ??
            _selectedBookingType;

        setState(() {
          if (apiBookingType == 1) {
            _appointmentTypeText = s.get('lblVideoConsultation');
          } else if (apiBookingType == 2) {
            _appointmentTypeText = s.get('lblInPersonAppointment');
          }
          if (_type == 1 && isInstant == 0) {
            if (providerName.isNotEmpty) {
              _doctorText =
                  '${s.get('lblHealthcareProvider')}: Dr. $providerName';
            }
            if (eatFormatted.isNotEmpty) {
              _dateLabel = '${s.get('lblAppointment')}: ';
              _appointmentDateText = eatFormatted;
            }
          } else if (_type == 2 && isInstant == 0) {
            if (providerName.isNotEmpty) {
              _doctorText =
                  '${s.get('lblHealthcareProvider')}: P.A. $providerName';
            }
            if (eatFormatted.isNotEmpty) {
              _dateLabel = '${s.get('lblAppointment')}: ';
              _appointmentDateText = eatFormatted;
            }
          } else if (_type == 3 && isInstant == 0) {
            if (providerName.isNotEmpty) {
              _doctorText =
                  '${s.get('lblHealthcareProvider')}: N.P. $providerName';
            }
            if (eatFormatted.isNotEmpty) {
              _dateLabel = '${s.get('lblAppointment')}: ';
              _appointmentDateText = eatFormatted;
            }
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
      if (mounted && _doctorText.isEmpty && _appointmentDateText.isEmpty) {
        setState(() => _showMainCard = false);
      }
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
        if (_fromSearchProfessionals) {
          widget.onNavigateDestination('ProfessionalList');
        } else if (_type == 1) {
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
        body: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF064E89), Color(0xFF2196BD)],
              begin: Alignment.bottomLeft,
              end: Alignment.topRight,
            ),
          ),
          child: SafeArea(
            child: _loading
                ? const Center(
                    child: CircularLoader(),
                  )
                : Center(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(
                        24,
                        20,
                        24,
                        MediaQuery.paddingOf(context).bottom + 20,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          if (_showMainCard) ...[
                            Builder(
                              builder: (ctx) {
                                final gifSize =
                                    MediaQuery.sizeOf(ctx).width < 360
                                        ? 84.0
                                        : 100.0;
                                return Image.asset(
                                  isSuccess
                                      ? 'assets/images/gif_right.gif'
                                      : 'assets/images/gif_cancel.gif',
                                  key: ValueKey(
                                    'status-gif-${isSuccess ? 'ok' : 'fail'}',
                                  ),
                                  width: gifSize,
                                  height: gifSize,
                                  fit: BoxFit.contain,
                                  gaplessPlayback: true,
                                  errorBuilder: (_, __, ___) => Icon(
                                    isSuccess
                                        ? Icons.check_circle
                                        : Icons.cancel,
                                    size: gifSize * 0.96,
                                    color: Colors.white,
                                  ),
                                );
                              },
                            ),
                            const SizedBox(height: 14),
                            Text(
                              _bookingStatusTitle,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize:
                                    MediaQuery.sizeOf(context).width < 360
                                        ? 20
                                        : 24,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            SizedBox(
                              height: MediaQuery.sizeOf(context).width < 360
                                  ? 32
                                  : 46,
                            ),
                            if (_doctorText.isNotEmpty)
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  _doctorText,
                                  style: TextStyle(
                                    fontFamily: 'Montserrat',
                                    fontSize:
                                        MediaQuery.sizeOf(context).width < 360
                                            ? 15
                                            : 17,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            if (_showDateLabel &&
                                _appointmentDateText.isNotEmpty) ...[
                              const SizedBox(height: 16),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: RichText(
                                  text: TextSpan(
                                    children: [
                                      TextSpan(
                                        text: _dateLabel,
                                        style: TextStyle(
                                          fontFamily: 'Montserrat',
                                          fontSize:
                                              MediaQuery.sizeOf(context).width <
                                                      360
                                                  ? 15
                                                  : 17,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                        ),
                                      ),
                                      TextSpan(
                                        text: _appointmentDateText,
                                        style: TextStyle(
                                          fontFamily: 'Montserrat',
                                          fontSize:
                                              MediaQuery.sizeOf(context).width <
                                                      360
                                                  ? 15
                                                  : 17,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                            if (_showAppointmentType &&
                                _appointmentTypeText.isNotEmpty) ...[
                              const SizedBox(height: 16),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: RichText(
                                  text: TextSpan(
                                    children: [
                                      TextSpan(
                                        text: '${s.get('lblAppointmentType')}: ',
                                        style: TextStyle(
                                          fontFamily: 'Montserrat',
                                          fontSize:
                                              MediaQuery.sizeOf(context).width <
                                                      360
                                                  ? 15
                                                  : 17,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                        ),
                                      ),
                                      TextSpan(
                                        text: _appointmentTypeText,
                                        style: TextStyle(
                                          fontFamily: 'Montserrat',
                                          fontSize:
                                              MediaQuery.sizeOf(context).width <
                                                      360
                                                  ? 15
                                                  : 17,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ],
                          const SizedBox(height: 36),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: AppColors.primary,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 36, vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: _onClosePressed,
                            child: Text(
                              s.get('lblClose'),
                              style: const TextStyle(
                                fontFamily: 'Montserrat',
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
