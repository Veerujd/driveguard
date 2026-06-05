import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:flutter_background_service_android/flutter_background_service_android.dart';
import 'package:geolocator/geolocator.dart';
import 'package:local_telephony/local_telephony.dart';
import 'package:personalproxy/helpers/database_helper.dart';
import 'package:personalproxy/services/notification_service.dart';
import 'package:personalproxy/services/contact_service.dart';
import 'package:flutter_tts/flutter_tts.dart';

Future<void> initializeBackgroundService() async {
  final service = FlutterBackgroundService();

  // Create notification channel for service if not done
  await NotificationService.instance.initialize();

  await service.configure(
    androidConfiguration: AndroidConfiguration(
      onStart: onStart,
      autoStart: false,
      isForegroundMode: true,
      notificationChannelId: 'ride_mode_service_channel',
      initialNotificationTitle: 'Smart Assistant',
      initialNotificationContent: 'Service running in background',
      foregroundServiceNotificationId: 888,
    ),
    iosConfiguration: IosConfiguration(
      autoStart: true,
      onForeground: onStart,
      onBackground: onIosBackground,
    ),
  );

  // Do not start service here. We will start it manually when permissions are granted.
  // await service.startService();
}

@pragma('vm:entry-point')
Future<bool> onIosBackground(ServiceInstance service) async {
  return true;
}

@pragma('vm:entry-point')
void onStart(ServiceInstance service) async {
  WidgetsFlutterBinding.ensureInitialized();

  if (service is AndroidServiceInstance) {
    service.setAsForegroundService();
    
    service.on('setAsForeground').listen((event) {
      service.setAsForegroundService();
    });

    service.on('setAsBackground').listen((event) {
      service.setAsBackgroundService();
    });
  }

  // Initialize notifications inside isolate
  await NotificationService.instance.initialize();
  final FlutterTts tts = FlutterTts();

  service.on('stopService').listen((event) async {
    await NotificationService.instance.cancelRideNotification();
    service.stopSelf();
  });

  // Keep track of active subscriptions
  StreamSubscription<Position>? positionSubscription;
  Timer? rideStopTimer;
  final db = DatabaseHelper.instance;

  bool isAppForeground = true;

  Future<void> updateServiceNotification(double speed, String? activeMode) async {
    if (activeMode != null || isAppForeground) {
      if (service is AndroidServiceInstance) {
        service.setAsForegroundService();
      }
      if (activeMode != null) {
        await NotificationService.instance.showOngoingRideNotification(
          title: '$activeMode Mode ACTIVE',
          body: activeMode == 'Ride' ? 'Speed: ${speed.toStringAsFixed(1)} km/h.' : 'Automated handling enabled.',
        );
      } else {
        await NotificationService.instance.showOngoingRideNotification(
          title: 'PersonalProxy',
          body: 'Background assistant is active and monitoring.',
        );
      }
    } else {
      if (service is AndroidServiceInstance) {
        service.setAsBackgroundService();
      }
      await NotificationService.instance.cancelRideNotification();
    }
  }

  Future<void> handleTTS(String message) async {
    final settings = await db.getSettings();
    if (settings['tts_enabled'] == 1) {
      await tts.speak(message);
    }
  }

  // Periodic check for scheduled modes
  Timer.periodic(const Duration(minutes: 1), (timer) async {
    final String? activeMode = await db.getActiveMode();
    await updateServiceNotification(0.0, activeMode);
  });

  // Call Listening Logic
  LocalTelephony.setOnCallIncoming((String? phoneNumber) async {
    if (phoneNumber == null || phoneNumber.isEmpty) return;

    final String? activeMode = await db.getActiveMode();
    if (activeMode == null) return; // No mode active, do nothing

    final customCommands = await DatabaseHelper.instance.getCustomVoiceCommands(); // Unused here, but to avoid unused warning in DB

    final isPriority = await db.isPriorityContact(phoneNumber);

    if (activeMode == 'Emergency') {
      // Ring loud, announce
      await handleTTS('Emergency mode active. Incoming call from $phoneNumber.');
      // Do not silence or reject
      return;
    }

    if (activeMode == 'Work' || activeMode == 'Meeting' || activeMode == 'Ride') {
      if (isPriority) {
        await handleTTS('Priority call from $phoneNumber.');
        // Allow to ring
        return;
      }
    }

    // Sleep mode special rule: even priority might be silent unless emergency repeated call
    // But for simplicity, let's treat Sleep mode similar but with different message.

    // Silence the call
    bool rejected = false;
    try {
      rejected = await LocalTelephony.rejectCall();
    } catch (_) {
      rejected = false;
    }

    if (!rejected) {
      await LocalTelephony.silenceCall();
    }

    // Process DB Call History & Alerts
    final int intervalMinutes = await db.getRepeatedCallInterval();
    final String smsMessage = await db.getMessageForMode(activeMode);
    
    int recentCount = await db.getRecentCallCount(phoneNumber, intervalMinutes);
    
    String? contactName = await ContactService.getContactName(phoneNumber);
    
    // Always log the call and send the auto-reply SMS
    await db.addCallLog(phoneNumber, null, activeMode);
    await LocalTelephony.sendSMS(phoneNumber, smsMessage);
    
    if (recentCount == 0) {
      // New call
      await NotificationService.instance.showSMSAutoReplyNotification(phoneNumber, contactName: contactName);
    } else {
      // Repeated call within window
      await NotificationService.instance.showUrgentCallNotification(phoneNumber, recentCount + 1, contactName: contactName);
      await handleTTS('Urgent repeated call from ${contactName ?? phoneNumber}.');
    }

    // Broadcast log update event to UI
    service.invoke('call_logs_updated');
  });

  // GPS Speed Monitor (Mostly for Ride Mode and Destinations)
  void stopLocationTracking() {
    positionSubscription?.cancel();
    positionSubscription = null;
    service.invoke('speed_update', {'speed': 0.0});
  }

  void startLocationTracking() {
    if (positionSubscription != null) return;
    
    positionSubscription = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10,
      ),
    ).listen((Position position) async {
      if (position.accuracy > 25.0) return;

      double speedKmh = position.speed * 3.6; // m/s to km/h
      final String? activeMode = await db.getActiveMode();

      // Broadcast current speed to UI
      service.invoke('speed_update', {'speed': speedKmh});

      if (activeMode == 'Ride') {
        await updateServiceNotification(speedKmh, activeMode);
        
        // Destination Tracking Logic
        final activeDest = await db.getActiveDestination();
        if (activeDest != null) {
          double dist = Geolocator.distanceBetween(
            position.latitude, position.longitude,
            activeDest['latitude'] as double, activeDest['longitude'] as double
          );
          if (dist <= 500) {
            // Reached destination!
            await db.markDestinationReached(activeDest['id'] as int);
            await handleTTS('You have reached your destination.');
            
            // Notify unnotified ride logs
            final logs = await db.getUnnotifiedRideLogs();
            List<int> notifiedIds = [];
            for (var log in logs) {
              await LocalTelephony.sendSMS(log['phone_number'] as String, 'He reached destination now. You can call him.');
              notifiedIds.add(log['id'] as int);
            }
            if (notifiedIds.isNotEmpty) {
              await db.markLogsAsNotified(notifiedIds);
            }

            // Disable Ride Mode
            await db.setActiveMode('None');
            service.invoke('mode_changed');
            await updateServiceNotification(speedKmh, null);
            stopLocationTracking();
          }
        }
      }
    }, onError: (e) {
      service.invoke('error', {'message': e.toString()});
    });
  }

  // Initial check
  final initialMode = await db.getActiveMode();
  if (initialMode == 'Ride') {
    startLocationTracking();
  }

  // Listen to mode adjustments from UI to toggle location tracking
  service.on('mode_changed').listen((event) async {
    final String? activeMode = await db.getActiveMode();
    if (activeMode == 'Ride') {
      startLocationTracking();
    } else {
      stopLocationTracking();
    }
    await updateServiceNotification(0.0, activeMode);
  });

  // Listen to setting adjustments from UI
  service.on('settings_changed').listen((event) async {
    final String? activeMode = await db.getActiveMode();
    await updateServiceNotification(0.0, activeMode);
  });

  // Listen to app lifecycle to toggle notification visibility
  service.on('app_foreground').listen((event) async {
    isAppForeground = true;
    final String? activeMode = await db.getActiveMode();
    await updateServiceNotification(0.0, activeMode);
  });

  service.on('app_background').listen((event) async {
    isAppForeground = false;
    final String? activeMode = await db.getActiveMode();
    await updateServiceNotification(0.0, activeMode);
  });
}
