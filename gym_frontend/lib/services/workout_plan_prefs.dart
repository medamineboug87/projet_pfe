import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/workout_plan_data.dart';
import 'auth_service.dart';
import 'workout_plan_service.dart';

class TodayPlanSuggestion {
  final String planName;
  final String planKey;
  final String dayLabel;
  final String sessionType;
  final List<String> muscles;
  final bool isRestDay;
  final String? source;
  final String? coachNotes;

  const TodayPlanSuggestion({
    required this.planName,
    required this.planKey,
    required this.dayLabel,
    required this.sessionType,
    required this.muscles,
    required this.isRestDay,
    this.source,
    this.coachNotes,
  });

  bool get assignedByCoach => source == 'COACH';
}

abstract final class WorkoutPlanPrefs {
  static const _keyPlanKey = 'adopted_plan_key';
  static const _keyPlanName = 'adopted_plan_name';
  static const _keySource = 'adopted_plan_source';
  static const _keyNotes = 'adopted_plan_notes';

  static Future<String?> getAdoptedPlanKey() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyPlanKey);
  }

  static Future<String?> getAdoptedPlan() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyPlanName);
  }

  static Future<void> _cacheAssignment(Map<String, dynamic> assignment) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyPlanKey, assignment['planKey']?.toString() ?? '');
    await prefs.setString(
      _keyPlanName,
      assignment['displayName']?.toString() ?? assignment['planKey']?.toString() ?? '',
    );
    await prefs.setString(_keySource, assignment['source']?.toString() ?? 'SELF');
    final notes = assignment['coachNotes']?.toString();
    if (notes != null && notes.isNotEmpty) {
      await prefs.setString(_keyNotes, notes);
    } else {
      await prefs.remove(_keyNotes);
    }
  }

  static Future<void> clearCache() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyPlanKey);
    await prefs.remove(_keyPlanName);
    await prefs.remove(_keySource);
    await prefs.remove(_keyNotes);
  }

  /// Synchronise le plan membre depuis l'API (source de vérité).
  static Future<void> syncFromServer(int memberId) async {
    final assignment = await WorkoutPlanService.fetchAssignment(memberId);
    if (assignment != null) {
      await _cacheAssignment(assignment);
    } else {
      await clearCache();
    }
  }

  static Future<bool> hasAdoptedPlan() async {
    final key = await getAdoptedPlanKey();
    return key != null && key.isNotEmpty;
  }

  static Future<bool> setAdoptedPlan(
    String planKeyOrName, {
    int? memberId,
    String? coachNotes,
  }) async {
    final id = memberId ?? await AuthService.getMemberId();
    final ok = await WorkoutPlanService.assignPlan(
      memberId: id,
      planKeyOrName: planKeyOrName,
      coachNotes: coachNotes,
    );
    if (ok) await syncFromServer(id);
    return ok;
  }

  static Future<TodayPlanSuggestion?> getTodaySuggestion({int? memberId}) async {
    final id = memberId ?? await AuthService.getMemberId();

    final apiToday = await WorkoutPlanService.fetchToday(id);
    if (apiToday != null && apiToday['hasAssignment'] == true) {
      final assignment = apiToday['assignment'] as Map<String, dynamic>?;
      if (assignment != null) await _cacheAssignment(assignment);

      final muscles = (apiToday['muscles'] as List?)
              ?.map((e) => e.toString())
              .toList() ??
          [];

      return TodayPlanSuggestion(
        planName: apiToday['planName']?.toString() ?? '',
        planKey: assignment?['planKey']?.toString() ?? '',
        dayLabel: apiToday['dayLabel']?.toString() ?? WorkoutPlanData.todayFrench(),
        sessionType: apiToday['sessionType']?.toString() ?? '',
        muscles: muscles,
        isRestDay: apiToday['isRestDay'] == true,
        source: assignment?['source']?.toString(),
        coachNotes: assignment?['coachNotes']?.toString(),
      );
    }

    final planKey = await getAdoptedPlanKey();
    if (planKey == null || planKey.isEmpty) return null;

    final plan = WorkoutPlanData.planByKey(planKey);
    if (plan == null) return null;

    final prefs = await SharedPreferences.getInstance();
    final day = WorkoutPlanData.todayFrench();
    final schedule = plan['schedule'] as Map<String, dynamic>;
    final dayData = schedule[day] as Map<String, dynamic>?;
    if (dayData == null) return null;

    final type = dayData['type']?.toString() ?? '';
    final musclesRaw = dayData['muscles']?.toString() ?? '';
    final isRest = type == 'REPOS' || musclesRaw.isEmpty;

    return TodayPlanSuggestion(
      planName: plan['name'] as String,
      planKey: planKey,
      dayLabel: day,
      sessionType: type,
      muscles: isRest ? [] : _parseMuscles(musclesRaw),
      isRestDay: isRest,
      source: prefs.getString(_keySource),
      coachNotes: prefs.getString(_keyNotes),
    );
  }

  /// Prochaine séance planifiée après aujourd'hui (ignore les jours REPOS).
  static Future<TodayPlanSuggestion?> getNextTrainingSuggestion({
    int? memberId,
  }) async {
    final id = memberId ?? await AuthService.getMemberId();
    final resolved = await _resolvePlanContext(id);
    if (resolved == null) return null;

    final schedule = resolved.schedule;

    final prefs = await SharedPreferences.getInstance();

    for (var offset = 1; offset <= 7; offset++) {
      final day = WorkoutPlanData.dayAtOffset(offset);
      final dayData = schedule[day] as Map<String, dynamic>?;
      if (dayData == null) continue;

      final type = dayData['type']?.toString() ?? '';
      final musclesRaw = dayData['muscles']?.toString() ?? '';
      final isRest = type == 'REPOS' || musclesRaw.isEmpty;
      if (isRest) continue;

      return TodayPlanSuggestion(
        planName: resolved.planName,
        planKey: resolved.planKey,
        dayLabel: day,
        sessionType: type,
        muscles: _parseMuscles(musclesRaw),
        isRestDay: false,
        source: resolved.source ?? prefs.getString(_keySource),
        coachNotes: resolved.coachNotes ?? prefs.getString(_keyNotes),
      );
    }
    return null;
  }

  static Future<_PlanContext?> _resolvePlanContext(int memberId) async {
    final assignment = await WorkoutPlanService.fetchAssignment(memberId);
    if (assignment != null) {
      await _cacheAssignment(assignment);
      final planType = assignment['planType']?.toString() ?? 'STANDARD';
      Map<String, dynamic>? schedule;

      if (planType == 'CUSTOM') {
        schedule = _scheduleFromCustomJson(
          assignment['customTemplateJson']?.toString(),
        );
      } else {
        final planKey = assignment['planKey']?.toString() ?? '';
        final templates = await WorkoutPlanService.fetchTemplates();
        for (final t in templates) {
          if (t['planKey']?.toString() == planKey) {
            schedule = t['schedule'] as Map<String, dynamic>?;
            break;
          }
        }
        schedule ??= WorkoutPlanData.planByKey(planKey)?['schedule']
            as Map<String, dynamic>?;
      }

      if (schedule == null) return null;

      return _PlanContext(
        planName: assignment['displayName']?.toString() ??
            assignment['planKey']?.toString() ??
            '',
        planKey: assignment['planKey']?.toString() ?? '',
        schedule: schedule,
        source: assignment['source']?.toString(),
        coachNotes: assignment['coachNotes']?.toString(),
      );
    }

    final planKey = await getAdoptedPlanKey();
    if (planKey == null || planKey.isEmpty) return null;
    final plan = WorkoutPlanData.planByKey(planKey);
    if (plan == null) return null;

    return _PlanContext(
      planName: plan['name'] as String,
      planKey: planKey,
      schedule: plan['schedule'] as Map<String, dynamic>,
    );
  }

  static Map<String, dynamic>? _scheduleFromCustomJson(String? json) {
    if (json == null || json.isEmpty) return null;
    try {
      final parsed = jsonDecode(json) as Map<String, dynamic>;
      return parsed['schedule'] as Map<String, dynamic>?;
    } catch (_) {
      return null;
    }
  }

  static List<String> _parseMuscles(String raw) {
    final parts = raw.split('+').map((s) => s.trim()).where((s) => s.isNotEmpty);
    final out = <String>[];
    for (final p in parts) {
      out.addAll(_aliasExpand(p));
    }
    return out.toSet().toList();
  }

  static List<String> _aliasExpand(String part) {
    final lower = part.toLowerCase();
    if (lower.contains('bras')) return ['Biceps', 'Triceps'];
    if (lower == 'ischio') return ['Ischio-jambiers'];
    if (lower.contains('tout le corps') || lower.contains('full')) {
      return ['Pectoraux', 'Dorsaux', 'Quadriceps'];
    }
    return [part];
  }
}

class _PlanContext {
  final String planName;
  final String planKey;
  final Map<String, dynamic> schedule;
  final String? source;
  final String? coachNotes;

  const _PlanContext({
    required this.planName,
    required this.planKey,
    required this.schedule,
    this.source,
    this.coachNotes,
  });
}
