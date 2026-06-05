import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:personalproxy/helpers/database_helper.dart';
import 'package:personalproxy/widgets/ad_banner.dart';
import 'package:personalproxy/screens/voice_commands_screen.dart';
import 'package:personalproxy/screens/release_notes_screen.dart';
import 'package:personalproxy/screens/login_screen.dart';
import 'package:personalproxy/widgets/luxury_background.dart';
import 'package:personalproxy/widgets/luxury_card.dart';


class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _smsController = TextEditingController();
  final _profileNameController = TextEditingController();
  final _profileMobileController = TextEditingController();

  int _repeatedInterval = 3;
  bool _ttsEnabled = true;

  // Permission states
  bool _permissionPhone = false;
  bool _permissionCallLog = false;
  bool _permissionSms = false;
  bool _permissionLocation = false;
  bool _permissionNotification = false;
  bool _permissionContacts = false;

  // Lifecycle listener to refresh permissions when returning from App Settings
  late final AppLifecycleListener _lifecycleListener;

  @override
  void initState() {
    super.initState();
    _loadSettings();
    _checkPermissions();

    // Re-check permissions whenever the app is resumed (e.g. user returns
    // from Android App Settings after granting or revoking a permission).
    _lifecycleListener = AppLifecycleListener(
      onResume: () => _checkPermissions(),
    );
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    _smsController.dispose();
    _profileNameController.dispose();
    _profileMobileController.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    final db = DatabaseHelper.instance;
    final settings = await db.getSettings();
    final profile = await db.getUserProfile();

    setState(() {
      _repeatedInterval = settings['repeated_call_interval'] as int? ?? 3;
      _ttsEnabled = (settings['tts_enabled'] as int? ?? 1) == 1;
      _profileNameController.text = profile['name'] as String? ?? 'Rider';
      _profileMobileController.text = profile['mobile'] as String? ?? '';
    });
  }

  Future<void> _checkPermissions() async {
    final phone = await Permission.phone.status.isGranted;
    // Note: permission_handler treats READ_CALL_LOG separately
    final callLog = await Permission.phone.status.isGranted; // On standard setups falls into phone
    final sms = await Permission.sms.status.isGranted;
    final location = await Permission.location.status.isGranted;
    final notification = await Permission.notification.status.isGranted;
    final contacts = await Permission.contacts.status.isGranted;

    setState(() {
      _permissionPhone = phone;
      _permissionCallLog = callLog;
      _permissionSms = sms;
      _permissionLocation = location;
      _permissionNotification = notification;
      _permissionContacts = contacts;
    });

    if (location) {
      final service = FlutterBackgroundService();
      final isRunning = await service.isRunning();
      if (!isRunning) {
        service.startService();
      }
    }
  }

  Future<void> _requestPermission(Permission permission, String name) async {
    final status = await permission.request();
    await _checkPermissions();
    if (status.isGranted) {
      _showSnackBar('$name permission granted', Colors.cyan.shade800);
    } else {
      _showSnackBar('$name permission denied', Colors.redAccent);
    }
  }

  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _saveSettings() async {
    if (_formKey.currentState!.validate()) {
      final db = DatabaseHelper.instance;

      // Update DB
      await db.updateSettings(
        repeatedCallInterval: _repeatedInterval,
        ttsEnabled: _ttsEnabled ? 1 : 0,
      );

      await db.updateUserProfile(
        name: _profileNameController.text,
        mobile: _profileMobileController.text,
      );

      // Invoke settings change to update foreground service text
      FlutterBackgroundService().invoke('settings_changed');

      _showSnackBar('Settings saved successfully', Colors.cyan.shade800);
      FocusScope.of(context).unfocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LuxuryBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: const Text(
            'SETTINGS',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              letterSpacing: 2,
              color: Color(0xFF1D263B),
              fontFamily: 'serif',
            ),
          ),
          iconTheme: const IconThemeData(color: Color(0xFF1D263B)),
        ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _buildSectionTitle('RIDE MODE ADJUSTMENTS'),
              const SizedBox(height: 16),
              _buildCallIntervalSelector(),
              const SizedBox(height: 32),
              _buildSectionTitle('VOICE & EARBUD ALERTS'),
              const SizedBox(height: 16),
              _buildVoiceSettings(),
              const SizedBox(height: 32),
              _buildSectionTitle('RIDER PROFILE'),
              const SizedBox(height: 16),
              _buildProfileFields(),
              const SizedBox(height: 32),
              _buildSectionTitle('PERMISSION MANAGER'),
              const SizedBox(height: 16),
              _buildPermissionPanel(),
              const SizedBox(height: 40),
              _buildSectionTitle('ABOUT APP'),
              const SizedBox(height: 16),
              _buildAboutPanel(),
              const SizedBox(height: 32),
              _buildSaveButton(),
              const SizedBox(height: 32),
              _buildSectionTitle('ACCOUNT'),
              const SizedBox(height: 16),
              _buildLogoutButton(),
              const SizedBox(height: 120),
            ].animate(interval: 50.ms).fade(duration: 400.ms, curve: Curves.easeOut).slideX(begin: 0.1, duration: 400.ms, curve: Curves.easeOut),
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 8.0, bottom: 8.0),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.5,
          color: Color(0xFF707070),
        ),
      ),
    );
  }

  Widget _buildCallIntervalSelector() {
    final theme = Theme.of(context);
    return LuxuryCard(
      padding: const EdgeInsets.all(16),
      borderRadius: 24,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Repeated Call Time Window',
                style: TextStyle(color: Color(0xFF1D263B), fontWeight: FontWeight.bold),
              ),
              Text(
                '$_repeatedInterval min',
                style: const TextStyle(color: Color(0xFFD2B48C), fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'If the same number calls again within this time, it triggers an urgent alarm notification instead of silent rejection.',
            style: TextStyle(color: Color(0xFF707070), fontSize: 12),
          ),
          const SizedBox(height: 16),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: const Color(0xFFD2B48C),
              inactiveTrackColor: const Color(0xFFE0E0E0),
              thumbColor: const Color(0xFFD2B48C),
              overlayColor: const Color(0xFFD2B48C).withOpacity(0.2),
            ),
            child: Slider(
              value: _repeatedInterval.toDouble(),
              min: 1.0,
              max: 10.0,
              divisions: 9,
              onChanged: (value) {
                setState(() {
                  _repeatedInterval = value.toInt();
                });
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVoiceSettings() {
    final theme = Theme.of(context);

    return LuxuryCard(
      padding: const EdgeInsets.all(8),
      borderRadius: 24,
      child: Column(
        children: [
          SwitchListTile(
            title: const Text('Enable Voice Announcements', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1D263B))),
            subtitle: const Text('Read caller names aloud via Bluetooth earbuds.', style: TextStyle(fontSize: 12, color: Color(0xFF707070))),
            value: _ttsEnabled,
            activeColor: const Color(0xFFD2B48C),
            onChanged: (val) {
              setState(() {
                _ttsEnabled = val;
              });
            },
          ),
          const Divider(height: 1, color: Color(0xFFE0E0E0)),
          ListTile(
            title: const Text('Custom Voice Commands', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1D263B))),
            subtitle: const Text('Manage voice phrases to control the app.', style: TextStyle(fontSize: 12, color: Color(0xFF707070))),
            trailing: const Icon(Icons.chevron_right, color: Color(0xFFD2B48C)),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const VoiceCommandsScreen()),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildProfileFields() {
    final theme = Theme.of(context);

    return LuxuryCard(
      padding: const EdgeInsets.all(16),
      borderRadius: 24,
      child: Column(
        children: [
          TextFormField(
            controller: _profileNameController,
            style: TextStyle(color: const Color(0xFF0F172A)),
            decoration: _getInputDecoration('Full Name', Icons.person),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Please enter a name';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _profileMobileController,
            style: TextStyle(color: const Color(0xFF0F172A)),
            keyboardType: TextInputType.phone,
            decoration: _getInputDecoration('Mobile Number', Icons.phone_android),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Please enter a mobile number';
              }
              return null;
            },
          ),
        ],
      ),
    );
  }

  InputDecoration _getInputDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Color(0xFF707070)),
      prefixIcon: Icon(icon, color: const Color(0xFFD2B48C)),
      filled: true,
      fillColor: Colors.white,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(30),
        borderSide: const BorderSide(color: Color(0xFF1D263B), width: 1.5),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(30),
        borderSide: const BorderSide(color: Color(0xFFE0E0E0), width: 1.0),
      ),
    );
  }

  Widget _buildPermissionPanel() {
    final theme = Theme.of(context);

    return LuxuryCard(
      padding: const EdgeInsets.all(16),
      borderRadius: 24,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFD2B48C).withOpacity(0.1),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFD2B48C).withOpacity(0.3)),
            ),
            child: const Row(
              children: [
                Icon(Icons.info_outline, color: Color(0xFFD2B48C), size: 16),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Tap GRANT to enable a permission. Tap REVOKE to open Android settings and disable it.',
                    style: TextStyle(
                      fontSize: 11,
                      color: Color(0xFF707070),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _buildPermissionRow('Phone Call Screening', 'Detect call states', _permissionPhone, () {
            _requestPermission(Permission.phone, 'Phone');
          }),
          const Divider(color: Colors.black12, height: 24),
          _buildPermissionRow('Send SMS replies', 'Send automated safety SMS', _permissionSms, () {
            _requestPermission(Permission.sms, 'SMS');
          }),
          const Divider(color: Colors.black12, height: 24),
          _buildPermissionRow('Location Updates', 'Determine driving speed', _permissionLocation, () {
            _requestPermission(Permission.location, 'Location');
          }),
          const Divider(color: Colors.black12, height: 24),
          _buildPermissionRow('Push Notifications', 'Show status and urgent call alarms', _permissionNotification, () {
            _requestPermission(Permission.notification, 'Notification');
          }),
          const Divider(color: Colors.black12, height: 24),
          _buildPermissionRow('Contacts Access', 'Show saved names for callers', _permissionContacts, () {
            _requestPermission(Permission.contacts, 'Contacts');
          }),
        ],
      ),
    );
  }

  Widget _buildPermissionRow(String title, String subtitle, bool isGranted, VoidCallback onRequest) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(
          isGranted ? Icons.check_circle : Icons.warning_amber_rounded,
          color: isGranted ? theme.colorScheme.primary : Colors.amber.shade700,
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(color: Color(0xFF1D263B), fontWeight: FontWeight.bold, fontSize: 13),
              ),
              Text(
                subtitle,
                style: const TextStyle(color: Color(0xFF707070), fontSize: 11),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        if (isGranted) ...[
          // Revoke button — opens app settings so user can manually turn off
          GestureDetector(
            onTap: () => openAppSettings(),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.redAccent.withOpacity(0.12),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.redAccent.withOpacity(0.5)),
              ),
              child: Text(
                'REVOKE',
                style: TextStyle(
                  fontSize: 10,
                  color: Colors.redAccent,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ),
        ] else ...[
          // Grant button
          ElevatedButton(
            onPressed: onRequest,
            style: ElevatedButton.styleFrom(
              backgroundColor: theme.colorScheme.primary,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              minimumSize: const Size(60, 30),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: Text(
              'GRANT',
              style: TextStyle(
                fontSize: 11,
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildAboutPanel() {
    return LuxuryCard(
      padding: EdgeInsets.zero,
      borderRadius: 24,
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: const Color(0xFFD2B48C).withOpacity(0.2), shape: BoxShape.circle),
          child: const Icon(Icons.new_releases, color: Color(0xFFD2B48C)),
        ),
        title: const Text('Release Notes', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1D263B))),
        subtitle: const Text('See what\'s new in v1.1.0', style: TextStyle(fontSize: 12, color: Color(0xFF707070))),
        trailing: const Icon(Icons.chevron_right, color: Color(0xFFD2B48C)),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const ReleaseNotesScreen()),
          );
        },
      ),
    );
  }
  Widget _buildSaveButton() {
    return SizedBox(
      width: double.infinity,
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF1D263B),
          borderRadius: BorderRadius.circular(30),
        ),
        child: ElevatedButton(
          onPressed: _saveSettings,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
            elevation: 0,
          ),
          child: const Text('SAVE SETTINGS', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: Colors.white, letterSpacing: 1.5)),
        ),
      ),
    );
  }

  Widget _buildLogoutButton() {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: () {
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => const LoginScreen()),
            (route) => false,
          );
        },
        icon: const Icon(Icons.logout, color: Color(0xFFE57373)), // Soft red
        style: OutlinedButton.styleFrom(
          side: const BorderSide(color: Color(0xFFE57373), width: 1.5),
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        ),
        label: const Text('LOGOUT', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFFE57373), letterSpacing: 1.5)),
      ),
    );
  }
}
