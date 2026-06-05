import 'dart:async';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('smart_ride_assistant_v4.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 3, // Incremented version to add new fields
      onCreate: _createDB,
      onUpgrade: _upgradeDB,
    );
  }

  Future<void> _upgradeDB(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('''
        CREATE TABLE custom_voice_commands (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          phrase TEXT NOT NULL UNIQUE,
          action_type TEXT NOT NULL,
          target_mode TEXT NOT NULL
        )
      ''');
    }
    if (oldVersion < 3) {
      await db.execute('ALTER TABLE users ADD COLUMN email TEXT DEFAULT ""');
      await db.execute('ALTER TABLE users ADD COLUMN dob TEXT DEFAULT ""');
      await db.execute('ALTER TABLE users ADD COLUMN city TEXT DEFAULT ""');
    }
  }

  Future<void> _createDB(Database db, int version) async {
    // 1. Users
    await db.execute('''
      CREATE TABLE users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        mobile TEXT NOT NULL UNIQUE,
        email TEXT DEFAULT "",
        dob TEXT DEFAULT "",
        city TEXT DEFAULT "",
        password TEXT NOT NULL
      )
    ''');

    // 2. Settings (Global)
    await db.execute('''
      CREATE TABLE settings (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        speed_threshold REAL NOT NULL DEFAULT 5.0,
        repeated_call_interval INTEGER NOT NULL DEFAULT 3,
        tts_enabled INTEGER NOT NULL DEFAULT 1
      )
    ''');

    // 3. Modes
    await db.execute('''
      CREATE TABLE modes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        mode_name TEXT NOT NULL UNIQUE,
        is_active INTEGER NOT NULL DEFAULT 0,
        start_time TEXT,
        end_time TEXT
      )
    ''');

    // 4. Priority Contacts
    await db.execute('''
      CREATE TABLE priority_contacts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        phone TEXT NOT NULL UNIQUE,
        allow_in_all_modes INTEGER NOT NULL DEFAULT 1
      )
    ''');

    // 5. Call Logs
    await db.execute('''
      CREATE TABLE call_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        phone_number TEXT NOT NULL,
        caller_name TEXT,
        timestamp TEXT NOT NULL,
        mode TEXT NOT NULL,
        notified_after_completion INTEGER NOT NULL DEFAULT 0
      )
    ''');

    // 6. Auto Messages
    await db.execute('''
      CREATE TABLE auto_messages (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        mode_type TEXT NOT NULL UNIQUE,
        message TEXT NOT NULL
      )
    ''');

    // 7. Destinations
    await db.execute('''
      CREATE TABLE destinations (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        destination_name TEXT NOT NULL,
        latitude REAL NOT NULL,
        longitude REAL NOT NULL,
        reached INTEGER NOT NULL DEFAULT 0,
        is_active INTEGER NOT NULL DEFAULT 0
      )
    ''');

    // 8. Custom Voice Commands
    await db.execute('''
      CREATE TABLE custom_voice_commands (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        phrase TEXT NOT NULL UNIQUE,
        action_type TEXT NOT NULL,
        target_mode TEXT NOT NULL
      )
    ''');

    // --- Initial Data Population ---
    await db.insert('settings', {
      'id': 1,
      'speed_threshold': 5.0,
      'repeated_call_interval': 3,
      'tts_enabled': 1,
    });

    final modes = ['Ride', 'Meeting', 'Work', 'Sleep', 'Emergency'];
    for (String m in modes) {
      await db.insert('modes', {'mode_name': m, 'is_active': 0});
    }

    // Default Messages
    await db.insert('auto_messages', {'mode_type': 'Ride', 'message': 'I am currently riding my bike. I will contact you later.'});
    await db.insert('auto_messages', {'mode_type': 'Meeting', 'message': 'He is currently in a meeting. Please contact after some time.'});
    await db.insert('auto_messages', {'mode_type': 'Work', 'message': 'Currently working. Will contact later.'});
    await db.insert('auto_messages', {'mode_type': 'Sleep', 'message': 'Currently unavailable. Please contact later.'});
  }

  // ==========================================
  // Auth Methods (Updated for Hybrid DB logic)
  // ==========================================
  Future<bool> registerLocalUser(String name, String mobile, String email, String dob, String city, String password) async {
    final db = await instance.database;
    try {
      await db.insert('users', {
        'name': name,
        'mobile': mobile,
        'email': email,
        'dob': dob,
        'city': city,
        'password': password,
      });
      return true;
    } catch (e) {
      return false; // likely unique constraint on mobile
    }
  }

  Future<void> saveOnlineUser(Map<String, dynamic> userData) async {
    final db = await instance.database;
    try {
      final existing = await db.query('users', where: 'mobile = ?', whereArgs: [userData['mobile']]);
      if (existing.isEmpty) {
        await db.insert('users', {
          'name': userData['name'] ?? '',
          'mobile': userData['mobile'] ?? '',
          'email': userData['email'] ?? '',
          'dob': userData['dob'] ?? '',
          'city': userData['city'] ?? '',
          'password': 'online_auth',
        });
      } else {
        await db.update('users', {
          'name': userData['name'] ?? '',
          'email': userData['email'] ?? '',
          'dob': userData['dob'] ?? '',
          'city': userData['city'] ?? '',
        }, where: 'mobile = ?', whereArgs: [userData['mobile']]);
      }
      
      final updated = await db.query('users', where: 'mobile = ?', whereArgs: [userData['mobile']]);
      if (updated.isNotEmpty) {
        await setLoggedInState(true, updated.first['id'] as int);
      }
    } catch (e) {
      print("Error saving online user locally: $e");
    }
  }

  Future<Map<String, dynamic>?> loginLocalUser(String mobile, String password) async {
    final db = await instance.database;
    final results = await db.query(
      'users',
      where: 'mobile = ? AND password = ?',
      whereArgs: [mobile, password],
    );
    if (results.isNotEmpty) {
      final user = results.first;
      await setLoggedInState(true, user['id'] as int);
      return user;
    }
    return null;
  }

  Future<void> setLoggedInState(bool isLoggedIn, [int? userId]) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_logged_in', isLoggedIn);
    if (userId != null) {
      await prefs.setInt('logged_in_user_id', userId);
    } else {
      await prefs.remove('logged_in_user_id');
    }
  }

  Future<bool> isUserLoggedIn() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('is_logged_in') ?? false;
  }

  Future<void> logoutUser() async {
    await setLoggedInState(false);
  }

  Future<Map<String, dynamic>> getUserProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final userId = prefs.getInt('logged_in_user_id');
    if (userId == null) return {};

    final db = await instance.database;
    final maps = await db.query('users', where: 'id = ?', whereArgs: [userId]);
    if (maps.isNotEmpty) {
      return maps.first;
    }
    return {};
  }

  Future<int> updateUserProfile({
    required String name,
    required String mobile,
    String? email,
    String? dob,
    String? city,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final userId = prefs.getInt('logged_in_user_id');
    if (userId == null) return 0;

    final db = await instance.database;
    final Map<String, dynamic> updateData = {'name': name, 'mobile': mobile};
    if (email != null) updateData['email'] = email;
    if (dob != null) updateData['dob'] = dob;
    if (city != null) updateData['city'] = city;

    return await db.update(
      'users',
      updateData,
      where: 'id = ?',
      whereArgs: [userId],
    );
  }

  // ==========================================
  // Settings Methods
  // ==========================================
  Future<Map<String, dynamic>> getSettings() async {
    final db = await instance.database;
    final maps = await db.query('settings', where: 'id = ?', whereArgs: [1]);
    return maps.isNotEmpty ? maps.first : {};
  }

  Future<void> updateSettings({double? speedThreshold, int? repeatedCallInterval, int? ttsEnabled}) async {
    final db = await instance.database;
    final Map<String, dynamic> values = {};
    if (speedThreshold != null) values['speed_threshold'] = speedThreshold;
    if (repeatedCallInterval != null) values['repeated_call_interval'] = repeatedCallInterval;
    if (ttsEnabled != null) values['tts_enabled'] = ttsEnabled;
    if (values.isNotEmpty) {
      await db.update('settings', values, where: 'id = ?', whereArgs: [1]);
    }
  }

  Future<double> getSpeedThreshold() async {
    final settings = await getSettings();
    return settings['speed_threshold'] as double? ?? 5.0;
  }

  Future<int> getRepeatedCallInterval() async {
    final settings = await getSettings();
    return settings['repeated_call_interval'] as int? ?? 3;
  }

  // ==========================================
  // Modes Methods
  // ==========================================
  Future<List<Map<String, dynamic>>> getAllModes() async {
    final db = await instance.database;
    return await db.query('modes');
  }

  Future<String?> getActiveMode() async {
    final db = await instance.database;
    
    // First, check manually activated mode
    final activeMaps = await db.query('modes', where: 'is_active = ?', whereArgs: [1]);
    if (activeMaps.isNotEmpty) {
      return activeMaps.first['mode_name'] as String;
    }

    // Second, check scheduled modes
    final allModes = await db.query('modes', where: 'start_time IS NOT NULL AND end_time IS NOT NULL');
    if (allModes.isNotEmpty) {
      final now = DateTime.now();
      final currentMinutes = now.hour * 60 + now.minute;

      for (var mode in allModes) {
        final startStr = mode['start_time'] as String;
        final endStr = mode['end_time'] as String;
        
        final startParts = startStr.split(':');
        final endParts = endStr.split(':');
        
        if (startParts.length == 2 && endParts.length == 2) {
          final startMinutes = int.parse(startParts[0]) * 60 + int.parse(startParts[1]);
          final endMinutes = int.parse(endParts[0]) * 60 + int.parse(endParts[1]);

          if (startMinutes <= endMinutes) {
            // Normal daytime schedule (e.g. 09:00 to 17:00)
            if (currentMinutes >= startMinutes && currentMinutes <= endMinutes) {
              return mode['mode_name'] as String;
            }
          } else {
            // Overnight schedule (e.g. 22:00 to 06:00)
            if (currentMinutes >= startMinutes || currentMinutes <= endMinutes) {
              return mode['mode_name'] as String;
            }
          }
        }
      }
    }

    return null;
  }
  Future<void> clearAllSchedules() async {
    final db = await instance.database;
    await db.update('modes', {'start_time': null, 'end_time': null});
  }

  Future<void> setModeSchedule(String modeName, String? startTime, String? endTime) async {
    final db = await instance.database;
    await db.update(
      'modes',
      {'start_time': startTime, 'end_time': endTime},
      where: 'mode_name = ?',
      whereArgs: [modeName],
    );
  }

  Future<void> setActiveMode(String modeName) async {
    final db = await instance.database;
    // Set all to 0
    await db.update('modes', {'is_active': 0});
    // Set requested to 1
    if (modeName != 'None') {
      await db.update('modes', {'is_active': 1}, where: 'mode_name = ?', whereArgs: [modeName]);
    }
  }

  // ==========================================
  // Auto Messages Methods
  // ==========================================
  Future<String> getMessageForMode(String modeType) async {
    final db = await instance.database;
    final maps = await db.query('auto_messages', where: 'mode_type = ?', whereArgs: [modeType]);
    if (maps.isNotEmpty) {
      return maps.first['message'] as String;
    }
    return "I am currently unavailable.";
  }

  Future<void> updateMessageForMode(String modeType, String message) async {
    final db = await instance.database;
    await db.update('auto_messages', {'message': message}, where: 'mode_type = ?', whereArgs: [modeType]);
  }

  // ==========================================
  // Priority Contacts Methods
  // ==========================================
  Future<List<Map<String, dynamic>>> getPriorityContacts() async {
    final db = await instance.database;
    return await db.query('priority_contacts');
  }

  Future<bool> isPriorityContact(String phone) async {
    final db = await instance.database;
    // Basic matching, in real-world need to sanitize phone numbers
    final maps = await db.query('priority_contacts', where: 'phone LIKE ?', whereArgs: ['%$phone%']);
    return maps.isNotEmpty;
  }

  Future<void> addPriorityContact(String name, String phone, int allowInAllModes) async {
    final db = await instance.database;
    await db.insert('priority_contacts', {'name': name, 'phone': phone, 'allow_in_all_modes': allowInAllModes});
  }

  Future<void> removePriorityContact(int id) async {
    final db = await instance.database;
    await db.delete('priority_contacts', where: 'id = ?', whereArgs: [id]);
  }

  // ==========================================
  // Call Logs Methods
  // ==========================================
  Future<List<Map<String, dynamic>>> getCallLogs() async {
    final db = await instance.database;
    return await db.query('call_logs', orderBy: 'timestamp DESC');
  }

  Future<void> addCallLog(String phone, String? name, String mode) async {
    final db = await instance.database;
    await db.insert('call_logs', {
      'phone_number': phone,
      'caller_name': name ?? 'Unknown',
      'timestamp': DateTime.now().toIso8601String(),
      'mode': mode,
      'notified_after_completion': 0,
    });
  }

  Future<int> getRecentCallCount(String phone, int minutes) async {
    final db = await instance.database;
    final cutoff = DateTime.now().subtract(Duration(minutes: minutes)).toIso8601String();
    
    final maps = await db.query(
      'call_logs',
      where: 'phone_number LIKE ? AND timestamp >= ?',
      whereArgs: ['%$phone%', cutoff],
    );
    return maps.length;
  }

  Future<List<Map<String, dynamic>>> getUnnotifiedRideLogs() async {
    final db = await instance.database;
    return await db.query('call_logs', where: 'mode = ? AND notified_after_completion = 0', whereArgs: ['Ride']);
  }

  Future<void> markLogsAsNotified(List<int> ids) async {
    final db = await instance.database;
    for (int id in ids) {
      await db.update('call_logs', {'notified_after_completion': 1}, where: 'id = ?', whereArgs: [id]);
    }
  }

  Future<void> clearCallLogs() async {
    final db = await instance.database;
    await db.delete('call_logs');
  }

  // ==========================================
  // Destinations Methods
  // ==========================================
  Future<List<Map<String, dynamic>>> getDestinations() async {
    final db = await instance.database;
    return await db.query('destinations');
  }

  Future<Map<String, dynamic>?> getActiveDestination() async {
    final db = await instance.database;
    final maps = await db.query('destinations', where: 'is_active = 1');
    return maps.isNotEmpty ? maps.first : null;
  }

  Future<void> setActiveDestination(int? id) async {
    final db = await instance.database;
    await db.update('destinations', {'is_active': 0});
    if (id != null) {
      await db.update('destinations', {'is_active': 1, 'reached': 0}, where: 'id = ?', whereArgs: [id]);
    }
  }

  Future<void> addDestination(String name, double lat, double lng) async {
    final db = await instance.database;
    await db.insert('destinations', {
      'destination_name': name,
      'latitude': lat,
      'longitude': lng,
      'reached': 0,
      'is_active': 0,
    });
  }

  Future<void> deleteDestination(int id) async {
    final db = await instance.database;
    await db.delete('destinations', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> markDestinationReached(int id) async {
    final db = await instance.database;
    await db.update('destinations', {'reached': 1, 'is_active': 0}, where: 'id = ?', whereArgs: [id]);
  }

  // ==========================================
  // Custom Voice Commands Methods
  // ==========================================
  Future<List<Map<String, dynamic>>> getCustomVoiceCommands() async {
    final db = await instance.database;
    return await db.query('custom_voice_commands');
  }

  Future<void> addCustomVoiceCommand(String phrase, String actionType, String targetMode) async {
    final db = await instance.database;
    await db.insert(
      'custom_voice_commands',
      {
        'phrase': phrase.toLowerCase().trim(),
        'action_type': actionType,
        'target_mode': targetMode,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteCustomVoiceCommand(int id) async {
    final db = await instance.database;
    await db.delete('custom_voice_commands', where: 'id = ?', whereArgs: [id]);
  }
}
