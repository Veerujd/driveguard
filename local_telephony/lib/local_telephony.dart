import 'package:flutter/services.dart';

class LocalTelephony {
  static const MethodChannel _channel = MethodChannel('local_telephony');
  
  static void Function(String? phoneNumber)? _onCallIncoming;

  /// Sets a callback to be invoked when an incoming call is received.
  static void setOnCallIncoming(void Function(String? phoneNumber)? callback) {
    _onCallIncoming = callback;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onCallIncoming') {
        final String? number = call.arguments['number'];
        if (_onCallIncoming != null) {
          _onCallIncoming!(number);
        }
      }
    });
  }

  /// Silences the ringer for the current call.
  static Future<bool> silenceCall() async {
    try {
      final bool? result = await _channel.invokeMethod<bool>('silenceCall');
      return result ?? false;
    } on PlatformException catch (_) {
      return false;
    }
  }

  /// Rejects (ends) the incoming call.
  /// Requires ANSWER_PHONE_CALLS permission on Android.
  static Future<bool> rejectCall() async {
    try {
      final bool? result = await _channel.invokeMethod<bool>('rejectCall');
      return result ?? false;
    } on PlatformException catch (_) {
      return false;
    }
  }

  /// Sends an SMS directly without user interaction.
  /// Requires SEND_SMS permission on Android.
  static Future<bool> sendSMS(String phoneNumber, String message) async {
    try {
      final bool? result = await _channel.invokeMethod<bool>('sendSMS', {
        'phoneNumber': phoneNumber,
        'message': message,
      });
      return result ?? false;
    } on PlatformException catch (_) {
      return false;
    }
  }
}
