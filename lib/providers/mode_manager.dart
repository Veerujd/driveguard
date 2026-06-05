import 'package:flutter/foundation.dart';
import 'package:personalproxy/helpers/database_helper.dart';
import 'package:personalproxy/services/quick_toggle_service.dart';

class ModeManager extends ChangeNotifier {
  String? _activeMode;
  bool _isLoading = true;

  String? get activeMode => _activeMode;
  bool get isLoading => _isLoading;

  ModeManager() {
    _init();
  }

  Future<void> _init() async {
    await loadActiveMode();
  }

  Future<void> loadActiveMode() async {
    _isLoading = true;
    notifyListeners();

    _activeMode = await DatabaseHelper.instance.getActiveMode();

    _isLoading = false;
    notifyListeners();
    
    // Sync state with Android Native Widget
    QuickToggleService.updateWidgetState(_activeMode == 'Ride');
  }

  Future<void> setActiveMode(String modeName) async {
    await DatabaseHelper.instance.setActiveMode(modeName);
    await loadActiveMode();
  }

  Future<void> setModeSchedule(String modeName, String? startTime, String? endTime) async {
    await DatabaseHelper.instance.setModeSchedule(modeName, startTime, endTime);
    await loadActiveMode();
  }

  bool isModeActive(String modeName) {
    return _activeMode == modeName;
  }

  Future<void> resetEverything() async {
    await DatabaseHelper.instance.clearAllSchedules();
    await DatabaseHelper.instance.setActiveMode('None');
    await loadActiveMode();
  }
}
