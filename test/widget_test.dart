import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:evmcare_flutter/core/l10n/app_localizations.dart';
import 'package:evmcare_flutter/core/l10n/strings_data.dart';
import 'package:evmcare_flutter/core/services/notification_service.dart';
import 'package:evmcare_flutter/core/services/payment_service.dart';
import 'package:evmcare_flutter/core/storage/app_preferences.dart';
import 'package:evmcare_flutter/core/utils/date_time_utils.dart';
import 'package:evmcare_flutter/core/widgets/common_widgets.dart';
import 'package:evmcare_flutter/features/auth/login_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AppStrings Localization', () {
    test('returns English and Amharic translations and falls back cleanly', () {
      const en = AppStrings('en');
      const am = AppStrings('am');

      expect(en.get('lblLogin'), kEnStrings['lblLogin']);
      expect(am.get('lblLogin'), kAmStrings['lblLogin']);
      expect(am.get('lblOr'), kEnStrings['lblOr']); // EN fallback when missing in AM
      expect(en.get('non_existent_key'), 'non_existent_key');
    });
  });

  group('DateTimeUtils', () {
    test('converts 15-minute slot indices to 12-hour strings', () {
      expect(DateTimeUtils.slotIndexTo12Hour(0), '12:00 AM');
      expect(DateTimeUtils.slotIndexTo12Hour(1), '12:15 AM');
      expect(DateTimeUtils.slotIndexTo12Hour(48), '12:00 PM');
      expect(DateTimeUtils.slotIndexTo12Hour(53), '01:15 PM');
      expect(DateTimeUtils.slotIndexTo12Hour(95, uppercaseAmPm: false), '11:45 pm');
    });

    test('converts UTC timestamp to Africa/Addis_Ababa (+03:00)', () {
      final eat = DateTimeUtils.utcToEatFormatted('05/10/2026 09:30:00');
      expect(eat, '05/10/2026 12:30 PM');
    });

    test('adds 3 hours matching Android Calendar.HOUR_OF_DAY + 3', () {
      final shifted = DateTimeUtils.addThreeHoursFormatted('05/10/2026 08:15:00');
      expect(shifted, '05/10/2026 11:15 AM');
    });

    test('formats amounts and currency codes cleanly', () {
      expect(DateTimeUtils.formatAmount(500.0), '500');
      expect(DateTimeUtils.formatAmount(12.5), '12.5');
      expect(DateTimeUtils.formatAmount('25', oneDecimal: true), '25.0');
      expect(DateTimeUtils.currencyForCountryId(1), 'ETB');
      expect(DateTimeUtils.currencyForCountryId(62), 'USD');
      expect(DateTimeUtils.currencyForCountryId(63), 'USD');
    });

    test('formats appointment date-times and date-only strings matching Android', () {
      expect(
        DateTimeUtils.formatAppointmentDateTime('2026-12-17 15:15:00'),
        '12/17/2026 03:15 PM',
      );
      expect(
        DateTimeUtils.formatAppointmentDateTime('12-17-2026 03:15:00 PM'),
        '12/17/2026 03:15 PM',
      );
      expect(
        DateTimeUtils.formatDateOnly('05/10/2026 22:30:00'),
        '05/10/2026',
      );
      expect(
        DateTimeUtils.addMonthsMinusOneDayFormatted(DateTime(2026, 1, 31), 1),
        '02/27/2026',
      );
    });
  });

  group('PaymentService CyberSource HMAC', () {
    test('generates Base64 HMAC-SHA256 signature matching Java Signature_Generator', () {
      final params = <String, String>{
        'access_key': 'test_key',
        'profile_id': 'test_profile',
        'amount': '100',
        'signed_field_names': 'access_key,profile_id,amount',
      };
      const expectedPayload = 'access_key=test_key,profile_id=test_profile,amount=100';
      final expectedHmac = Hmac(sha256, utf8.encode(PaymentService.cyberSourceSecretKey))
          .convert(utf8.encode(expectedPayload));
      expect(PaymentService.signCyberSource(params), base64Encode(expectedHmac.bytes));
    });
  });

  group('Core & Login Widgets', () {
    testWidgets('EvmAppHeader and RequiredLabel render properly', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                EvmAppHeader(title: 'EVM Test Header'),
                RequiredLabel('Mobile Number *'),
              ],
            ),
          ),
        ),
      );

      expect(find.text('EVM Test Header'), findsOneWidget);
      expect(find.byType(RequiredLabel), findsOneWidget);
      expect(
        find.textContaining('Mobile Number', findRichText: true),
        findsOneWidget,
      );
    });

    testWidgets('LoginScreen renders all primary controls', (tester) async {
      SharedPreferences.setMockInitialValues({'preferred_language_code': 'en'});
      await AppPreferences.instance.init();
      final localeProvider = LocaleProvider();
      await localeProvider.loadSavedLocale();

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: localeProvider,
          child: const MaterialApp(
            locale: Locale('en'),
            supportedLocales: [Locale('en'), Locale('am')],
            localizationsDelegates: [
              AppStringsDelegate(),
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: LoginScreen(),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('+251'), findsOneWidget);
      expect(find.text(kEnStrings['lblWelcomeBack']!), findsOneWidget);
      expect(find.text(kEnStrings['lblLogin']!), findsOneWidget);
      expect(find.text(kEnStrings['lblForgotPassword']!), findsOneWidget);
      expect(find.text(kEnStrings['lblNewPatientRegistration']!), findsOneWidget);
    });
  });

  group('NotificationService', () {
    test('routes every notification type matching Android CustomMessagingService', () {
      expect(NotificationService.routeForType('HV:Scheduled'), 'home_care_visits');
      expect(NotificationService.routeForType('Alert'), 'alert_list');
      for (final instType in [
        'LA:Confirmed',
        'LA:Cancelled',
        'LA:Missed',
        'LA:Completed',
        'IMG:Confirmed',
        'IMG:Cancelled',
        'IMG:Missed',
        'IMG:Completed',
      ]) {
        expect(
          NotificationService.routeForType(instType),
          'institute_appointments',
          reason: instType,
        );
      }
      for (final profType in [
        'DA:Confirmed',
        'DA:Cancelled',
        'DA:Missed',
        'DA:Completed',
        'PA:Confirmed',
        'NA:Confirmed',
        'IDA:Confirmed',
        'IPA:Confirmed',
        'INA:Confirmed',
      ]) {
        expect(
          NotificationService.routeForType(profType),
          'professional_appointments',
          reason: profType,
        );
      }
    });

    test('resolves exact dialog fallback titles', () {
      expect(
        NotificationService.getDialogTitle('DA:Confirmed'),
        "One of your Doctor's Appointment got Confirmed.",
      );
      expect(
        NotificationService.getDialogTitle('PA:Missed'),
        "One of your Physician Assistant's Appointment got Missed.",
      );
      expect(
        NotificationService.getDialogTitle('INA:Confirmed'),
        "Instant Nursing Practitioner's Appointment got Confirmed.",
      );
      expect(NotificationService.getDialogTitle('LA:Cancelled'), '');
    });

    test('detects Joined notification types and localized Join label', () {
      for (final jt in const [
        'DA:Joined',
        'PA:Joined',
        'NA:Joined',
        'IDA:Joined',
        'IPA:Joined',
        'INA:Joined',
      ]) {
        expect(NotificationService.isJoinedNotificationType(jt), isTrue,
            reason: jt);
      }
      expect(NotificationService.isJoinedNotificationType('DA:Confirmed'), isFalse);
      expect(NotificationService.isJoinedNotificationType('Alert'), isFalse);
      expect(NotificationService.joinButtonLabel('en'), 'Join');
      expect(NotificationService.joinButtonLabel('am'), 'ተቀላቀል');
    });

    test('extracts booking ID and evaluates joinable appointment state', () {
      expect(
        NotificationService.extractBookingId({'slotsBookingId': '421'}),
        421,
      );
      expect(
        NotificationService.extractBookingId({
          'data': '{"slot_booking_id": 789}',
        }),
        789,
      );
      expect(
        NotificationService.extractBookingId({'type': 'DA:Joined', 'msg': 'hi'}),
        0,
      );

      expect(
        NotificationService.isJoinableAppointment({
          'status': 0,
          'approved': 1,
          'type': 1,
          'slot_status': 1,
          'zoom_status': 2,
          'zoom_session_id': 'room-123',
        }),
        isTrue,
      );
      expect(
        NotificationService.isJoinableAppointment({
          'status': 0,
          'approved': 1,
          'type': 1,
          'slot_status': 0,
          'zoom_status': 0,
          'zoom_session_id': 'room-123',
        }),
        isFalse,
      );
    });
  });
}
