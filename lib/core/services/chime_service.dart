import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../storage/app_preferences.dart';

class ChimeService {
  ChimeService._();
  static final ChimeService instance = ChimeService._();

  static const MethodChannel _channel = MethodChannel('com.evmcare.patient/chime');

  bool isInCall = false;

  /// Launches AWS Chime native call activity on Android using sessionMetadata from `/api/v1/video/join/patient`.
  Future<void> startVideoCallFromSessionMetadata({
    required BuildContext context,
    required Map<String, dynamic> sessionMetadata,
    required String doctorName,
  }) async {
    final attendee = Map<String, dynamic>.from(sessionMetadata['attendee'] ?? {});
    final meeting = Map<String, dynamic>.from(sessionMetadata['meeting'] ?? {});
    final mediaPlacement =
        Map<String, dynamic>.from(meeting['MediaPlacement'] ?? {});

    final prefs = AppPreferences.instance;
    final fullPatientName = '${prefs.firstName} ${prefs.lastName}'.trim();
    final args = {
      'meetingId': meeting['MeetingId']?.toString() ?? '',
      'externalMeetingId': meeting['ExternalMeetingId']?.toString() ?? '',
      'mediaRegion': meeting['MediaRegion']?.toString() ?? '',
      'audioHostUrl': mediaPlacement['AudioHostUrl']?.toString() ?? '',
      'audioFallbackUrl': mediaPlacement['AudioFallbackUrl']?.toString() ?? '',
      'signalingUrl': mediaPlacement['SignalingUrl']?.toString() ?? '',
      'turnControlUrl': mediaPlacement['TurnControlUrl']?.toString() ?? '',
      'attendeeId': attendee['AttendeeId']?.toString() ?? '',
      'joinToken': attendee['JoinToken']?.toString() ?? '',
      'doctorName': doctorName,
      'patientName': fullPatientName.isNotEmpty ? fullPatientName : 'You',
      'token': prefs.token,
    };

    if (Platform.isAndroid) {
      isInCall = true;
      try {
        await _channel.invokeMethod('startVideoCall', args);
      } finally {
        isInCall = false;
      }
    } else {
      if (context.mounted) {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('AWS Chime Video Call'),
            content: Text(
              'Meeting ID: ${args['meetingId']}\nDoctor: $doctorName\n\n'
              'Native AWS Chime SDK call screen is bound on Android; iOS requires AmazonChimeSDK pod integration.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('OK'),
              ),
            ],
          ),
        );
      }
    }
  }

  Future<bool> showCallEndDialog(String? message) async {
    if (!Platform.isAndroid) return false;
    try {
      final res = await _channel.invokeMethod<bool>('showCallEndDialog', {
        'message': message ?? 'Doctor has completed the appointment.',
      });
      if (res == true) isInCall = false;
      return res ?? false;
    } catch (_) {
      return false;
    }
  }
}
