import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import 'auth_service.dart';
import '../data/workout_plan_data.dart';

/// API plans d'entraînement (catalogue + assignation coach / membre).
class WorkoutPlanService {
  static List<Map<String, dynamic>>? _templatesCache;

  static Future<Map<String, String>> _headers() async {
    final token = await AuthService.getToken();
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  static Future<List<Map<String, dynamic>>> fetchTemplates({
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh && _templatesCache != null) return _templatesCache!;

    try {
      final r = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/workout-plans/templates'),
        headers: await _headers(),
      );
      if (r.statusCode == 200) {
        final list = (jsonDecode(r.body) as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        _templatesCache = list;
        return list;
      }
    } catch (_) {}

    _templatesCache = WorkoutPlanData.plansWithKeys();
    return _templatesCache!;
  }

  static Future<Map<String, dynamic>?> fetchAssignment(int memberId) async {
    try {
      final r = await http.get(
        Uri.parse(
          '${ApiConfig.baseUrl}/workout-plans/members/$memberId/assignment',
        ),
        headers: await _headers(),
      );
      if (r.statusCode == 200) {
        final data = jsonDecode(r.body) as Map<String, dynamic>;
        if (data['hasAssignment'] == true) {
          return Map<String, dynamic>.from(
            data['assignment'] as Map<String, dynamic>,
          );
        }
      }
    } catch (_) {}
    return null;
  }

  static Future<Map<String, dynamic>?> fetchToday(int memberId) async {
    try {
      final r = await http.get(
        Uri.parse(
          '${ApiConfig.baseUrl}/workout-plans/members/$memberId/today',
        ),
        headers: await _headers(),
      );
      if (r.statusCode == 200) {
        return jsonDecode(r.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  static Future<bool> assignPlan({
    required int memberId,
    required String planKeyOrName,
    String? coachNotes,
  }) async {
    try {
      final r = await http.put(
        Uri.parse(
          '${ApiConfig.baseUrl}/workout-plans/members/$memberId/assignment',
        ),
        headers: await _headers(),
        body: jsonEncode({
          'planKey': planKeyOrName,
          if (coachNotes != null && coachNotes.isNotEmpty)
            'coachNotes': coachNotes,
        }),
      );
      return r.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<List<Map<String, dynamic>>> fetchPendingProposals(
    int memberId,
  ) async {
    try {
      final r = await http.get(
        Uri.parse(
          '${ApiConfig.baseUrl}/workout-plans/members/$memberId/proposals',
        ),
        headers: await _headers(),
      );
      if (r.statusCode == 200) {
        final data = jsonDecode(r.body) as Map<String, dynamic>;
        final list = data['proposals'] as List? ?? [];
        return list
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
      }
    } catch (_) {}
    return [];
  }

  static Future<bool> assignCustomPlan({
    required int memberId,
    required String displayName,
    required Map<String, dynamic> schedule,
    String? coachNotes,
  }) async {
    try {
      final r = await http.put(
        Uri.parse(
          '${ApiConfig.baseUrl}/workout-plans/members/$memberId/assignment',
        ),
        headers: await _headers(),
        body: jsonEncode({
          'custom': true,
          'displayName': displayName,
          'schedule': schedule,
          if (coachNotes != null && coachNotes.isNotEmpty)
            'coachNotes': coachNotes,
        }),
      );
      return r.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> proposePlan({
    required int memberId,
    required String planKeyOrName,
    String? coachNotes,
  }) async {
    try {
      final r = await http.post(
        Uri.parse(
          '${ApiConfig.baseUrl}/workout-plans/members/$memberId/proposals',
        ),
        headers: await _headers(),
        body: jsonEncode({
          'planKey': planKeyOrName,
          if (coachNotes != null && coachNotes.isNotEmpty)
            'coachNotes': coachNotes,
        }),
      );
      return r.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> proposeCustomPlan({
    required int memberId,
    required String displayName,
    required Map<String, dynamic> schedule,
    String? coachNotes,
  }) async {
    try {
      final r = await http.post(
        Uri.parse(
          '${ApiConfig.baseUrl}/workout-plans/members/$memberId/proposals',
        ),
        headers: await _headers(),
        body: jsonEncode({
          'custom': true,
          'displayName': displayName,
          'schedule': schedule,
          if (coachNotes != null && coachNotes.isNotEmpty)
            'coachNotes': coachNotes,
        }),
      );
      return r.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// Retire le plan actif chez un membre. Le coach ne peut retirer que
  /// les plans qu'il a lui-même proposés.
  static Future<bool> removeAssignment(int memberId) async {
    try {
      final r = await http.delete(
        Uri.parse(
          '${ApiConfig.baseUrl}/workout-plans/members/$memberId/assignment',
        ),
        headers: await _headers(),
      );
      return r.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> respondToProposal({
    required int memberId,
    required int proposalId,
    required bool accept,
  }) async {
    try {
      final r = await http.post(
        Uri.parse(
          '${ApiConfig.baseUrl}/workout-plans/members/$memberId/proposals/$proposalId/respond',
        ),
        headers: await _headers(),
        body: jsonEncode({'accept': accept}),
      );
      return r.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  static void clearCache() => _templatesCache = null;
}
