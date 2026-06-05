import 'package:flutter/services.dart';
import 'package:personalproxy/helpers/database_helper.dart';
import 'package:flutter_background_service/flutter_background_service.dart';

class QuickToggleService {
  static const MethodChannel _channel = MethodChannel('com.personalproxy.app/quick_toggles');

  /// Requests the OS to prompt the user to pin the Ride Mode toggle to the home screen (Android 8.0+)
  static Future<bool> requestPinShortcut() async {
    try {
      final bool result = await _channel.invokeMethod('requestPinShortcut');
      return result;
    } on PlatformException catch (e) {
      print("Failed to request pin shortcut: '${e.message}'.");
      return false;
    }
  }

  /// Requests the OS to prompt the user to add the Quick Settings Tile (Android 13+)
  static Future<bool> requestAddTileService() async {
    try {
      final bool result = await _channel.invokeMethod('requestAddTileService');
      return result;
    } on PlatformException catch (e) {
      print("Failed to request add tile service: '${e.message}'.");
      return false;
    }
  }

  static Future<void> updateWidgetState(bool isRideModeActive) async {
    try {
      await _channel.invokeMethod('updateWidgetState', {'isActive': isRideModeActive});
    } on PlatformException catch (e) {
      print("Failed to update widget state: '${e.message}'.");
    }
  }

  /// Initializes the MethodCallHandler to listen for incoming intents from Quick Toggles
  static void initialize() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'toggleRideMode') {
        final db = DatabaseHelper.instance;
        final currentMode = await db.getActiveMode();
        final newMode = (currentMode == 'Ride') ? 'None' : 'Ride';
        await db.setActiveMode(newMode);
        
        // Notify Background Service
        final service = FlutterBackgroundService();
        service.invoke('mode_changed');
      }
    });
  }
}
