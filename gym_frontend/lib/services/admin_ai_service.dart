import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import 'auth_service.dart';

class AdminAIService {
  static Future<Map<String, String>> _headers() async {
    final token = await AuthService.getToken();
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  static Future<Map<String, dynamic>?> getGlobalAccuracy() async {
    try {
      final r = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/api/ai/retrain/accuracy'),
        headers: await _headers(),
      );
      if (r.statusCode == 200) return jsonDecode(r.body) as Map<String, dynamic>;
    } catch (_) {}
    return null;
  }

  static Future<Map<String, dynamic>?> getRetrainStatus() async {
    try {
      final r = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/api/ai/retrain/status'),
        headers: await _headers(),
      );
      if (r.statusCode == 200) return jsonDecode(r.body) as Map<String, dynamic>;
    } catch (_) {}
    return null;
  }

  static Future<Map<String, dynamic>?> getRetrainingData() async {
    try {
      final r = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/api/ai/retrain/data'),
        headers: await _headers(),
      );
      if (r.statusCode == 200) return jsonDecode(r.body) as Map<String, dynamic>;
    } catch (_) {}
    return null;
  }

  static Future<List<dynamic>> getRetrainHistory() async {
    try {
      final r = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/api/ai/retrain/history'),
        headers: await _headers(),
      );
      if (r.statusCode == 200) {
        final body = jsonDecode(r.body);
        if (body is List) return body;
        if (body is Map && body['history'] is List) return body['history'] as List;
      }
    } catch (_) {}
    return [];
  }

  static Future<Map<String, dynamic>> triggerRetrain() async {
    try {
      final r = await http.post(
        Uri.parse('${ApiConfig.baseUrl}/api/ai/retrain/trigger'),
        headers: await _headers(),
      );
      final data = jsonDecode(r.body) as Map<String, dynamic>;
      return {
        'success': r.statusCode == 200 && data['success'] != false,
        'data': data,
        'message': data['message'] ?? data['error'] ?? 'Terminé',
      };
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    }
  }
}
