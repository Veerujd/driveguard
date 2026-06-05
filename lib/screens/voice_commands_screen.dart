import 'package:flutter/material.dart';
import 'package:personalproxy/helpers/database_helper.dart';
import 'package:personalproxy/widgets/luxury_background.dart';
import 'package:personalproxy/widgets/luxury_card.dart';
import 'package:personalproxy/widgets/ad_banner.dart';
import 'package:provider/provider.dart';
import 'package:personalproxy/providers/mode_manager.dart';

class VoiceCommandsScreen extends StatefulWidget {
  const VoiceCommandsScreen({super.key});

  @override
  State<VoiceCommandsScreen> createState() => _VoiceCommandsScreenState();
}

class _VoiceCommandsScreenState extends State<VoiceCommandsScreen> {
  List<Map<String, dynamic>> _commands = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadCommands();
  }

  Future<void> _loadCommands() async {
    setState(() => _isLoading = true);
    final commands = await DatabaseHelper.instance.getCustomVoiceCommands();
    setState(() {
      _commands = commands;
      _isLoading = false;
    });
  }

  Future<void> _deleteCommand(int id) async {
    await DatabaseHelper.instance.deleteCustomVoiceCommand(id);
    _loadCommands();
  }

  void _showAddCommandDialog() {
    final phraseController = TextEditingController();
    String selectedAction = 'Activate';
    String selectedMode = 'Ride';

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
              ),
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
                left: 24,
                right: 24,
                top: 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Add Custom Voice Command', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF1D263B), fontFamily: 'serif')),
                  const SizedBox(height: 16),
                  TextField(
                    controller: phraseController,
                    style: const TextStyle(color: Color(0xFF1D263B)),
                    decoration: InputDecoration(
                      labelText: 'Custom Phrase (e.g. "Start driving")',
                      labelStyle: const TextStyle(color: Color(0xFF707070)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFFE0E0E0))),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFF1D263B))),
                    ),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    value: selectedAction,
                    dropdownColor: Colors.white,
                    style: const TextStyle(color: Color(0xFF1D263B)),
                    decoration: InputDecoration(
                      labelText: 'Action',
                      labelStyle: const TextStyle(color: Color(0xFF707070)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFFE0E0E0))),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFF1D263B))),
                    ),
                    items: ['Activate', 'Deactivate'].map((e) {
                      return DropdownMenuItem(value: e, child: Text(e));
                    }).toList(),
                    onChanged: (val) {
                      setModalState(() {
                        selectedAction = val!;
                      });
                    },
                  ),
                  const SizedBox(height: 16),
                  if (selectedAction == 'Activate')
                    DropdownButtonFormField<String>(
                      value: selectedMode,
                      dropdownColor: Colors.white,
                      style: const TextStyle(color: Color(0xFF1D263B)),
                      decoration: InputDecoration(
                        labelText: 'Target Mode',
                        labelStyle: const TextStyle(color: Color(0xFF707070)),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFFE0E0E0))),
                        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFF1D263B))),
                      ),
                      items: ['Ride', 'Meeting', 'Work', 'Sleep', 'Emergency'].map((e) {
                        return DropdownMenuItem(value: e, child: Text(e));
                      }).toList(),
                      onChanged: (val) {
                        setModalState(() {
                          selectedMode = val!;
                        });
                      },
                    ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () async {
                        if (phraseController.text.isNotEmpty) {
                          await DatabaseHelper.instance.addCustomVoiceCommand(
                            phraseController.text,
                            selectedAction,
                            selectedAction == 'Activate' ? selectedMode : 'None',
                          );
                          if (mounted) Navigator.pop(ctx);
                          _loadCommands();
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1D263B),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                      ),
                      child: const Text('Save Command', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            );
          }
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvoked: (didPop) {
        if (didPop) return;
        final activeMode = context.read<ModeManager>().activeMode;
        AdManager.showInterstitialAd(activeMode, () {
          if (context.mounted) Navigator.pop(context);
        });
      },
      child: LuxuryBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: const Text(
            'VOICE COMMANDS',
            style: TextStyle(
              color: Color(0xFF1D263B),
              fontSize: 18,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.5,
              fontFamily: 'serif',
            ),
          ),
          iconTheme: const IconThemeData(color: Color(0xFF1D263B)),
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator(valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFD2B48C))))
            : _commands.isEmpty
              ? _buildEmptyState()
              : ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: _commands.length,
                          itemBuilder: (context, index) {
                            final cmd = _commands[index];
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: LuxuryCard(
                                padding: EdgeInsets.zero,
                                borderRadius: 24,
                                child: ListTile(
                                  contentPadding: const EdgeInsets.all(16),
                                  leading: Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFD2B48C).withOpacity(0.2),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(Icons.record_voice_over, color: Color(0xFFD2B48C)),
                                  ),
                                  title: Text(
                                    '"${cmd['phrase']}"',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF1D263B)),
                                  ),
                                  subtitle: Padding(
                                    padding: const EdgeInsets.only(top: 8.0),
                                    child: Text(
                                      cmd['action_type'] == 'Activate' 
                                          ? 'Activates ${cmd['target_mode']} Mode' 
                                          : 'Deactivates Protection Mode',
                                      style: const TextStyle(color: Color(0xFF707070)),
                                    ),
                                  ),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.delete, color: Colors.redAccent),
                                    onPressed: () => _deleteCommand(cmd['id'] as int),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
        floatingActionButton: FloatingActionButton(
          onPressed: _showAddCommandDialog,
          backgroundColor: const Color(0xFF1D263B),
          child: const Icon(Icons.add, color: Colors.white),
        ),
        bottomNavigationBar: const AdBannerWidget(activeMode: null),
      ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.mic_off, size: 64, color: Color(0xFFD2B48C)),
          const SizedBox(height: 16),
          const Text(
            'No Custom Commands',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF1D263B)),
          ),
          const SizedBox(height: 8),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 40),
            child: Text(
              'Tap the + button to map your own phrases to app actions.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFF707070)),
            ),
          ),
        ],
      ),
    );
  }
}
