import 'dart:convert';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:url_launcher/url_launcher.dart';
import '../constants/app_colors.dart';
import '../l10n/app_localizations.dart';
import '../storage/app_preferences.dart';
import '../utils/date_time_utils.dart';
import 'chime_service.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
}

/// Exact port of Android `CustomMessagingService.java` + `Doctor_List.showAlertPopup`.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  static const String channelId = 'notification_channel';
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  GlobalKey<NavigatorState>? navigatorKey;
  void Function(String route, {Map<String, dynamic>? args})? onNavigate;

  bool _initialized = false;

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

      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinInit = DarwinInitializationSettings();
      await _localNotifications.initialize(
        const InitializationSettings(android: androidInit, iOS: darwinInit),
        onDidReceiveNotificationResponse: (details) {
          _handleNotificationTap();
        },
      );

      const channel = AndroidNotificationChannel(
        channelId,
        'My Notification Channel',
        description: 'Description of my notification channel',
        importance: Importance.high,
        sound: RawResourceAndroidNotificationSound('custom_sound_notification'),
      );
      await _localNotifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(channel);

      await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      FirebaseMessaging.onMessage.listen(_onForegroundMessage);
      FirebaseMessaging.onMessageOpenedApp.listen((msg) {
        _saveNotificationData(msg.data);
        _handleNotificationTap();
      });

      final initial = await FirebaseMessaging.instance.getInitialMessage();
      if (initial != null) {
        _saveNotificationData(initial.data);
      }
    } catch (e) {
      debugPrint('Firebase init skipped/failed: $e');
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
    final title = data['title']?.toString() ?? '';
    await AppPreferences.instance.setFirebaseNotificationType(type);
    await AppPreferences.instance.setFirebaseNotificationTitle(title);
  }

  Future<void> _onForegroundMessage(RemoteMessage message) async {
    final data = message.data;
    final title = data['title']?.toString() ?? message.notification?.title ?? '';
    final body = data['msg']?.toString() ?? message.notification?.body ?? '';
    final type = data['type']?.toString() ?? '';

    await _saveNotificationData(data);

    if (type == 'Alert') {
      try {
        final dataObj = jsonDecode(data['data']?.toString() ?? '{}')
            as Map<String, dynamic>;
        final webLink = dataObj['web_link']?.toString() ?? '';
        final createdTs = dataObj['created_timestamp']?.toString() ?? '';
        final urgencyLevel =
            int.tryParse(dataObj['urgency_level']?.toString() ?? '1') ?? 1;
        _showAlertPopup(title, body, webLink, urgencyLevel, createdTs);
      } catch (_) {}
      return;
    }

    const profTypes = {
      'DA:Confirmed', 'DA:Joined', 'DA:Cancelled', 'DA:Missed', 'IDA:Confirmed', 'DA:Completed',
      'PA:Confirmed', 'PA:Joined', 'PA:Cancelled', 'PA:Missed', 'IPA:Confirmed', 'PA:Completed',
      'NA:Confirmed', 'NA:Joined', 'NA:Cancelled', 'NA:Missed', 'INA:Confirmed', 'NA:Completed',
      'IDA:Joined', 'IPA:Joined', 'INA:Joined',
    };

    const instTypes = {
      'LA:Confirmed', 'LA:Cancelled', 'LA:Missed', 'LA:Completed',
      'IMG:Confirmed', 'IMG:Cancelled', 'IMG:Missed', 'IMG:Completed',
    };

    if (profTypes.contains(type)) {
      if (ChimeService.instance.isInCall &&
          (type == 'DA:Completed' ||
              type == 'DA:Cancelled' ||
              type == 'DA:Missed')) {
        await ChimeService.instance.showCallEndDialog(body);
        return;
      }
      if (onNavigate != null) {
        onNavigate!('professional_appointments');
      } else {
        await showLocalNotification(title, body);
      }
    } else if (instTypes.contains(type)) {
      if (onNavigate != null) {
        onNavigate!('institute_appointments');
      } else {
        await showLocalNotification(title, body);
      }
    } else {
      await showLocalNotification(title, body);
    }
  }

  void _handleNotificationTap() {
    final type = AppPreferences.instance.firebaseNotificationType;
    if (type == 'HV:Scheduled') {
      onNavigate?.call('home_care_visits');
    } else {
      onNavigate?.call('professional_appointments');
    }
  }

  Future<void> showLocalNotification(String title, String body) async {
    await _localNotifications.show(
      DateTime.now().millisecondsSinceEpoch ~/ 1000,
      title,
      body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          'My Notification Channel',
          importance: Importance.high,
          priority: Priority.high,
          sound: RawResourceAndroidNotificationSound('custom_sound_notification'),
        ),
        iOS: DarwinNotificationDetails(),
      ),
    );
  }

  void _showAlertPopup(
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

    final formattedDate = DateTimeUtils.epochMillisToNairobi(createdTimestamp);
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
                    title,
                    style: const TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    message,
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
                      child: Text(s.get('lblViewDetails')),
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
