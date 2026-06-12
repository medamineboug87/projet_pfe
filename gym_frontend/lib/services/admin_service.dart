import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import 'auth_service.dart';

class AdminService {
  static Future<Map<String, String>> _headers() async {
    final token = await AuthService.getToken();
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  // ── Stats globales ──
  static Future<Map<String, dynamic>?> getStats() async {
    try {
      final response = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/admin/stats'),
        headers: await _headers(),
      );
      if (response.statusCode == 200) return jsonDecode(response.body);
      return null;
    } catch (_) {
      return null;
    }
  }

  // ── Tous les coachs ──
  static Future<List<dynamic>> getAllCoaches() async {
    try {
      final response = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/admin/coaches'),
        headers: await _headers(),
      );
      if (response.statusCode == 200) return jsonDecode(response.body);
      return [];
    } catch (_) {
      return [];
    }
  }

  // ── Coach par ID ──
  static Future<Map<String, dynamic>?> getCoachById(int coachId) async {
    try {
      final response = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/admin/coaches/$coachId'),
        headers: await _headers(),
      );
      if (response.statusCode == 200) return jsonDecode(response.body);
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Prix et durée (mois) par type — aligné backend AdminSubscriptionController.
  static ({double price, int durationMonths}) subscriptionDefaultsForType(
    String type,
  ) {
    switch (type.toUpperCase()) {
      case 'STANDARD':
        return (price: 150, durationMonths: 3);
      case 'PREMIUM':
        return (price: 300, durationMonths: 6);
      case 'ANNUAL':
        return (price: 490, durationMonths: 12);
      case 'BASIC':
      default:
        return (price: 60, durationMonths: 1);
    }
  }

  static String subscriptionTypeLabel(String type) {
    final d = subscriptionDefaultsForType(type);
    return '${type.toUpperCase()} — ${d.price.toInt()} DT / ${d.durationMonths} mois';
  }

  /// Tous les plans du catalogue admin (`GET /admin/plans`) — standards et personnalisés.
  static Future<List<Map<String, dynamic>>> fetchSubscriptionPlansForCreation() async {
    try {
      final response = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/admin/plans'),
        headers: await _headers(),
      );
      if (response.statusCode == 200) {
        final list = (jsonDecode(response.body) as List)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        list.sort((a, b) {
          final aActive = a['active'] == true ? 0 : 1;
          final bActive = b['active'] == true ? 0 : 1;
          if (aActive != bActive) return aActive.compareTo(bActive);
          return ((a['price'] as num?) ?? 0).compareTo((b['price'] as num?) ?? 0);
        });
        if (list.isNotEmpty) return list;
      }
    } catch (_) {}
    return _fallbackSubscriptionPlans();
  }

  @Deprecated('Use fetchSubscriptionPlansForCreation')
  static Future<List<Map<String, dynamic>>> fetchActiveSubscriptionPlans() =>
      fetchSubscriptionPlansForCreation();

  static List<Map<String, dynamic>> _fallbackSubscriptionPlans() {
    return ['BASIC', 'STANDARD', 'PREMIUM', 'ANNUAL'].map((name) {
      final d = subscriptionDefaultsForType(name);
      return {
        'name': name,
        'displayName': name,
        'price': d.price,
        'duration': d.durationMonths,
        'active': true,
      };
    }).toList();
  }

  static String planOptionLabel(Map<String, dynamic> plan) {
    final label = plan['displayName']?.toString() ?? plan['name']?.toString() ?? '—';
    final price = (plan['price'] as num?)?.toDouble() ?? 0;
    final duration = (plan['duration'] as num?)?.toInt() ?? 1;
    final inactive = plan['active'] != true ? ' (inactif)' : '';
    return '$label — ${price.toInt()} DT / $duration mois$inactive';
  }

  // ── Créer un membre (admin) ──
  static Future<Map<String, dynamic>> createMember({
    required String username,
    required String password,
    required String fullName,
    required int age,
    required String gender,
    required double weight,
    required double height,
    String? email,
    String? phone,
    String subscriptionType = 'BASIC',
    double? subscriptionPrice,
    int? subscriptionDuration,
    bool activateSubscription = true,
    int? coachId,
  }) async {
    final defaults = subscriptionDefaultsForType(subscriptionType);
    final price = subscriptionPrice ?? defaults.price;
    final duration = subscriptionDuration ?? defaults.durationMonths;
    try {
      final response = await http.post(
        Uri.parse('${ApiConfig.baseUrl}/admin/members'),
        headers: await _headers(),
        body: jsonEncode({
          'username': username,
          'password': password,
          'fullName': fullName,
          'age': age,
          'gender': gender,
          'weight': weight,
          'height': height,
          if (email != null && email.isNotEmpty) 'email': email,
          if (phone != null && phone.isNotEmpty) 'phone': phone,
          'subscriptionType': subscriptionType,
          'subscriptionPrice': price,
          'subscriptionDuration': duration,
          'activateSubscription': activateSubscription,
          if (coachId != null) 'coachId': coachId,
        }),
      );
      if (response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      final err = jsonDecode(response.body);
      return {'success': false, 'message': err['error'] ?? 'Erreur'};
    } catch (_) {
      return {'success': false, 'message': 'Serveur inaccessible'};
    }
  }

  // ── Modifier un membre (admin) ──
  static Future<Map<String, dynamic>> updateMember({
    required int memberId,
    required String fullName,
    required int age,
    required String gender,
    required double weight,
    required double height,
    String? email,
    String? phone,
    int? coachId,
  }) async {
    try {
      final response = await http.put(
        Uri.parse('${ApiConfig.baseUrl}/admin/members/$memberId'),
        headers: await _headers(),
        body: jsonEncode({
          'fullName': fullName,
          'age': age,
          'gender': gender,
          'weight': weight,
          'height': height,
          if (email != null) 'email': email,
          if (phone != null) 'phone': phone,
          if (coachId != null) 'coachId': coachId,
        }),
      );
      if (response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      final err = jsonDecode(response.body);
      return {'success': false, 'message': err['error'] ?? 'Erreur'};
    } catch (_) {
      return {'success': false, 'message': 'Serveur inaccessible'};
    }
  }

  // ── Tous les membres ──
  static Future<List<dynamic>> getAllMembers() async {
    try {
      final response = await http.get(
        Uri.parse('${ApiConfig.baseUrl}/admin/members'),
        headers: await _headers(),
      );
      if (response.statusCode == 200) return jsonDecode(response.body);
      return [];
    } catch (_) {
      return [];
    }
  }

  // ── Créer un coach ──
  static Future<Map<String, dynamic>> createCoach({
    required String username,
    required String password,
    required String fullName,
    required String email,
    required String phone,
    required int experience,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('${ApiConfig.baseUrl}/admin/coaches'),
        headers: await _headers(),
        body: jsonEncode({
          'username': username,
          'password': password,
          'fullName': fullName,
          'email': email,
          'phone': phone,
          'experience': experience,
        }),
      );
      if (response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      final error = jsonDecode(response.body);
      return {'success': false, 'message': error['error'] ?? 'Erreur'};
    } catch (_) {
      return {'success': false, 'message': 'Serveur inaccessible'};
    }
  }

  // ════════════════════════════════════════════════════════
  // ── MODIFIER UN COACH ──
  // ════════════════════════════════════════════════════════
  static Future<Map<String, dynamic>> updateCoach({
    required int coachId,
    required String fullName,
    required String email,
    required String phone,
    required int experience,
  }) async {
    try {
      // Basic validations on the client side too
      if (fullName.trim().isEmpty) {
        return {'success': false, 'message': 'Le nom complet est requis'};
      }
      if (email.trim().isEmpty || !email.contains('@')) {
        return {'success': false, 'message': 'Email invalide'};
      }
      if (experience < 0) {
        return {
          'success': false,
          'message': "L'expérience ne peut pas être négative",
        };
      }

      final response = await http
          .put(
            Uri.parse('${ApiConfig.baseUrl}/admin/coaches/$coachId'),
            headers: await _headers(),
            body: jsonEncode({
              'fullName': fullName.trim(),
              'email': email.trim().toLowerCase(),
              'phone': phone.trim(),
              'experience': experience,
            }),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return {
          'success': true,
          'data': data,
          'message': data['message'] ?? 'Coach mis à jour',
        };
      }
      try {
        final err = jsonDecode(response.body);
        return {
          'success': false,
          'message': err['error'] ?? 'Erreur de mise à jour',
        };
      } catch (_) {
        return {
          'success': false,
          'message': 'Erreur serveur (${response.statusCode})',
        };
      }
    } catch (e) {
      return {'success': false, 'message': 'Serveur inaccessible'};
    }
  }

  // ════════════════════════════════════════════════════════
  // ── ACTIVER / DÉSACTIVER UN COACH ──
  // ════════════════════════════════════════════════════════
  static Future<Map<String, dynamic>> toggleCoachActive(int coachId) async {
    try {
      final response = await http
          .post(
            Uri.parse(
              '${ApiConfig.baseUrl}/admin/coaches/$coachId/toggle-active',
            ),
            headers: await _headers(),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return {
          'success': true,
          'active': data['active'],
          'message': data['message'],
        };
      }
      try {
        final err = jsonDecode(response.body);
        return {'success': false, 'message': err['error'] ?? 'Erreur'};
      } catch (_) {
        return {'success': false, 'message': 'Erreur serveur'};
      }
    } catch (_) {
      return {'success': false, 'message': 'Serveur inaccessible'};
    }
  }

  // ════════════════════════════════════════════════════════
  // ── HISTORIQUE DES MODIFICATIONS ──
  // ════════════════════════════════════════════════════════
  static Future<Map<String, dynamic>?> getCoachHistory(int coachId) async {
    try {
      final response = await http
          .get(
            Uri.parse('${ApiConfig.baseUrl}/admin/coaches/$coachId/history'),
            headers: await _headers(),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) return jsonDecode(response.body);
      return null;
    } catch (_) {
      return null;
    }
  }

  // ── Supprimer un coach ──
  static Future<bool> deleteCoach(int coachId) async {
    try {
      final response = await http.delete(
        Uri.parse('${ApiConfig.baseUrl}/admin/coaches/$coachId'),
        headers: await _headers(),
      );
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  // ── Supprimer un membre ──
  static Future<bool> deleteMember(int memberId) async {
    try {
      final response = await http.delete(
        Uri.parse('${ApiConfig.baseUrl}/admin/members/$memberId'),
        headers: await _headers(),
      );
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }
}
