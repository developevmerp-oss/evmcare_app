import 'package:intl/intl.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

class DateTimeUtils {
  DateTimeUtils._();

  static bool _tzInitialized = false;

  static void ensureTimezones() {
    if (!_tzInitialized) {
      tz_data.initializeTimeZones();
      _tzInitialized = true;
    }
  }

  /// Current EAT (`Africa/Nairobi`) `TZDateTime` for calendar & time checks.
  static tz.TZDateTime currentEatNow() {
    ensureTimezones();
    return tz.TZDateTime.now(tz.getLocation('Africa/Nairobi'));
  }

  /// Current date in EAT (`Africa/Nairobi`) formatted as `M/d/yyyy`.
  static String currentEatDateMDY() {
    final nowEat = currentEatNow();
    return '${nowEat.month}/${nowEat.day}/${nowEat.year}';
  }

  /// Current 15-min slot index `(hour * 4) + (minute ~/ 15)`.
  static int currentSlotIndex() {
    final now = DateTime.now();
    return (now.hour * 4) + (now.minute ~/ 15);
  }

  /// Converts 15-min slot index (0..95) to 12-hour `hh:mm AM/PM` or `hh:mm a`.
  static String slotIndexTo12Hour(int slotIndex, {bool uppercaseAmPm = true}) {
    final hour24 = slotIndex ~/ 4;
    final minute = (slotIndex % 4) * 15;
    final isPm = hour24 >= 12;
    var hour12 = hour24 % 12;
    if (hour12 == 0) hour12 = 12;
    final amPm = isPm ? (uppercaseAmPm ? 'PM' : 'pm') : (uppercaseAmPm ? 'AM' : 'am');
    final hStr = hour12.toString().padLeft(2, '0');
    final mStr = minute.toString().padLeft(2, '0');
    return '$hStr:$mStr $amPm';
  }

  /// Parses `"MM/dd/yyyy HH:mm:ss"` or `"yyyy-MM-dd HH:mm:ss"` to `"MM/dd/yyyy hh:mm a"`.
  static String formatAppointmentDateTime(String? raw) {
    if (raw == null || raw.isEmpty || raw == 'null') return '';
    for (final pattern in [
      'MM/dd/yyyy HH:mm:ss',
      'yyyy-MM-dd HH:mm:ss',
      'MM-dd-yyyy hh:mm:ss a',
      'MM-dd-yyyy HH:mm:ss',
    ]) {
      try {
        final dt = DateFormat(pattern, 'en_US').parse(raw);
        return DateFormat('MM/dd/yyyy hh:mm a', 'en_US').format(dt);
      } catch (_) {}
    }
    return raw;
  }

  /// Parses UTC `"MM/dd/yyyy HH:mm:ss"` and converts to EAT (`Africa/Addis_Ababa`) `"MM/dd/yyyy hh:mm a"`.
  static String utcToEatFormatted(String? raw, {String outputPattern = 'MM/dd/yyyy hh:mm a'}) {
    if (raw == null || raw.isEmpty || raw == 'null') return '';
    ensureTimezones();
    try {
      final parsed = DateFormat('MM/dd/yyyy HH:mm:ss', 'en_US').parseUtc(raw);
      final addis = tz.getLocation('Africa/Addis_Ababa');
      final eat = tz.TZDateTime.from(parsed, addis);
      return DateFormat(outputPattern, 'en_US').format(eat);
    } catch (_) {
      return raw;
    }
  }

  /// Parses `"MM/dd/yyyy HH:mm:ss"` and adds +3 hours (mirrors Android Calendar.HOUR_OF_DAY + 3).
  static String addThreeHoursFormatted(String? raw) {
    if (raw == null || raw.isEmpty || raw == 'null') return '';
    try {
      final dt = DateFormat('MM/dd/yyyy HH:mm:ss', 'en_US').parse(raw);
      final shifted = dt.add(const Duration(hours: 3));
      return DateFormat('MM/dd/yyyy hh:mm a', 'en_US').format(shifted);
    } catch (_) {
      return raw;
    }
  }

  /// Formats epoch millis in `Africa/Nairobi` to `"MM/dd/yyyy hh:mm a"`.
  static String epochMillisToNairobi(String? millisStr) {
    if (millisStr == null || millisStr.isEmpty || millisStr == 'null') return '';
    ensureTimezones();
    try {
      final ms = int.parse(millisStr);
      final nairobi = tz.getLocation('Africa/Nairobi');
      final dt = tz.TZDateTime.fromMillisecondsSinceEpoch(nairobi, ms);
      return DateFormat('MM/dd/yyyy hh:mm a', 'en_US').format(dt);
    } catch (_) {
      return millisStr;
    }
  }

  /// Formats ISO UTC date & time for Events (`h:mm a | MMMM dd, yyyy`) in local timezone (`Fragment_Event`).
  static String formatEventDateTime(String? dateIso, String? timeIso) {
    if (dateIso == null || timeIso == null) return '';
    try {
      final d = DateTime.parse(dateIso).toUtc();
      final t = DateTime.parse(timeIso).toUtc();
      final combinedUtc = DateTime.utc(d.year, d.month, d.day, t.hour, t.minute);
      return DateFormat('h:mm a | MMMM dd, yyyy', 'en_US')
          .format(combinedUtc.toLocal());
    } catch (_) {
      return '$dateIso $timeIso';
    }
  }

  /// Strips `.0` / decimal when whole number, matching Android `checkNumberType` / `DecimalFormat`.
  static String formatAmount(dynamic val, {bool oneDecimal = false}) {
    if (val == null) return '0';
    final d = double.tryParse(val.toString()) ?? 0.0;
    if (oneDecimal) return d.toStringAsFixed(1);
    if (d == d.truncateToDouble()) return d.toInt().toString();
    return d.toString();
  }

  /// Currency label from `country_id` / `nationality_id`: `1 -> ETB`, `62 || 63 -> USD`.
  static String currencyForCountryId(int countryId) {
    if (countryId == 1) return 'ETB';
    if (countryId == 62 || countryId == 63) return 'USD';
    return 'ETB';
  }
}
