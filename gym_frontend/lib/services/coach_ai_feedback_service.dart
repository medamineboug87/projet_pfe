import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import 'auth_service.dart';
import 'coach_service.dart';

class CoachAIFeedbackService {
  static Future<Map<String, String>> _headers() async {
    final token = await AuthService.getToken();
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  /// Stats globales limitées aux membres assignés au coach (backend filtre si COACH).
  static Future<Map<String, dynamic>?> getGlobalAccuracyStats(int coachId) async {
    try {
      final response = await http
          .get(
            Uri.parse('${ApiConfig.baseUrl}/api/ai/feedback/accuracy'),
            headers: await _headers(),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Statistiques par membre — uniquement l'effectif du coach.
  static Future<List<Map<String, dynamic>>> getMembersAccuracyStats(
    int coachId,
  ) async {
    try {
      final assigned = await CoachService.getMembersByCoach(coachId);
      if (assigned.isEmpty) return [];

      final statsResults = await Future.wait(
        assigned.map((member) async {
          final memberId = member['id'];
          final memberName = member['fullName'];

          try {
            final response = await http
                .get(
                  Uri.parse(
                    '${ApiConfig.baseUrl}/api/ai/feedback/accuracy/member/$memberId',
                  ),
                  headers: await _headers(),
                )
                .timeout(const Duration(seconds: 5));

            if (response.statusCode == 200) {
              final data = jsonDecode(response.body) as Map<String, dynamic>;
              return {'memberId': memberId, 'memberName': memberName, ...data};
            }
          } catch (_) {}

          return {
            'memberId': memberId,
            'memberName': memberName,
            'fatigue': {'accuracyValue': 0.0, 'accuracy': '0.0%'},
            'injury': {'accuracyValue': 0.0, 'accuracy': '0.0%'},
            'averageRating': null,
            'correctionsCount': 0,
          };
        }),
      );

      final stats = List<Map<String, dynamic>>.from(statsResults);
      stats.sort(
        (a, b) =>
            (b['correctionsCount'] ?? 0).compareTo(a['correctionsCount'] ?? 0),
      );
      return stats;
    } catch (_) {
      return [];
    }
  }

  /// Feedbacks récents — membres assignés au coach seulement.
  static Future<Map<int, List<Map<String, dynamic>>>> getRecentFeedbacksByMember(
    int coachId,
  ) async {
    try {
      final assigned = await CoachService.getMembersByCoach(coachId);
      final allowedIds = assigned
          .map((m) => (m['id'] as num).toInt())
          .toSet();
      if (allowedIds.isEmpty) return {};

      final response = await http
          .get(
            Uri.parse(
              '${ApiConfig.baseUrl}/api/ai/feedback/corrections?size=50',
            ),
            headers: await _headers(),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) return {};

      final data = jsonDecode(response.body);
      final feedbacks = data['data'] as List? ?? [];

      final Map<int, List<Map<String, dynamic>>> result = {};

      for (final fb in feedbacks) {
        final memberId = fb['memberId'];
        if (memberId == null) continue;
        final id = (memberId as num).toInt();
        if (!allowedIds.contains(id)) continue;
        result.putIfAbsent(id, () => []);
        result[id]!.add(Map<String, dynamic>.from(fb as Map));
      }

      for (final entry in result.entries) {
        entry.value.sort((a, b) {
          final dateA = a['createdAt'] != null
              ? DateTime.tryParse(a['createdAt'].toString())
              : null;
          final dateB = b['createdAt'] != null
              ? DateTime.tryParse(b['createdAt'].toString())
              : null;
          if (dateA == null && dateB == null) return 0;
          if (dateA == null) return 1;
          if (dateB == null) return -1;
          return dateB.compareTo(dateA);
        });
      }

      return result;
    } catch (_) {
      return {};
    }
  }
}
