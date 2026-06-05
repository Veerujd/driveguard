import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:personalproxy/helpers/database_helper.dart';

class ApiService {
  // Cloud Backend URL
  static const String baseUrl = 'https://personalproxy-2f2r.onrender.com/api';

  static Future<Map<String, dynamic>> registerUser({
    required String name,
    required String mobile,
    required String email,
    required String dob,
    required String city,
    required String password,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/register'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'name': name,
          'mobile': mobile,
          'email': email,
          'dob': dob,
          'city': city,
          'password': password,
        }),
      );

      if (response.statusCode == 201) {
        return {'success': true, 'message': 'Registration successful'};
      } else {
        final errorData = jsonDecode(response.body);
        return {'success': false, 'message': errorData['error'] ?? 'Registration failed'};
      }
    } catch (e) {
      String errorMessage = 'An unexpected network error occurred. Please try again.';
      final eStr = e.toString().toLowerCase();
      if (eStr.contains('socketexception') || eStr.contains('connection refused') || eStr.contains('failed host lookup')) {
        errorMessage = 'Unable to connect to the server. Please check your internet connection.';
      } else if (eStr.contains('formatexception')) {
        errorMessage = 'Invalid response from server. The service might be temporarily down.';
      } else if (eStr.contains('timeoutexception')) {
        errorMessage = 'Connection timed out. Please try again later.';
      }
      return {'success': false, 'message': errorMessage};
    }
  }

  static Future<Map<String, dynamic>> loginUser({
    required String identifier,
    required String password,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'mobile_or_email': identifier,
          'password': password,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        
        // Save user info to local SQLite to keep local auth logic working
        await DatabaseHelper.instance.saveOnlineUser(data['user']);
        
        return {'success': true, 'message': 'Login successful', 'user': data['user']};
      } else {
        final errorData = jsonDecode(response.body);
        return {'success': false, 'message': errorData['error'] ?? 'Login failed'};
      }
    } catch (e) {
      String errorMessage = 'An unexpected network error occurred. Please try again.';
      final eStr = e.toString().toLowerCase();
      if (eStr.contains('socketexception') || eStr.contains('connection refused') || eStr.contains('failed host lookup')) {
        errorMessage = 'Unable to connect to the server. Please check your internet connection.';
      } else if (eStr.contains('formatexception')) {
        errorMessage = 'Invalid response from server. The service might be temporarily down.';
      } else if (eStr.contains('timeoutexception')) {
        errorMessage = 'Connection timed out. Please try again later.';
      }
      return {'success': false, 'message': errorMessage};
    }
  }
}
