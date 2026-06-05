import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:personalproxy/providers/mode_manager.dart';
import 'package:personalproxy/services/voice_assistant_service.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:permission_handler/permission_handler.dart';

class VoiceAssistantSheet extends StatefulWidget {
  const VoiceAssistantSheet({super.key});

  @override
  State<VoiceAssistantSheet> createState() => _VoiceAssistantSheetState();
}

class _VoiceAssistantSheetState extends State<VoiceAssistantSheet> {
  final VoiceAssistantService _voiceService = VoiceAssistantService();
  String _recognizedText = "Tap the microphone and start speaking...";
  String _feedbackMessage = "";
  bool _isListening = false;
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    _initSpeech();
  }

  Future<void> _initSpeech() async {
    final status = await Permission.microphone.request();
    if (status.isGranted) {
      await _voiceService.initialize();
    } else {
      setState(() {
        _recognizedText = "Microphone permission is required.";
      });
    }
  }

  void _startListening() {
    setState(() {
      _isListening = true;
      _recognizedText = "Listening...";
      _feedbackMessage = "";
    });

    _voiceService.startListening((text) {
      setState(() {
        _recognizedText = text;
      });
    });
  }

  void _stopListening() async {
    _voiceService.stopListening();
    setState(() {
      _isListening = false;
      _isProcessing = true;
    });

    // Wait a brief moment for the final speech result callback to update text
    await Future.delayed(const Duration(milliseconds: 500));

    // Process the final recognized text
    if (_recognizedText.isNotEmpty && _recognizedText != "Listening...") {
      final modeManager = context.read<ModeManager>();
      final feedback = await _voiceService.processCommand(_recognizedText, modeManager);
      setState(() {
        _feedbackMessage = feedback;
        _isProcessing = false;
      });
    } else {
      setState(() {
        _isProcessing = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 4,
            margin: const EdgeInsets.only(bottom: 24),
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const Text(
            'Smart Voice Assistant',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 24),
          
          // Transcription Text
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Text(
              _recognizedText,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                color: _isListening ? Colors.blueAccent : Colors.blueGrey,
                fontStyle: _isListening ? FontStyle.italic : FontStyle.normal,
              ),
            ),
          ),
          
          // Feedback Message (Result)
          if (_feedbackMessage.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _feedbackMessage.contains('Sorry') ? Colors.orangeAccent.withOpacity(0.1) : Colors.greenAccent.withOpacity(0.1),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                _feedbackMessage,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: _feedbackMessage.contains('Sorry') ? Colors.orange.shade800 : Colors.green.shade800,
                ),
              ),
            ).animate().fade(duration: 300.ms).slideY(begin: 0.1),
          ],

          const SizedBox(height: 32),

          // Microphone Button
          GestureDetector(
            onTapDown: (_) => _startListening(),
            onTapUp: (_) => _stopListening(),
            onTapCancel: () => _stopListening(),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: _isListening ? 90 : 80,
              height: _isListening ? 90 : 80,
              decoration: BoxDecoration(
                color: _isListening ? Colors.redAccent : const Color(0xFF1D263B),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: (_isListening ? Colors.redAccent : const Color(0xFF1D263B)).withOpacity(0.3),
                    blurRadius: _isListening ? 20 : 10,
                    spreadRadius: _isListening ? 5 : 2,
                  )
                ],
              ),
              child: _isProcessing 
                ? const Padding(
                    padding: EdgeInsets.all(24.0),
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3),
                  )
                : Icon(
                    _isListening ? Icons.mic : Icons.mic_none,
                    color: Colors.white,
                    size: 40,
                  ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            _isListening ? 'Release to process...' : 'Hold to speak',
            style: TextStyle(
              color: Colors.blueGrey.shade400,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
