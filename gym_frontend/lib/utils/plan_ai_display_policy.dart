import '../services/workout_plan_prefs.dart';

/// Règles d'affichage quand un programme hebdomadaire est actif :
/// le calendrier du plan prime pour le repos ; l'IA garde fatigue, blessure et surcharge.
abstract final class PlanAiDisplayPolicy {
  /// Membre avec plan adopté ou assigné par un coach.
  static Future<bool> hasActiveWorkoutPlan({int? memberId}) async {
    if (await WorkoutPlanPrefs.hasAdoptedPlan()) return true;
    final today = await WorkoutPlanPrefs.getTodaySuggestion(memberId: memberId);
    return today != null;
  }

  /// Alerte de sécurité : blessure élevée ou surcharge critique.
  static bool isCriticalAiRisk(Map<String, dynamic> prediction) {
    final injury = prediction['injury'] as Map<String, dynamic>?;
    final overload = prediction['overload'] as Map<String, dynamic>?;

    final injuryLbl = injury?['label']?.toString().toLowerCase() ?? '';
    final injuryRisk = (injury?['riskLevel'] ?? injury?['risk_level'])
            ?.toString()
            .toUpperCase() ??
        '';

    if (injuryLbl.contains('élevé') ||
        injuryRisk == 'HIGH' ||
        injuryRisk == 'ÉLEVÉ') {
      return true;
    }

    final overloadRisk = (overload?['riskLevel'] ?? overload?['risk_level'])
            ?.toString()
            .toUpperCase() ??
        '';

    return overloadRisk == 'CRITIQUE' || overloadRisk == 'CRITICAL';
  }

  /// Masquer le calendrier de repos IA (jours restants + message récupération complète).
  static bool shouldHideAiRestCalendar(bool hasActivePlan) => hasActivePlan;

  static String planFollowUpMessage() =>
      'Votre programme définit les jours de repos. Allégez l\'effort '
      'à la prochaine séance si vous vous sentez encore fatigué.';

  static String criticalOverrideMessage() =>
      'Risque élevé détecté — repos conseillé malgré votre planning. '
      'Consultez votre coach si besoin.';
}
