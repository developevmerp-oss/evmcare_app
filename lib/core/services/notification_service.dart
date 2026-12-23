import 'dart:convert';
import 'dart:typed_data';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:url_launcher/url_launcher.dart';
import '../constants/api_endpoints.dart';
import '../constants/app_colors.dart';
import '../l10n/app_localizations.dart';
import '../network/api_client.dart';
import '../storage/app_preferences.dart';
import '../utils/date_time_utils.dart';
import '../widgets/circular_loader.dart';
import '../widgets/common_widgets.dart';
import 'chime_service.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  await AppPreferences.instance.init();
  await NotificationService._persistAndNotifyFromBackground(message);
}

/// Exact port of Android `CustomMessagingService.java` + `Doctor_List.showAlertPopup`.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  static const String channelId = 'evmcare_high_channel';
  static const String joinActionId = 'join_call';
  static const String _iosJoinCategoryId = 'evmcare_join_category';
  static const String _pendingAlertPrefsKey = 'pending_alert_popup_payload';
  static const String _lastDedupSigKey = 'last_fcm_dedup_sig';
  static const String _lastDedupTsKey = 'last_fcm_dedup_ts';

  static bool _isDuplicatePush(RemoteMessage message, String title, String body) {
    final msgId = message.messageId ?? '';
    final txtSig = 'txt:${message.data['type'] ?? ''}|$title|$body';
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final prevId = AppPreferences.instance.getString('${_lastDedupSigKey}_id');
    final prevTxt = AppPreferences.instance.getString(_lastDedupSigKey);
    final prevTs = AppPreferences.instance.getInt(_lastDedupTsKey, 0);
    if ((nowMs - prevTs).abs() < 15000 &&
        ((msgId.isNotEmpty && msgId == prevId) || txtSig == prevTxt)) {
      return true;
    }
    if (msgId.isNotEmpty) {
      AppPreferences.instance.setString('${_lastDedupSigKey}_id', msgId);
    }
    AppPreferences.instance.setString(_lastDedupSigKey, txtSig);
    AppPreferences.instance.setInt(_lastDedupTsKey, nowMs);
    return false;
  }

  static const Set<String> _joinedTypes = {
    'DA:Joined',
    'PA:Joined',
    'NA:Joined',
    'IDA:Joined',
    'IPA:Joined',
    'INA:Joined',
  };

  static bool isJoinedNotificationType(String type) =>
      _joinedTypes.contains(type);

  static String joinButtonLabel(String langCode) =>
      langCode == 'am' ? 'ተቀላቀል' : 'Join';

  /// Extracts a booking ID if the FCM payload included one directly.
  static int extractBookingId(Map<String, dynamic> data) {
    int? tryParseId(dynamic v) {
      final n = int.tryParse(v?.toString() ?? '');
      return (n != null && n > 0) ? n : null;
    }

    for (final k in const [
      'slotsBookingId',
      'slots_booking_id',
      'slot_booking_id',
      'booking_id',
      'appointment_id',
      'id',
    ]) {
      final id = tryParseId(data[k]);
      if (id != null) return id;
    }
    final rawNested = data['data'];
    if (rawNested is String && rawNested.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawNested);
        if (decoded is Map) {
          for (final k in const [
            'slotsBookingId',
            'slots_booking_id',
            'slot_booking_id',
            'booking_id',
            'appointment_id',
            'id',
          ]) {
            final id = tryParseId(decoded[k]);
            if (id != null) return id;
          }
        }
      } catch (_) {}
    } else if (rawNested is Map) {
      for (final k in const [
        'slotsBookingId',
        'slots_booking_id',
        'slot_booking_id',
        'booking_id',
        'appointment_id',
        'id',
      ]) {
        final id = tryParseId(rawNested[k]);
        if (id != null) return id;
      }
    }
    return 0;
  }

  /// Mirrors the Join visibility rule on appointments / dashboard cards.
  static bool isJoinableAppointment(Map<String, dynamic> appt) {
    final status = int.tryParse(appt['status']?.toString() ?? '0') ?? 0;
    final approved = int.tryParse(appt['approved']?.toString() ?? '0') ?? 0;
    final type = int.tryParse(appt['type']?.toString() ?? '1') ?? 1;
    final slotStatus =
        int.tryParse(appt['slot_status']?.toString() ?? '0') ?? 0;
    final zoomStatus =
        int.tryParse(appt['zoom_status']?.toString() ?? '0') ?? 0;
    final isInstant =
        int.tryParse(appt['is_instant_consultation']?.toString() ?? '0') ?? 0;
    final zoomId = appt['zoom_session_id']?.toString() ?? '';
    return status == 0 &&
        approved == 1 &&
        type == 1 &&
        zoomStatus >= 1 &&
        zoomStatus <= 3 &&
        ((slotStatus >= 1 && slotStatus <= 2) ||
            (slotStatus == 3 && zoomStatus == 3) ||
            isInstant == 1) &&
        zoomId.isNotEmpty &&
        zoomId != 'null';
  }

  static AndroidNotificationDetails _buildAndroidDetails({
    required String title,
    required String body,
    String type = '',
  }) {
    final actions = isJoinedNotificationType(type)
        ? <AndroidNotificationAction>[
            AndroidNotificationAction(
              joinActionId,
              joinButtonLabel(AppPreferences.instance.preferredLanguageCode),
              showsUserInterface: true,
              cancelNotification: true,
            ),
          ]
        : null;

    return AndroidNotificationDetails(
      channelId,
      'EVM Care Notifications',
      icon: 'ic_baseline_notifications_24',
      importance: Importance.max,
      priority: Priority.max,
      visibility: NotificationVisibility.public,
      ticker: title,
      onlyAlertOnce: true,
      vibrationPattern: Int64List.fromList([1000, 1000, 1000, 1000, 1000]),
      sound: const RawResourceAndroidNotificationSound('custom_sound_notification'),
      styleInformation: BigTextStyleInformation(body),
      actions: actions,
    );
  }

  static const Set<String> _profTypes = {
    'DA:Confirmed', 'DA:Joined', 'DA:Cancelled', 'DA:Missed', 'IDA:Confirmed', 'DA:Completed',
    'PA:Confirmed', 'PA:Joined', 'PA:Cancelled', 'PA:Missed', 'IPA:Confirmed', 'PA:Completed',
    'NA:Confirmed', 'NA:Joined', 'NA:Cancelled', 'NA:Missed', 'INA:Confirmed', 'NA:Completed',
    'IDA:Joined', 'IPA:Joined', 'INA:Joined',
  };

  static const Set<String> _instTypes = {
    'LA:Confirmed', 'LA:Cancelled', 'LA:Missed', 'LA:Completed',
    'IMG:Confirmed', 'IMG:Cancelled', 'IMG:Missed', 'IMG:Completed',
  };

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  GlobalKey<NavigatorState>? navigatorKey;
  void Function(String route, {Map<String, dynamic>? args})? onNavigate;

  bool _initialized = false;
  String? _pendingRoute;
  Map<String, dynamic>? _pendingJoinData;

  Future<void> init({
    required GlobalKey<NavigatorState> navKey,
    void Function(String route, {Map<String, dynamic>? args})? navigateCallback,
  }) async {
    navigatorKey = navKey;
    onNavigate = navigateCallback;
    if (_initialized) return;
    _initialized = true;

    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
      await FirebaseMessaging.instance
          .setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      const androidInit =
          AndroidInitializationSettings('ic_baseline_notifications_24');
      final darwinInit = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
        notificationCategories: <DarwinNotificationCategory>[
          DarwinNotificationCategory(
            _iosJoinCategoryId,
            actions: <DarwinNotificationAction>[
              DarwinNotificationAction.plain(
                joinActionId,
                joinButtonLabel(AppPreferences.instance.preferredLanguageCode),
                options: <DarwinNotificationActionOption>{
                  DarwinNotificationActionOption.foreground,
                },
              ),
            ],
          ),
        ],
      );
      await _localNotifications.initialize(
        InitializationSettings(android: androidInit, iOS: darwinInit),
        onDidReceiveNotificationResponse: (details) async {
          await AppPreferences.instance.reload();
          Map<String, dynamic> dataMap = {};
          final payload = details.payload;
          if (payload != null && payload.isNotEmpty) {
            try {
              final map = jsonDecode(payload);
              if (map is Map<String, dynamic>) {
                dataMap = map;
                await _saveNotificationData(map);
                await _queueOrHandleAlert(map);
              }
            } catch (_) {}
          }
          if (details.actionId == joinActionId) {
            await handleJoinAction(dataMap);
            return;
          }
          _handleNotificationTap();
        },
      );

      final channel = AndroidNotificationChannel(
        channelId,
        'EVM Care Notifications',
        description: 'Appointment and health alerts',
        importance: Importance.max,
        sound: const RawResourceAndroidNotificationSound('custom_sound_notification'),
        vibrationPattern: Int64List.fromList([1000, 1000, 1000, 1000, 1000]),
      );
      await _localNotifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(channel);

      FirebaseMessaging.instance.onTokenRefresh.listen((newToken) async {
        if (newToken.isEmpty || AppPreferences.instance.token.isEmpty) return;
        try {
          await ApiClient.instance.post(
            ApiEndpoints.tokenGenerator,
            body: {'android_token': newToken},
          );
        } catch (_) {}
      });

      FirebaseMessaging.onMessage.listen(_onForegroundMessage);
      FirebaseMessaging.onMessageOpenedApp.listen((msg) async {
        await AppPreferences.instance.reload();
        await _saveNotificationData(msg.data);
        await _queueOrHandleAlert(msg.data);
        _handleNotificationTap();
      });

      final initial = await FirebaseMessaging.instance.getInitialMessage();
      if (initial != null) {
        await AppPreferences.instance.reload();
        await _saveNotificationData(initial.data);
        await _queueOrHandleAlert(initial.data);
        _pendingRoute = routeForType(initial.data['type']?.toString() ?? '');
      } else {
        final launch =
            await _localNotifications.getNotificationAppLaunchDetails();
        if (launch != null && launch.didNotificationLaunchApp) {
          await AppPreferences.instance.reload();
          Map<String, dynamic> launchMap = {};
          final payload = launch.notificationResponse?.payload;
          if (payload != null && payload.isNotEmpty) {
            try {
              final map = jsonDecode(payload);
              if (map is Map<String, dynamic>) {
                launchMap = map;
                await _saveNotificationData(map);
                await _queueOrHandleAlert(map);
              }
            } catch (_) {}
          }
          if (launch.notificationResponse?.actionId == joinActionId) {
            _pendingJoinData = launchMap;
          } else {
            _pendingRoute =
                routeForType(AppPreferences.instance.firebaseNotificationType);
          }
        }
      }
    } catch (e) {
      debugPrint('Firebase init skipped/failed: $e');
    }
  }

  /// Requests OS notification permission safely after the first Activity is attached.
  Future<void> requestNotificationPermission() async {
    try {
      await _localNotifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
    } catch (_) {}
    try {
      await _localNotifications
          .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin>()
          ?.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          );
    } catch (_) {}
    try {
      await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
    } catch (_) {}
  }

  /// Consume any cold-start route waiting from a terminated notification tap.
  String? consumePendingRoute() {
    final route = _pendingRoute;
    _pendingRoute = null;
    if (route == 'professional_appointments') return 'ProfessionalAppointmentList';
    if (route == 'institute_appointments') return 'InstituteAppointmentList';
    if (route == 'home_care_visits') return 'HomeCareVisitList';
    if (route == 'alert_list') return 'AlertList';
    return null;
  }

  /// Executes direct video call join queued from a terminated-state Join tap.
  Future<void> consumePendingJoinIfAny() async {
    final data = _pendingJoinData;
    if (data == null) return;
    _pendingJoinData = null;
    await _executeDirectVideoJoin(data);
  }

  /// Handles tapping the "Join" action button on a provider-joined notification.
  Future<void> handleJoinAction(Map<String, dynamic> data) async {
    if (onNavigate == null || navigatorKey?.currentContext == null) {
      _pendingJoinData = data;
      return;
    }
    await _executeDirectVideoJoin(data);
  }

  Future<void> _executeDirectVideoJoin(Map<String, dynamic> data) async {
    if (ChimeService.instance.isInCall) return;
    if (AppPreferences.instance.token.isEmpty) return;

    final ctx = navigatorKey?.currentContext;
    if (ctx == null || !ctx.mounted) {
      _pendingJoinData = data;
      return;
    }

    final s = AppStrings.of(ctx);
    var apptId = extractBookingId(data);
    var doctorName =
        (data['provider_name'] ?? data['doctor_name'] ?? '').toString().trim();
    final hintText =
        '${data['title'] ?? ''} ${data['msg'] ?? ''}'.toLowerCase();

    var loaderOpen = true;
    LoadingDialog.show(ctx, s.get('lblPleaseWait'));

    void hideLoader() {
      if (loaderOpen && ctx.mounted) {
        loaderOpen = false;
        LoadingDialog.hide(ctx);
      }
    }

    try {
      if (apptId <= 0) {
        final target = await _resolveJoinTargetFromServer(hintText);
        if (target != null) {
          apptId = int.tryParse(target['id']?.toString() ?? '0') ?? 0;
          final resolvedName =
              '${target['provider_type_initial'] ?? ''} ${target['provider_name'] ?? ''}'
                  .trim();
          if (resolvedName.isNotEmpty) {
            doctorName = resolvedName;
          }
        }
      }

      if (apptId <= 0) {
        hideLoader();
        _handleNotificationTap();
        return;
      }

      final res = await ApiClient.instance.post(
        ApiEndpoints.videoJoinPatient(apptId),
        body: {},
      );
      hideLoader();

      if (res is Map &&
          res['obj'] is Map &&
          res['obj']['sessionMetadata'] is Map &&
          ctx.mounted) {
        await AppPreferences.instance.remove('FirebaseNotificationType');
        await AppPreferences.instance.remove('FirebaseNotificationTitle');
        if (!ctx.mounted) return;
        await ChimeService.instance.startVideoCallFromSessionMetadata(
          context: ctx,
          sessionMetadata:
              Map<String, dynamic>.from(res['obj']['sessionMetadata'] as Map),
          doctorName: doctorName,
        );
        if (onNavigate != null) {
          onNavigate!('professional_appointments');
        }
        return;
      }

      _handleNotificationTap();
    } catch (e) {
      hideLoader();
      if (ctx.mounted) {
        showToast(ctx, e.toString());
      }
      _handleNotificationTap();
    }
  }

  Future<Map<String, dynamic>?> _resolveJoinTargetFromServer(
      String hintText) async {
    final candidates = <Map<String, dynamic>>[];

    try {
      final res = await ApiClient.instance.post(
        ApiEndpoints.appointmentListForAll,
        body: {
          'status': 0,
          'filter_provider_type': '1,2,3,6',
          'page_no': 1,
          'show_family_bookings': 0,
        },
      );
      if (res is List) {
        for (final item in res) {
          if (item is Map) {
            final map = Map<String, dynamic>.from(item);
            if (isJoinableAppointment(map)) {
              candidates.add(map);
            }
          }
        }
      }
    } catch (_) {}

    if (candidates.isEmpty) {
      try {
        final nextRes = await ApiClient.instance.post(
          ApiEndpoints.slotsBookingNext,
          body: {'approved': 1, 'status': 0},
        );
        if (nextRes is Map && nextRes['obj'] is Map) {
          final map = Map<String, dynamic>.from(nextRes['obj'] as Map);
          if (isJoinableAppointment(map)) {
            candidates.add(map);
          }
        }
      } catch (_) {}
    }

    if (candidates.isEmpty) return null;
    if (candidates.length > 1 && hintText.isNotEmpty) {
      for (final c in candidates) {
        final pName = (c['provider_name']?.toString() ?? '').trim().toLowerCase();
        if (pName.isNotEmpty && hintText.contains(pName)) {
          return c;
        }
      }
    }
    return candidates.first;
  }

  /// Shows any alert popup queued from a background/terminated Alert notification tap.
  Future<void> consumePendingAlertIfAny() async {
    await AppPreferences.instance.reload();
    final raw = AppPreferences.instance.getString(_pendingAlertPrefsKey);
    if (raw.isEmpty) return;
    await AppPreferences.instance.remove(_pendingAlertPrefsKey);
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      showAlertPopup(
        map['title']?.toString() ?? '',
        map['msg']?.toString() ?? '',
        map['web_link']?.toString() ?? '',
        int.tryParse(map['urgency_level']?.toString() ?? '1') ?? 1,
        map['created_timestamp']?.toString() ?? '',
      );
    } catch (_) {}
  }

  static String getDialogTitle(String notificationType) {
    switch (notificationType) {
      case 'DA:Confirmed':
        return "One of your Doctor's Appointment got Confirmed.";
      case 'DA:Cancelled':
        return "One of your Doctor's Appointment got Cancelled.";
      case 'DA:Missed':
        return "One of your Doctor's Appointment got Missed.";
      case 'DA:Completed':
        return "One of your Doctor's Appointment got Completed.";
      case 'DA:Joined':
        return 'Doctor has joined the Scheduled Appointment, please join.';
      case 'IDA:Confirmed':
        return "Instant Doctor's Appointment got Confirmed.";
      case 'PA:Confirmed':
        return "One of your Physician Assistant's Appointment got Confirmed.";
      case 'PA:Cancelled':
        return "One of your Physician Assistant's Appointment got Cancelled.";
      case 'PA:Missed':
        return "One of your Physician Assistant's Appointment got Missed.";
      case 'PA:Completed':
        return "One of your Physician Assistant's Appointment got Completed.";
      case 'PA:Joined':
        return 'Physician Assistant has joined the Scheduled Appointment, please join.';
      case 'IPA:Confirmed':
        return "Instant Physician Assistant's Appointment got Confirmed.";
      case 'NA:Confirmed':
        return "One of your Nursing Practitioner's Appointment got Confirmed.";
      case 'NA:Cancelled':
        return "One of your Nursing Practitioner's Appointment got Cancelled.";
      case 'NA:Missed':
        return "One of your Nursing Practitioner's Appointment got Missed.";
      case 'NA:Completed':
        return "One of your Nursing Practitioner's Appointment got Completed.";
      case 'NA:Joined':
        return 'Nursing Practitioner has joined the Scheduled Appointment, please join.';
      case 'INA:Confirmed':
        return "Instant Nursing Practitioner's Appointment got Confirmed.";
      default:
        return '';
    }
  }

  static bool isHomeCareNotification({
    String type = '',
    String title = '',
    String body = '',
    Map<String, dynamic>? data,
  }) {
    final t = type.trim().toLowerCase();
    if (t.startsWith('hv:') ||
        t.startsWith('hc:') ||
        t.startsWith('ihv:') ||
        t.startsWith('ihc:') ||
        t.startsWith('hca:') ||
        t.startsWith('ha:') ||
        t.startsWith('hp:') ||
        t.contains('home') ||
        t.contains('ihv')) {
      return true;
    }
    final combined = '$title $body'.toLowerCase();
    if (combined.contains('home care') ||
        combined.contains('home-care') ||
        combined.contains('homecare') ||
        combined.contains('home visit') ||
        combined.contains('home-visit') ||
        combined.contains('visit scheduled') ||
        combined.contains('visit confirmed') ||
        combined.contains('visit cancelled') ||
        combined.contains('visit completed') ||
        combined.contains('visit missed')) {
      return true;
    }
    if (data != null && data.isNotEmpty) {
      final rawData = data.toString().toLowerCase();
      if (rawData.contains('home_visit') ||
          rawData.contains('home_care') ||
          rawData.contains('homecare') ||
          rawData.contains('homevisit') ||
          rawData.contains('institute_home_visit') ||
          rawData.contains('institute_package')) {
        return true;
      }
    }
    return false;
  }

  static String formatNotificationText(
    String text, {
    String type = '',
    String contextText = '',
    Map<String, dynamic>? data,
  }) {
    if (text.isEmpty) return text;
    if (isHomeCareNotification(
      type: type,
      title: text,
      body: contextText,
      data: data,
    )) {
      return text.replaceAll(RegExp(r'\bfaq\b', caseSensitive: false), 'FAQ');
    }
    return DateTimeUtils.shiftNotificationTextUtcToEat(text);
  }

  static void _logFcmNotification({
    required String source,
    required RemoteMessage message,
    required String type,
    required String rawTitle,
    required String rawBody,
    required String displayTitle,
    required String displayBody,
    required bool isHomeCare,
  }) {
    if (kReleaseMode) return;
    final buf = StringBuffer()
      ..writeln('================ FCM NOTIFICATION ($source) ================')
      ..writeln('MessageId: ${message.messageId ?? ''}')
      ..writeln('Type: $type')
      ..writeln('isHomeCare: $isHomeCare')
      ..writeln('Notification.title: ${message.notification?.title}')
      ..writeln('Notification.body: ${message.notification?.body}')
      ..writeln('RawData: ${jsonEncode(message.data)}')
      ..writeln('RawTitle: $rawTitle')
      ..writeln('RawBody: $rawBody')
      ..writeln('FinalTitle: $displayTitle')
      ..writeln('FinalBody: $displayBody')
      ..writeln('===============================================================');
    debugPrint(buf.toString());
  }

  static Future<void> _persistAndNotifyFromBackground(RemoteMessage message) async {
    final data = message.data;
    final type = data['type']?.toString() ?? '';
    var title = data['title']?.toString() ?? message.notification?.title ?? '';
    if (title.isEmpty) title = getDialogTitle(type);
    final rawBody = data['msg']?.toString() ?? message.notification?.body ?? '';
    final effectiveTitle =
        title.isEmpty ? 'You have a new notification.' : title;
    final isHomeCare = isHomeCareNotification(
      type: type,
      title: effectiveTitle,
      body: rawBody,
      data: data,
    );
    final displayTitle = formatNotificationText(
      effectiveTitle,
      type: type,
      contextText: rawBody,
      data: data,
    );
    final body = formatNotificationText(
      rawBody,
      type: type,
      contextText: effectiveTitle,
      data: data,
    );

    _logFcmNotification(
      source: 'BACKGROUND',
      message: message,
      type: type,
      rawTitle: effectiveTitle,
      rawBody: rawBody,
      displayTitle: displayTitle,
      displayBody: body,
      isHomeCare: isHomeCare,
    );

    await AppPreferences.instance.reload();
    if (_isDuplicatePush(message, displayTitle, body)) return;

    await AppPreferences.instance.setFirebaseNotificationType(type);
    await AppPreferences.instance.setFirebaseNotificationTitle(title);

    if (type == 'Alert') {
      Map<String, dynamic> dataObj = {};
      try {
        final decoded = jsonDecode(data['data']?.toString() ?? '{}');
        if (decoded is Map<String, dynamic>) dataObj = decoded;
      } catch (_) {}
      await AppPreferences.instance.setString(
        _pendingAlertPrefsKey,
        jsonEncode({
          'title': displayTitle,
          'msg': body,
          'web_link': dataObj['web_link']?.toString() ?? '',
          'created_timestamp': dataObj['created_timestamp']?.toString() ?? '',
          'urgency_level': dataObj['urgency_level']?.toString() ?? '1',
        }),
      );
    }

    // If backend sent data-only FCM while app is in background/terminated,
    // Android won't auto-display it — match CustomMessagingService.showNotification().
    if (message.notification == null && (displayTitle.isNotEmpty || body.isNotEmpty)) {
      final plugin = FlutterLocalNotificationsPlugin();
      const androidInit =
          AndroidInitializationSettings('ic_baseline_notifications_24');
      const darwinInit = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );
      await plugin.initialize(
        const InitializationSettings(android: androidInit, iOS: darwinInit),
      );
      final channel = AndroidNotificationChannel(
        channelId,
        'EVM Care Notifications',
        description: 'Appointment and health alerts',
        importance: Importance.max,
        sound: const RawResourceAndroidNotificationSound('custom_sound_notification'),
        vibrationPattern: Int64List.fromList([1000, 1000, 1000, 1000, 1000]),
      );
      await plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(channel);
      await plugin.show(
        DateTime.now().millisecondsSinceEpoch ~/ 1000,
        displayTitle,
        body,
        NotificationDetails(
          android: _buildAndroidDetails(
            title: displayTitle,
            body: body,
            type: type,
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
            categoryIdentifier:
                isJoinedNotificationType(type) ? _iosJoinCategoryId : null,
          ),
        ),
        payload: jsonEncode(data),
      );
    }
  }

  Future<String> getFcmToken() async {
    try {
      return (await FirebaseMessaging.instance.getToken()) ?? '';
    } catch (_) {
      return '';
    }
  }

  Future<void> _saveNotificationData(Map<String, dynamic> data) async {
    final type = data['type']?.toString() ?? '';
    var title = data['title']?.toString() ?? '';
    if (title.isEmpty) {
      title = getDialogTitle(type);
    }
    await AppPreferences.instance.setFirebaseNotificationType(type);
    await AppPreferences.instance.setFirebaseNotificationTitle(title);
  }

  Future<void> _queueOrHandleAlert(Map<String, dynamic> data) async {
    if (data['type']?.toString() != 'Alert') return;
    Map<String, dynamic> dataObj = {};
    try {
      final decoded = jsonDecode(data['data']?.toString() ?? '{}');
      if (decoded is Map<String, dynamic>) dataObj = decoded;
    } catch (_) {}
    final rawTitle = data['title']?.toString() ?? 'You have a new notification.';
    final rawMsg = data['msg']?.toString() ?? '';
    final title = formatNotificationText(
      rawTitle,
      type: 'Alert',
      contextText: rawMsg,
      data: data,
    );
    final body = formatNotificationText(
      rawMsg,
      type: 'Alert',
      contextText: rawTitle,
      data: data,
    );
    final webLink = dataObj['web_link']?.toString() ?? '';
    final createdTs = dataObj['created_timestamp']?.toString() ?? '';
    final urgencyLevel =
        int.tryParse(dataObj['urgency_level']?.toString() ?? '1') ?? 1;
    if (navigatorKey?.currentContext != null) {
      showAlertPopup(title, body, webLink, urgencyLevel, createdTs);
    } else {
      await AppPreferences.instance.setString(
        _pendingAlertPrefsKey,
        jsonEncode({
          'title': title,
          'msg': body,
          'web_link': webLink,
          'created_timestamp': createdTs,
          'urgency_level': urgencyLevel,
        }),
      );
    }
  }

  static String routeForType(String type) {
    if (type == 'HV:Scheduled') return 'home_care_visits';
    if (_instTypes.contains(type)) return 'institute_appointments';
    if (type == 'Alert') return 'alert_list';
    return 'professional_appointments';
  }

  Future<void> _onForegroundMessage(RemoteMessage message) async {
    final data = message.data;
    final type = data['type']?.toString() ?? '';
    var title = data['title']?.toString() ?? message.notification?.title ?? '';
    if (title.isEmpty) title = getDialogTitle(type);
    final rawBody = data['msg']?.toString() ?? message.notification?.body ?? '';
    final effectiveTitle =
        title.isEmpty ? 'You have a new notification.' : title;
    final isHomeCare = isHomeCareNotification(
      type: type,
      title: effectiveTitle,
      body: rawBody,
      data: data,
    );
    final displayTitle = formatNotificationText(
      effectiveTitle,
      type: type,
      contextText: rawBody,
      data: data,
    );
    final body = formatNotificationText(
      rawBody,
      type: type,
      contextText: effectiveTitle,
      data: data,
    );

    _logFcmNotification(
      source: 'FOREGROUND',
      message: message,
      type: type,
      rawTitle: effectiveTitle,
      rawBody: rawBody,
      displayTitle: displayTitle,
      displayBody: body,
      isHomeCare: isHomeCare,
    );

    if (_isDuplicatePush(message, displayTitle, body)) return;

    await _saveNotificationData(data);

    if (type == 'Alert') {
      Map<String, dynamic> dataObj = {};
      try {
        final decoded = jsonDecode(data['data']?.toString() ?? '{}');
        if (decoded is Map<String, dynamic>) dataObj = decoded;
      } catch (_) {}
      final webLink = dataObj['web_link']?.toString() ?? '';
      final createdTs = dataObj['created_timestamp']?.toString() ?? '';
      final urgencyLevel =
          int.tryParse(dataObj['urgency_level']?.toString() ?? '1') ?? 1;
      if (navigatorKey?.currentContext != null) {
        showAlertPopup(displayTitle, body, webLink, urgencyLevel, createdTs);
      } else {
        await showLocalNotification(displayTitle, body, payload: jsonEncode(data));
      }
      return;
    }

    if (_profTypes.contains(type)) {
      if (type == 'DA:Completed' ||
          type == 'DA:Cancelled' ||
          type == 'DA:Missed') {
        final handled = await ChimeService.instance.showCallEndDialog(body);
        if (handled) return;
      }
      if (onNavigate != null) {
        onNavigate!('professional_appointments');
      } else {
        await showLocalNotification(
          displayTitle,
          body,
          payload: jsonEncode(data),
          type: type,
        );
      }
    } else if (_instTypes.contains(type)) {
      if (onNavigate != null) {
        onNavigate!('institute_appointments');
      } else {
        await showLocalNotification(
          displayTitle,
          body,
          payload: jsonEncode(data),
          type: type,
        );
      }
    } else {
      await showLocalNotification(
        displayTitle,
        body,
        payload: jsonEncode(data),
        type: type,
      );
    }
  }

  void _handleNotificationTap() {
    final type = AppPreferences.instance.firebaseNotificationType;
    final route = routeForType(type);
    if (onNavigate != null) {
      onNavigate!(route);
      consumePendingAlertIfAny();
    } else {
      _pendingRoute = route;
    }
  }

  Future<void> showLocalNotification(
    String title,
    String body, {
    String? payload,
    String type = '',
  }) async {
    await _localNotifications.show(
      DateTime.now().millisecondsSinceEpoch ~/ 1000,
      title,
      body,
      NotificationDetails(
        android: _buildAndroidDetails(title: title, body: body, type: type),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
          categoryIdentifier:
              isJoinedNotificationType(type) ? _iosJoinCategoryId : null,
        ),
      ),
      payload: payload,
    );
  }

  void showAlertPopup(
    String title,
    String message,
    String webLink,
    int urgencyLevel,
    String createdTimestamp,
  ) {
    final ctx = navigatorKey?.currentContext;
    if (ctx == null) return;
    final s = AppStrings.of(ctx);

    Color urgencyColor = AppColors.urgencyLow;
    String urgencyText = 'LOW';
    if (urgencyLevel == 2) {
      urgencyColor = AppColors.urgencyMedium;
      urgencyText = 'MEDIUM';
    } else if (urgencyLevel == 3) {
      urgencyColor = AppColors.urgencyHigh;
      urgencyText = 'HIGH';
    }

    final eatTitle = title.replaceAll(RegExp(r'\bfaq\b', caseSensitive: false), 'FAQ');
    final eatMessage = message.replaceAll(RegExp(r'\bfaq\b', caseSensitive: false), 'FAQ');
    final formattedDate = int.tryParse(createdTimestamp) != null
        ? DateTimeUtils.epochMillisToNairobi(createdTimestamp)
        : DateTimeUtils.addThreeHoursFormatted(createdTimestamp);
    final hasLink = webLink.isNotEmpty && webLink.toLowerCase() != 'null';

    showDialog<void>(
      context: ctx,
      builder: (dCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        contentPadding: EdgeInsets.zero,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: urgencyColor,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    s.get('lblAlert'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Montserrat',
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      urgencyText,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    eatTitle,
                    style: const TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    eatMessage,
                    style: const TextStyle(fontFamily: 'Montserrat', fontSize: 13),
                  ),
                  if (formattedDate.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      formattedDate,
                      style: const TextStyle(fontSize: 11, color: AppColors.greyDark),
                    ),
                  ],
                  if (hasLink) ...[
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: () async {
                        final raw = webLink.startsWith('http')
                            ? webLink
                            : 'https://$webLink';
                        await launchUrl(
                          Uri.parse(raw),
                          mode: LaunchMode.externalApplication,
                        );
                      },
                      child: Text(s.get('lblOpenLink')),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dCtx).pop(),
            child: Text(s.get('lblOk')),
          ),
        ],
      ),
    );
  }
}
