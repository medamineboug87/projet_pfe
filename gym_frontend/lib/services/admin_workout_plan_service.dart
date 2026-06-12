import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import 'auth_service.dart';

class AdminWorkoutPlanService {
  static Future<Map<String, String>> _headers() async {
    final token = await AuthService.getToken();
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  static Future<List<dynamic>> listTemplates() async {
    try {
      final r = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/admin/workout-plans'),
        headers: await _headers(),
      );
      if (r.statusCode == 200) return jsonDecode(r.body) as List;
    } catch (_) {}
    return [];
  }

  static Future<List<dynamic>> listAssignments() async {
    try {
      final r = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/admin/workout-plans/assignments'),
        headers: await _headers(),
      );
      if (r.statusCode == 200) return jsonDecode(r.body) as List;
    } catch (_) {}
    return [];
  }

  static Future<Map<String, dynamic>> createTemplate(
    Map<String, dynamic> body,
  ) async {
    try {
      final r = await http.post(
        Uri.parse('${ApiConfig.baseUrl}/admin/workout-plans'),
        headers: await _headers(),
        body: jsonEncode(body),
      );
      if (r.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(r.body)};
      }
      final err = jsonDecode(r.body);
      return {'success': false, 'message': err['error'] ?? 'Erreur'};
    } catch (_) {
      return {'success': false, 'message': 'Serveur inaccessible'};
    }
  }

  static Future<Map<String, dynamic>> updateTemplate(
    int id,
    Map<String, dynamic> body,
  ) async {
    try {
      final r = await http.put(
        Uri.parse('${ApiConfig.baseUrl}/admin/workout-plans/$id'),
        headers: await _headers(),
        body: jsonEncode(body),
      );
      if (r.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(r.body)};
      }
      final err = jsonDecode(r.body);
      return {'success': false, 'message': err['error'] ?? 'Erreur'};
    } catch (_) {
      return {'success': false, 'message': 'Serveur inaccessible'};
    }
  }

  static Future<bool> setActive(int id, bool active) async {
    try {
      final url = active
          ? '${ApiConfig.baseUrl}/admin/workout-plans/$id/activate'
          : '${ApiConfig.baseUrl}/admin/workout-plans/$id';
      final r = active
          ? await http.post(Uri.parse(url), headers: await _headers())
          : await http.delete(Uri.parse(url), headers: await _headers());
      return r.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

}
