import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'dart:io' show Platform;
import 'package:http/http.dart' as http;

class ApiService {
  // Automatically determine the correct local API address depending on platform
  static String get baseUrl {
    if (kIsWeb) {
      return 'http://localhost:8000';
    }
    try {
      if (Platform.isAndroid) {
        return 'http://10.0.2.2:8000'; // Loopback address for Android Emulator to host localhost
      }
    } catch (e) {
      // In case platform checks fail
    }
    return 'http://localhost:8000'; // Default for iOS Simulator / Desktop / Web
  }

  // Helper to parse potential list of validation errors or simple string errors from backend
  static String _parseErrorDetail(dynamic detail, String defaultMessage) {
    if (detail == null) return defaultMessage;
    if (detail is String) return detail;
    if (detail is List) {
      try {
        return detail.map((e) {
          if (e is Map && e.containsKey('msg')) {
            return e['msg'].toString();
          }
          return e.toString();
        }).join(', ');
      } catch (_) {
        return detail.toString();
      }
    }
    return detail.toString();
  }

  // Register a new user
  static Future<Map<String, dynamic>> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final url = Uri.parse('$baseUrl/api/auth/register');
    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'user_name': name,
          'user_email': email,
          'user_password': password,
        }),
      );
      
      final Map<String, dynamic> responseData = jsonDecode(response.body);
      if (response.statusCode == 201 || response.statusCode == 200) {
        return {'success': true, ...responseData};
      } else {
        return {
          'success': false,
          'message': _parseErrorDetail(responseData['detail'], 'Registrasi gagal.')
        };
      }
    } catch (e) {
      return {
        'success': false,
        'message': 'Tidak dapat terhubung ke server backend ($baseUrl). Pastikan server menyala.'
      };
    }
  }

  // Login a user
  static Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    final url = Uri.parse('$baseUrl/api/auth/login');
    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'user_email': email,
          'user_password': password,
        }),
      );

      final Map<String, dynamic> responseData = jsonDecode(response.body);
      if (response.statusCode == 200) {
        return {'success': true, ...responseData};
      } else {
        return {
          'success': false,
          'message': _parseErrorDetail(responseData['detail'], 'Email atau password salah.')
        };
      }
    } catch (e) {
      return {
        'success': false,
        'message': 'Tidak dapat terhubung ke server backend ($baseUrl). Pastikan server menyala.'
      };
    }
  }

  // Logout a user
  static Future<Map<String, dynamic>> logout({required int userId}) async {
    final url = Uri.parse('$baseUrl/api/auth/logout');
    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'user_id': userId,
        }),
      );

      final Map<String, dynamic> responseData = jsonDecode(response.body);
      if (response.statusCode == 200) {
        return {'success': true, ...responseData};
      } else {
        return {
          'success': false,
          'message': _parseErrorDetail(responseData['detail'], 'Logout gagal.')
        };
      }
    } catch (e) {
      return {
        'success': false,
        'message': 'Tidak dapat terhubung ke server backend ($baseUrl).'
      };
    }
  }

  // Get scan history for a user
  static Future<Map<String, dynamic>> getHistory({required int userId}) async {
    final url = Uri.parse('$baseUrl/api/history/user/$userId');
    try {
      final response = await http.get(url);
      final Map<String, dynamic> responseData = jsonDecode(response.body);
      
      if (response.statusCode == 200) {
        return {'success': true, 'histories': responseData['histories'] ?? []};
      } else {
        return {
          'success': false,
          'message': _parseErrorDetail(responseData['detail'], 'Gagal mengambil riwayat.')
        };
      }
    } catch (e) {
      return {
        'success': false,
        'message': 'Gagal mengambil data dari server backend.'
      };
    }
  }

  // Save scan result to history
  static Future<Map<String, dynamic>> createHistory({
    required int userId,
    required String predictionName,
    required String prediction,
  }) async {
    final url = Uri.parse('$baseUrl/api/history/');
    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'user_id': userId,
          'prediction_name': predictionName,
          'prediction': prediction,
        }),
      );

      final Map<String, dynamic> responseData = jsonDecode(response.body);
      if (response.statusCode == 201 || response.statusCode == 200) {
        return {'success': true, ...responseData};
      } else {
        return {
          'success': false,
          'message': _parseErrorDetail(responseData['detail'], 'Gagal menyimpan riwayat.')
        };
      }
    } catch (e) {
      return {
        'success': false,
        'message': 'Gagal menyimpan riwayat ke server backend.'
      };
    }
  }
}
