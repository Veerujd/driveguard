import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:personalproxy/providers/mode_manager.dart';
import 'package:personalproxy/helpers/database_helper.dart';

class VoiceAssistantService {
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _isInitialized = false;

  Future<bool> initialize() async {
    if (!_isInitialized) {
      _isInitialized = await _speech.initialize(
        onError: (val) => print('Speech Error: ${val.errorMsg}'),
        onStatus: (val) => print('Speech Status: $val'),
      );
    }
    return _isInitialized;
  }

  void startListening(Function(String) onResult) {
    if (_isInitialized) {
      _speech.listen(
        onResult: (val) => onResult(val.recognizedWords),
        cancelOnError: true,
      );
    }
  }

  void stopListening() {
    if (_isInitialized) {
      _speech.stop();
    }
  }

  bool get isListening => _speech.isListening;

  /// Parses the recognized text and executes the corresponding action.
  /// Returns a feedback string to display to the user.
  Future<String> processCommand(String text, ModeManager modeManager) async {
    final lowerText = text.toLowerCase().replaceAll(RegExp(r'[^\w\s]'), '').trim();

    // 0. Check Custom Voice Commands First
    final customCommands = await DatabaseHelper.instance.getCustomVoiceCommands();
    for (var cmd in customCommands) {
      final phrase = (cmd['phrase'] as String).toLowerCase().replaceAll(RegExp(r'[^\w\s]'), '').trim();
      if (phrase == lowerText) {
        final actionType = cmd['action_type'] as String;
        final targetMode = cmd['target_mode'] as String;

        if (actionType == 'Activate') {
          if (modeManager.isModeActive(targetMode)) {
            return "$targetMode mode is already active.";
          }
          await modeManager.setActiveMode(targetMode);
          return "Custom Command: $targetMode mode activated.";
        } else if (actionType == 'Deactivate') {
          if (modeManager.activeMode == 'None' || modeManager.activeMode == null) {
            return "No mode is currently active.";
          }
          await modeManager.setActiveMode('None');
          return "Custom Command: Protection mode deactivated.";
        }
      }
    }

    // 1. Activate Mode
    // e.g. "activate ride mode" or "turn on meeting mode"
    final activateMatch = RegExp(r'(?:activate|turn on) (ride|meeting|work|sleep|emergency) mode').firstMatch(lowerText);
    if (activateMatch != null) {
      final mode = _capitalize(activateMatch.group(1)!);
      if (modeManager.isModeActive(mode)) {
        return "$mode mode is already active.";
      }
      await modeManager.setActiveMode(mode);
      return "$mode mode activated.";
    }

    // 2. Deactivate Mode
    // e.g. "deactivate mode" or "turn off mode"
    if (lowerText.contains("deactivate mode") || lowerText.contains("turn off mode")) {
      if (modeManager.activeMode == 'None' || modeManager.activeMode == null) {
        return "No mode is currently active.";
      }
      await modeManager.setActiveMode('None');
      return "Protection mode deactivated.";
    }

    // 3. Schedule Mode
    // e.g. "schedule meeting mode from 10:00 to 12:00"
    final scheduleMatch = RegExp(r'schedule (ride|meeting|work|sleep|emergency) mode from (\d{1,2}[:.]\d{2}) to (\d{1,2}[:.]\d{2})').firstMatch(lowerText);
    if (scheduleMatch != null) {
      final mode = _capitalize(scheduleMatch.group(1)!);
      String startTime = scheduleMatch.group(2)!.replaceAll('.', ':');
      String endTime = scheduleMatch.group(3)!.replaceAll('.', ':');
      
      // Ensure HH:MM format
      startTime = _formatTime(startTime);
      endTime = _formatTime(endTime);

      await modeManager.setModeSchedule(mode, startTime, endTime);
      return "$mode mode scheduled from $startTime to $endTime.";
    }

    // 4. Set Auto-Reply Message
    // e.g. "set auto reply for ride mode to i am busy right now"
    final messageMatch = RegExp(r'set (?:auto reply|message) for (ride|meeting|work|sleep|emergency) mode to (.+)').firstMatch(lowerText);
    if (messageMatch != null) {
      final mode = _capitalize(messageMatch.group(1)!);
      final message = messageMatch.group(2)!.trim();
      // Capitalize first letter of message
      final formattedMessage = message.isNotEmpty ? '${message[0].toUpperCase()}${message.substring(1)}' : '';
      
      await DatabaseHelper.instance.updateMessageForMode(mode, formattedMessage);
      return "Auto reply for $mode mode updated to:\n'$formattedMessage'";
    }

    return "Sorry, I didn't understand that command. Please try again.";
  }

  String _capitalize(String text) {
    if (text.isEmpty) return text;
    return '${text[0].toUpperCase()}${text.substring(1)}';
  }

  String _formatTime(String time) {
    final parts = time.split(':');
    if (parts.length != 2) return time;
    final hour = parts[0].padLeft(2, '0');
    final min = parts[1].padLeft(2, '0');
    return '$hour:$min';
  }
}
