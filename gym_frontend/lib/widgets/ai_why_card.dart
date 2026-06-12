import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../utils/feedback_constants.dart';

/// Explique en langage simple les facteurs de la prédiction IA.
class AiWhyCard extends StatelessWidget {
  final Map<String, dynamic> prediction;

  /// Ne pas expliquer les jours de repos IA quand un programme est actif.
  final bool prioritizePlanRest;

  const AiWhyCard({
    super.key,
    required this.prediction,
    this.prioritizePlanRest = false,
  });

  List<String> _buildReasons() {
    final reasons = <String>[];
    final fatigue = prediction['fatigue'] as Map<String, dynamic>?;
    final injury = prediction['injury'] as Map<String, dynamic>?;
    final overload = prediction['overload'] as Map<String, dynamic>?;

    final multipliers = fatigue?['multipliers_applied'] as Map<String, dynamic>?;
    if (multipliers != null) {
      final sleep = multipliers['sleep'];
      if (sleep is num && sleep > 1.05) {
        reasons.add('Sommeil insuffisant (nuit ou habitude).');
      }
      final pain = multipliers['pain'];
      if (pain is num && pain > 1.05) {
        reasons.add('Gêne ou douleur signalée après la séance.');
      }
    }

    final feeling = prediction['sessionFeeling'] as String?;
    if (feeling != null && feeling != 'GOOD' && feeling != 'GREAT') {
      reasons.add(
        'Ressenti : ${FeedbackConstants.sessionFeelingLabel(feeling)}.',
      );
    }

    final rpe = prediction['perceivedExertion'];
    if (rpe is num && rpe >= 8) {
      reasons.add('Effort élevé (RPE ${rpe.round()}/10).');
    }

    final risk = overload?['riskLevel'] ?? overload?['risk_level'];
    if (risk == 'HIGH' || risk == 'ÉLEVÉ') {
      reasons.add('Charge d\'entraînement élevée cette semaine.');
    }

    final injuryLbl = injury?['label']?.toString() ?? '';
    if (injuryLbl.toLowerCase().contains('élevé')) {
      reasons.add('Risque blessure estimé plus haut que la normale.');
    }

    if (!prioritizePlanRest) {
      final restDays = prediction['remainingRestDays'];
      if (restDays is num && restDays > 0) {
        reasons.add('Certains muscles ont encore besoin de repos.');
      }
    }

    if (reasons.isEmpty) {
      reasons.add('Profil et dernière séance dans une zone normale.');
      reasons.add('Continuez à enregistrer vos séances pour affiner l\'analyse.');
    }

    return reasons.take(4).toList();
  }

  @override
  Widget build(BuildContext context) {
    final reasons = _buildReasons();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.purpleLight,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.purple.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.lightbulb_outline_rounded, color: AppColors.purple, size: 18),
              SizedBox(width: 8),
              Text(
                'Pourquoi cette analyse ?',
                style: TextStyle(
                  color: AppColors.text,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...reasons.map(
            (r) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('• ', style: TextStyle(color: AppColors.purple)),
                  Expanded(
                    child: Text(
                      r,
                      style: const TextStyle(
                        color: AppColors.text,
                        fontSize: 12,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
