import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:personalproxy/providers/mode_manager.dart';
import 'package:personalproxy/services/background_service.dart';
import 'package:personalproxy/helpers/database_helper.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:personalproxy/screens/priority_contacts_screen.dart';
import 'package:personalproxy/screens/destination_screen.dart';
import 'package:personalproxy/screens/mode_details_screen.dart';
import 'package:personalproxy/widgets/ad_banner.dart';
import 'package:personalproxy/services/quick_toggle_service.dart';
import 'package:personalproxy/helpers/user_guide_helper.dart';
import 'package:personalproxy/widgets/luxury_background.dart';
import 'package:personalproxy/widgets/luxury_card.dart';

class HomeDashboard extends StatefulWidget {
  const HomeDashboard({super.key});

  @override
  State<HomeDashboard> createState() => _HomeDashboardState();
}

class _HomeDashboardState extends State<HomeDashboard> with SingleTickerProviderStateMixin {
  double _currentSpeed = 0.0;
  bool _phonePermission = false;
  bool _locationPermission = false;
  bool _contactsPermission = false;

  late StreamSubscription _speedSubscription;
  late StreamSubscription _modeSubscription;
  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _checkPermissions();
    _checkFirstLaunch();
    _listenToBackgroundService();
    
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ModeManager>().loadActiveMode();
      UserGuideHelper.showGuideIfFirstTime(
        context: context,
        featureKey: 'dashboard',
        title: 'Welcome to PersonalProxy!',
        description: 'Tap any mode below to configure it, or use the quick actions to set a destination or add priority contacts.',
        icon: Icons.dashboard,
      );
    });
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _speedSubscription.cancel();
    _modeSubscription.cancel();
    super.dispose();
  }

  Future<void> _checkPermissions() async {
    final phoneStatus = await Permission.phone.status;
    final locationStatus = await Permission.location.status;
    final contactsStatus = await Permission.contacts.status;
    
    setState(() {
      _phonePermission = phoneStatus.isGranted;
      _locationPermission = locationStatus.isGranted;
      _contactsPermission = contactsStatus.isGranted;
    });
    
    // Start background service only if location is granted to prevent SecurityException crashes on Android 14+
    if (_locationPermission) {
      final service = FlutterBackgroundService();
      final isRunning = await service.isRunning();
      if (!isRunning) {
        service.startService();
      }
    }
  }

  Future<void> _checkFirstLaunch() async {
    final prefs = await SharedPreferences.getInstance();
    final isFirstLaunch = prefs.getBool('is_first_launch') ?? true;
    
    if (isFirstLaunch && mounted) {
      // Show first launch permission dialog
      await _showFirstLaunchPermissionDialog();
      await prefs.setBool('is_first_launch', false);
      _checkPermissions(); // Re-check after prompt
    }
  }

  Future<void> _showFirstLaunchPermissionDialog() async {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
              title: const Text(
                'Required Permissions',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFF0D47A1), fontWeight: FontWeight.w900, fontSize: 22),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'PersonalProxy needs the following permissions to function properly. Please grant them one by one.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.blueGrey, fontSize: 14, height: 1.4),
                    ),
                    const SizedBox(height: 24),
                    _buildDialogPermRow('Phone', Icons.phone, Permission.phone, setStateDialog),
                    const SizedBox(height: 8),
                    _buildDialogPermRow('SMS', Icons.message, Permission.sms, setStateDialog),
                    const SizedBox(height: 8),
                    _buildDialogPermRow('Location', Icons.location_on, Permission.location, setStateDialog),
                    const SizedBox(height: 8),
                    _buildDialogPermRow('Notifications', Icons.notifications, Permission.notification, setStateDialog),
                    const SizedBox(height: 8),
                    _buildDialogPermRow('Contacts', Icons.contacts, Permission.contacts, setStateDialog),
                  ],
                ),
              ),
              actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              actions: <Widget>[
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue.shade600,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      elevation: 0,
                    ),
                    child: const Text('DONE', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                    onPressed: () {
                      Navigator.of(context).pop();
                      if (mounted) {
                        _checkPermissions();
                      }
                    },
                  ),
                ),
              ],
            );
          }
        );
      },
    );
  }

  Widget _buildDialogPermRow(String title, IconData icon, Permission permission, StateSetter setStateDialog) {
    return FutureBuilder<PermissionStatus>(
      future: permission.status,
      builder: (context, snapshot) {
        final isGranted = snapshot.data?.isGranted ?? false;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: isGranted ? Colors.blue.withOpacity(0.05) : Colors.grey.shade50,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isGranted ? Colors.blue.shade100 : Colors.grey.shade200,
              width: 1.5,
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: isGranted ? Colors.blue.shade100 : Colors.grey.shade200,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: isGranted ? Colors.blue.shade700 : Colors.grey.shade500, size: 20),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: isGranted ? const Color(0xFF0D47A1) : Colors.blueGrey.shade700,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ),
              if (isGranted)
                const Icon(Icons.check_circle, color: Colors.green)
              else
                TextButton(
                  onPressed: () async {
                    await permission.request();
                    setStateDialog(() {});
                  },
                  style: TextButton.styleFrom(
                    backgroundColor: Colors.blue.shade50,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  ),
                  child: Text('GRANT', style: TextStyle(color: Colors.blue.shade700, fontWeight: FontWeight.w900, fontSize: 13)),
                ),
            ],
          ),
        );
      }
    );
  }

  void _listenToBackgroundService() {
    final service = FlutterBackgroundService();
    _speedSubscription = service.on('speed_update').listen((event) {
      if (event != null && mounted) {
        setState(() {
          _currentSpeed = event['speed'] as double? ?? 0.0;
        });
      }
    });

    _modeSubscription = service.on('mode_changed').listen((event) {
      if (mounted) {
        context.read<ModeManager>().loadActiveMode();
      }
    });
  }


  @override
  Widget build(BuildContext context) {
    return LuxuryBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: const Text(
            'DASHBOARD',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.5,
              color: Color(0xFF1D263B),
              fontFamily: 'serif',
            ),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh, color: Color(0xFF1D263B)),
            onPressed: () async {
              await context.read<ModeManager>().resetEverything();
              _checkPermissions();
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('All modes and schedules have been reset.')),
                );
              }
            },
          ),
        ],
      ),
      body: Consumer<ModeManager>(
        builder: (context, modeManager, child) {
          if (modeManager.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          return SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const SizedBox(height: 20),
                  _buildStateCard(modeManager.activeMode),

                  const SizedBox(height: 30),
                  _buildQuickActions(),
                  const SizedBox(height: 24),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text('PROTECTION MODES', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.5, color: Color(0xFF707070))),
                  ),
                  const SizedBox(height: 12),
                  _buildModesList(modeManager.activeMode),
                  const SizedBox(height: 30),
                  const SizedBox(height: 30),
                  _buildPermissionGrid(),
                  const SizedBox(height: 120),
                ].animate(interval: 50.ms).fade(duration: 400.ms, curve: Curves.easeOut).slideY(begin: 0.1, duration: 400.ms, curve: Curves.easeOut),
              ),
            ),
          );
        },
      ),
    ));
  }

  Widget _buildStateCard(String? activeMode) {
    bool isActive = activeMode != null;
    String displayMode = activeMode ?? 'Ride';

    return LuxuryCard(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
      child: Column(
        children: [
          const Text(
            'PersonalProxy',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.5,
              color: Color(0xFF1D263B),
              fontFamily: 'serif',
            ),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                isActive ? Icons.shield : Icons.shield_outlined,
                color: isActive ? const Color(0xFF1D263B) : const Color(0xFFD2B48C),
                size: 32,
              ),
              const SizedBox(width: 12),
              Text(
                isActive ? '${displayMode.toUpperCase()} MODE ACTIVE' : 'PROTECTION OFF',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: isActive ? const Color(0xFF1D263B) : const Color(0xFFD2B48C),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () async {
              if (isActive) {
                await context.read<ModeManager>().setModeSchedule(activeMode!, null, null);
                await context.read<ModeManager>().setActiveMode('None');
              } else {
                await context.read<ModeManager>().setActiveMode('Ride');
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: isActive ? const Color(0xFFFAF8F5) : const Color(0xFF1D263B),
              foregroundColor: isActive ? const Color(0xFF1D263B) : Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30), side: BorderSide(color: isActive ? const Color(0xFF1D263B) : Colors.transparent)),
              elevation: 0,
            ),
            child: Text(
              isActive ? 'DEACTIVATE' : 'ACTIVATE',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }



  Widget _buildQuickActions() {
    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: () {
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DestinationScreen()));
            },
            borderRadius: BorderRadius.circular(24),
            child: const LuxuryCard(
              padding: EdgeInsets.symmetric(vertical: 20),
              borderRadius: 24,
              child: Column(
                children: [
                  Icon(Icons.map, color: Color(0xFFD2B48C), size: 32),
                  SizedBox(height: 8),
                  Text('Set Destination', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Color(0xFF1D263B))),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: LuxuryCard(
            padding: const EdgeInsets.symmetric(vertical: 20),
            borderRadius: 24,
            child: Column(
              children: [
                const Icon(Icons.speed, color: Color(0xFFD2B48C), size: 32),
                const SizedBox(height: 8),
                Text('${_currentSpeed.toStringAsFixed(1)} km/h', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Color(0xFF1D263B))),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: InkWell(
            onTap: () {
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PriorityContactsScreen()));
            },
            borderRadius: BorderRadius.circular(24),
            child: const LuxuryCard(
              padding: EdgeInsets.symmetric(vertical: 20),
              borderRadius: 24,
              child: Column(
                children: [
                  Icon(Icons.star, color: Color(0xFFD2B48C), size: 32),
                  SizedBox(height: 8),
                  Text('Priority Contacts', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: Color(0xFF1D263B))),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildModesList(String? activeMode) {
    final modes = [
      {'name': 'Ride', 'icon': Icons.motorcycle},
      {'name': 'Meeting', 'icon': Icons.business_center},
      {'name': 'Work', 'icon': Icons.laptop_mac},
      {'name': 'Sleep', 'icon': Icons.bedtime},
      {'name': 'Emergency', 'icon': Icons.warning_rounded},
    ];

    final screenWidth = MediaQuery.of(context).size.width;
    final itemWidth = (screenWidth - 40 - 24) / 3;

    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: modes.map((mode) {
        final name = mode['name'] as String;
        final icon = mode['icon'] as IconData;
        final isSelected = activeMode == name;

        return GestureDetector(
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ModeDetailsScreen(
                  modeName: name,
                  modeIcon: icon,
                  modeColor: const Color(0xFF1D263B),
                ),
              ),
            );
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            width: itemWidth,
            height: itemWidth * 0.9,
            child: LuxuryCard(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              backgroundColor: isSelected ? const Color(0xFF1D263B) : Colors.white,
              borderRadius: 24,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: isSelected ? Colors.white : const Color(0xFFD2B48C), size: 28),
                  const SizedBox(height: 8),
                  Text(
                    name.toUpperCase(),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: isSelected ? FontWeight.w900 : FontWeight.bold,
                      fontSize: 12,
                      letterSpacing: 0.5,
                      color: isSelected ? Colors.white : const Color(0xFF1D263B),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }


  Widget _buildPermissionGrid() {
    return LuxuryCard(
      padding: const EdgeInsets.all(16),
      borderRadius: 24,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'System Diagnostics',
            style: TextStyle(color: Color(0xFF1D263B), fontSize: 14, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildPermStatus(Icons.phone_android, 'Calls', _phonePermission),
              _buildPermStatus(Icons.location_on, 'GPS', _locationPermission),
              _buildPermStatus(Icons.contacts, 'Contacts', _contactsPermission),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPermStatus(IconData icon, String label, bool granted) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: granted ? const Color(0xFFD2B48C).withOpacity(0.2) : Colors.redAccent.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            color: granted ? const Color(0xFFD2B48C) : Colors.redAccent,
            size: 24,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: const TextStyle(color: Color(0xFF707070), fontSize: 12, fontWeight: FontWeight.bold),
        ),
        Text(
          granted ? 'OK' : 'MISSING',
          style: TextStyle(
            color: granted ? const Color(0xFF1D263B) : Colors.redAccent,
            fontSize: 10,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}
