import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:personalproxy/providers/mode_manager.dart';
import 'package:personalproxy/helpers/database_helper.dart';
import 'package:personalproxy/services/quick_toggle_service.dart';
import 'package:personalproxy/helpers/user_guide_helper.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:personalproxy/widgets/luxury_background.dart';
import 'package:personalproxy/widgets/luxury_card.dart';
import 'package:personalproxy/widgets/ad_banner.dart';

class ModeDetailsScreen extends StatefulWidget {
  final String modeName;
  final IconData modeIcon;
  final Color modeColor;

  const ModeDetailsScreen({
    super.key,
    required this.modeName,
    required this.modeIcon,
    required this.modeColor,
  });

  @override
  State<ModeDetailsScreen> createState() => _ModeDetailsScreenState();
}

class _ModeDetailsScreenState extends State<ModeDetailsScreen> {
  final TextEditingController _messageController = TextEditingController();
  bool _isLoading = true;
  String? _startTime;
  String? _endTime;

  @override
  void initState() {
    super.initState();
    _loadModeData();
    
    WidgetsBinding.instance.addPostFrameCallback((_) {
      UserGuideHelper.showGuideIfFirstTime(
        context: context,
        featureKey: 'modes',
        title: 'Protection Modes',
        description: 'Turn on a mode to automatically reply to incoming calls. You can also set a schedule so it activates automatically!',
        icon: Icons.shield,
      );
    });
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _loadModeData() async {
    setState(() => _isLoading = true);

    // Load auto-reply message
    if (widget.modeName != 'Emergency') {
      final msg = await DatabaseHelper.instance.getMessageForMode(widget.modeName);
      _messageController.text = msg;
    }

    // Load schedule
    final allModes = await DatabaseHelper.instance.getAllModes();
    final modeData = allModes.firstWhere(
      (m) => m['mode_name'] == widget.modeName,
      orElse: () => {},
    );

    if (modeData.isNotEmpty) {
      _startTime = modeData['start_time'] as String?;
      _endTime = modeData['end_time'] as String?;
    }

    setState(() => _isLoading = false);
  }

  Future<void> _saveMessage() async {
    if (widget.modeName == 'Emergency') return;
    
    await DatabaseHelper.instance.updateMessageForMode(
      widget.modeName, 
      _messageController.text.trim(),
    );
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Auto-reply message updated successfully!')),
      );
    }
  }

  Future<void> _toggleActivation(bool newValue, ModeManager modeManager) async {
    if (newValue) {
      await modeManager.setActiveMode(widget.modeName);
    } else {
      await modeManager.setModeSchedule(widget.modeName, null, null);
      await modeManager.setActiveMode('None');
    }
    FlutterBackgroundService().invoke('settings_changed');
  }

  Future<void> _selectTime(bool isStart) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );

    if (picked != null) {
      final timeStr = '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
      setState(() {
        if (isStart) {
          _startTime = timeStr;
        } else {
          _endTime = timeStr;
        }
      });
      _saveSchedule();
    }
  }

  Future<void> _saveSchedule() async {
    if (_startTime != null && _endTime != null) {
      await context.read<ModeManager>().setModeSchedule(widget.modeName, _startTime, _endTime);
      FlutterBackgroundService().invoke('settings_changed');
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${widget.modeName} Mode scheduled: $_startTime to $_endTime')),
        );
      }
    }
  }

  Future<void> _clearSchedule() async {
    await context.read<ModeManager>().setModeSchedule(widget.modeName, null, null);
    FlutterBackgroundService().invoke('settings_changed');
    setState(() {
      _startTime = null;
      _endTime = null;
    });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Schedule cleared for ${widget.modeName} Mode')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final modeManager = context.watch<ModeManager>();
    final isActive = modeManager.activeMode == widget.modeName;

    return LuxuryBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: Text(
            '${widget.modeName.toUpperCase()} MODE',
            style: const TextStyle(
              fontSize: 18,
              color: Color(0xFF1D263B),
              fontWeight: FontWeight.w900,
              fontFamily: 'serif',
            ),
          ),
          iconTheme: const IconThemeData(color: Color(0xFF1D263B)),
        ),
        bottomNavigationBar: AdBannerWidget(activeMode: modeManager.activeMode),
      body: _isLoading 
        ? const Center(child: CircularProgressIndicator())
        : SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(),
                const SizedBox(height: 30),
                _buildActivationCard(isActive, modeManager),
                const SizedBox(height: 16),
                _buildQuickToggleActions(),
                const SizedBox(height: 20),
                if (widget.modeName != 'Emergency' && widget.modeName != 'Ride') _buildScheduleCard(),
                const SizedBox(height: 20),
                if (widget.modeName != 'Emergency') _buildMessageCard(),
              ].animate(interval: 50.ms).fade(duration: 400.ms, curve: Curves.easeOut).slideY(begin: 0.1, duration: 400.ms, curve: Curves.easeOut),
            ),
          ),
      ),
    );
  }

  Widget _buildHeader() {
    return Center(
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: widget.modeColor.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(widget.modeIcon, size: 64, color: widget.modeColor),
          ),
          const SizedBox(height: 16),
          Text(
            widget.modeName,
            style: const TextStyle(
              fontSize: 24,
              color: Color(0xFF1D263B),
              fontWeight: FontWeight.w900,
              fontFamily: 'serif',
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Configure settings for ${widget.modeName} mode',
            style: const TextStyle(color: Color(0xFF707070), fontSize: 14),
          ),
        ],
      ),
    );
  }

  Widget _buildActivationCard(bool isActive, ModeManager modeManager) {
    return _buildCard(
      title: 'Activation',
      icon: Icons.power_settings_new,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isActive ? 'Currently Active' : 'Currently Inactive',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: isActive ? const Color(0xFFD2B48C) : const Color(0xFF707070),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isActive 
                    ? 'This mode is actively monitoring and auto-replying.'
                    : 'Turn on to activate this mode manually.',
                  style: const TextStyle(fontSize: 12, color: Color(0xFF707070)),
                ),
              ],
            ),
          ),
          Switch(
            value: isActive,
            activeColor: const Color(0xFFD2B48C),
            onChanged: (val) => _toggleActivation(val, modeManager),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickToggleActions() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        TextButton.icon(
          onPressed: () async {
            bool success = await QuickToggleService.requestPinShortcut();
            if (mounted && !success) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Failed or unsupported on this device.'))
              );
            }
          },
          icon: const Icon(Icons.add_to_home_screen, size: 16, color: Color(0xFF1D263B)),
          label: const Text('Add Home Widget', style: TextStyle(fontSize: 12, color: Color(0xFF1D263B))),
        ),
        TextButton.icon(
          onPressed: () async {
            bool success = await QuickToggleService.requestAddTileService();
            if (mounted && !success) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Failed or unsupported on this device.'))
              );
            }
          },
          icon: const Icon(Icons.settings_system_daydream, size: 16, color: Color(0xFF1D263B)),
          label: const Text('Add Settings Tile', style: TextStyle(fontSize: 12, color: Color(0xFF1D263B))),
        ),
      ],
    );
  }

  Widget _buildScheduleCard() {
    final hasSchedule = _startTime != null && _endTime != null;

    return _buildCard(
      title: 'Schedule',
      icon: Icons.schedule,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Automatically activate this mode during specific times.',
            style: const TextStyle(fontSize: 13, color: Color(0xFF707070)),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _buildTimePickerBox('Start Time', _startTime, () => _selectTime(true)),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _buildTimePickerBox('End Time', _endTime, () => _selectTime(false)),
              ),
            ],
          ),
          if (hasSchedule) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _clearSchedule,
                icon: const Icon(Icons.clear, color: Colors.redAccent),
                label: const Text('Clear Schedule', style: TextStyle(color: Colors.redAccent)),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Colors.redAccent),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ]
        ],
      ),
    );
  }

  Widget _buildTimePickerBox(String label, String? time, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
        decoration: BoxDecoration(
          color: Colors.transparent,
          border: Border.all(color: const Color(0xFFE0E0E0)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(label, style: const TextStyle(fontSize: 12, color: Color(0xFF707070))),
            const SizedBox(height: 8),
            Text(
              time ?? '--:--',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF1D263B)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageCard() {
    return _buildCard(
      title: 'Auto-Reply Message',
      icon: Icons.message,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Sent automatically to incoming callers.',
            style: const TextStyle(fontSize: 13, color: Color(0xFF707070)),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _messageController,
            maxLines: 3,
            style: const TextStyle(color: Color(0xFF1D263B)),
            decoration: InputDecoration(
              hintText: 'Enter your custom message...',
              hintStyle: const TextStyle(color: Color(0xFF707070)),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: Color(0xFFE0E0E0), width: 1.5),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: Color(0xFFE0E0E0), width: 1.5),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: Color(0xFF1D263B), width: 2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _saveMessage,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1D263B),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Save Message', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCard({required String title, required IconData icon, required Widget child}) {
    return LuxuryCard(
      padding: const EdgeInsets.all(20),
      borderRadius: 30,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: const Color(0xFFD2B48C), size: 24),
              const SizedBox(width: 12),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  color: Color(0xFF1D263B),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}
