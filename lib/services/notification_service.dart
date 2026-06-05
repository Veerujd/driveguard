import 'dart:typed_data';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:url_launcher/url_launcher.dart';

@pragma('vm:entry-point')
void notificationTapBackground(NotificationResponse notificationResponse) async {
  if (notificationResponse.payload != null) {
    String phoneNumber = notificationResponse.payload!;
    if (notificationResponse.actionId == 'action_call') {
      final Uri uri = Uri(scheme: 'tel', path: phoneNumber);
      await launchUrl(uri);
    } else if (notificationResponse.actionId == 'action_sms') {
      final Uri uri = Uri(scheme: 'sms', path: phoneNumber);
      await launchUrl(uri);
    } else if (notificationResponse.actionId == 'action_whatsapp') {
      final Uri uri = Uri.parse("https://wa.me/$phoneNumber");
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }
}


class NotificationService {
  static final NotificationService instance = NotificationService._init();
  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  NotificationService._init();

  Future<void> initialize() async {
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const InitializationSettings initializationSettings = InitializationSettings(
      android: initializationSettingsAndroid,
    );

    await flutterLocalNotificationsPlugin.initialize(
      initializationSettings,
      onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
      onDidReceiveNotificationResponse: (NotificationResponse response) async {
        // Foreground tap handling (same as background for now)
        notificationTapBackground(response);
      },
    );

    // Create Android Notification Channels
    await _createNotificationChannels();
  }

  Future<void> _createNotificationChannels() async {
    const AndroidNotificationChannel rideServiceChannel = AndroidNotificationChannel(
      'ride_mode_service_channel',
      'Ride Mode Service',
      description: 'Shows status of Ride Detection background service.',
      importance: Importance.low,
      playSound: false,
      enableVibration: false,
    );

    const AndroidNotificationChannel smsRepliesChannel = AndroidNotificationChannel(
      'sms_replies_channel',
      'Auto SMS Replies',
      description: 'Notifications for sent automatic SMS replies.',
      importance: Importance.defaultImportance,
    );

    final AndroidNotificationChannel urgentCallsChannel = AndroidNotificationChannel(
      'urgent_repeated_calls_channel',
      'Urgent Repeated Calls',
      description: 'Alerts when the same number calls repeatedly in Ride Mode.',
      importance: Importance.max,
      playSound: true,
      enableVibration: true,
      vibrationPattern: Int64List.fromList([0, 1000, 500, 1000, 500, 1000, 500, 1000]),
    );

    final androidImplementation = flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

    if (androidImplementation != null) {
      await androidImplementation.createNotificationChannel(rideServiceChannel);
      await androidImplementation.createNotificationChannel(smsRepliesChannel);
      await androidImplementation.createNotificationChannel(urgentCallsChannel);
    }
  }

  Future<void> showOngoingRideNotification({
    required String title,
    required String body,
  }) async {
    const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      'ride_mode_service_channel',
      'Ride Mode Service',
      channelDescription: 'Shows status of Ride Detection background service.',
      importance: Importance.low,
      priority: Priority.low,
      ongoing: true,
      onlyAlertOnce: true,
      showWhen: false,
    );

    const NotificationDetails notificationDetails = NotificationDetails(
      android: androidDetails,
    );

    await flutterLocalNotificationsPlugin.show(
      888, // Foreground service notification ID
      title,
      body,
      notificationDetails,
    );
  }

  Future<void> showSMSAutoReplyNotification(String phoneNumber, {String? contactName}) async {
    String displayName = contactName ?? phoneNumber;
    const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      'sms_replies_channel',
      'Auto SMS Replies',
      channelDescription: 'Notifications for sent automatic SMS replies.',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
      actions: <AndroidNotificationAction>[
        AndroidNotificationAction('action_call', 'Call', showsUserInterface: true),
        AndroidNotificationAction('action_sms', 'Message', showsUserInterface: true),
        AndroidNotificationAction('action_whatsapp', 'WhatsApp', showsUserInterface: true),
      ],
    );

    const NotificationDetails notificationDetails = NotificationDetails(
      android: androidDetails,
    );

    await flutterLocalNotificationsPlugin.show(
      DateTime.now().millisecondsSinceEpoch % 100000,
      'Auto SMS Reply Sent',
      'Replied to $displayName: "I am currently riding my bike..."',
      notificationDetails,
      payload: phoneNumber,
    );
  }

  Future<void> showUrgentCallNotification(String phoneNumber, int count, {String? contactName}) async {
    String displayName = contactName ?? phoneNumber;
    final AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      'urgent_repeated_calls_channel',
      'Urgent Repeated Calls',
      channelDescription: 'Alerts when the same number calls repeatedly in Ride Mode.',
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
      vibrationPattern: Int64List.fromList([0, 1500, 500, 1500, 500, 1500, 500, 1500]),
      fullScreenIntent: true,
      category: AndroidNotificationCategory.alarm,
      actions: <AndroidNotificationAction>[
        AndroidNotificationAction('action_call', 'Call', showsUserInterface: true),
        AndroidNotificationAction('action_sms', 'Message', showsUserInterface: true),
        AndroidNotificationAction('action_whatsapp', 'WhatsApp', showsUserInterface: true),
      ],
    );

    final NotificationDetails notificationDetails = NotificationDetails(
      android: androidDetails,
    );

    await flutterLocalNotificationsPlugin.show(
      999, // Specific notification ID for urgent alerts
      '🚨 EMERGENCY CALL ALERT',
      '$displayName is calling repeatedly ($count calls in last few minutes)!',
      notificationDetails,
      payload: phoneNumber,
    );
  }

  Future<void> cancelRideNotification() async {
    await flutterLocalNotificationsPlugin.cancel(888);
  }
}
