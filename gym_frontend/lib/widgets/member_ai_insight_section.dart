import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/prediction_provider.dart';
import '../theme/app_colors.dart';
import '../utils/member_session_launcher.dart';
import '../utils/plan_ai_display_policy.dart';
import 'session/session_prediction_card.dart';
import 'ai_why_card.dart';
import 'empty_state.dart';

/// Bloc IA toujours visible : explication + résultat ou invitation à enregistrer une séance.
class MemberAiInsightSection extends ConsumerWidget {
  final int memberId;

  const MemberAiInsightSection({super.key, required this.memberId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final predictionAsync = ref.watch(lastPredictionProvider(memberId));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _header(),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.purpleLight,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Text(
            'L\'IA analyse vos séances enregistrées (effort, charge, profil) — ce ne sont pas des conseils médicaux.',
            style: TextStyle(color: AppColors.purple, fontSize: 11, height: 1.35),
          ),
        ),
        const SizedBox(height: 12),
        predictionAsync.when(
          loading: () => const EmptyState(
            icon: Icons.auto_awesome_outlined,
            title: 'Chargement de l\'analyse…',
            subtitle: 'Patientez un instant.',
            accentColor: AppColors.purple,
          ),
          error: (_, __) => _emptyNoSession(context),
          data: (prediction) {
            if (prediction == null) return _emptyNoSession(context);
            return FutureBuilder<bool>(
              future: PlanAiDisplayPolicy.hasActiveWorkoutPlan(
                memberId: memberId,
              ),
              builder: (context, planSnap) {
                final prioritizePlanRest = planSnap.data ?? false;
                return Column(
                  children: [
                    SessionPredictionCard(
                      prediction: prediction,
                      prioritizePlanRest: prioritizePlanRest,
                    ),
                    const SizedBox(height: 12),
                    AiWhyCard(
                      prediction: prediction,
                      prioritizePlanRest: prioritizePlanRest,
                    ),
                  ],
                );
              },
            );
          },
        ),
      ],
    );
  }

  Widget _header() {
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppColors.purple, AppColors.blue],
            ),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(
            Icons.auto_awesome_rounded,
            color: Colors.white,
            size: 16,
          ),
        ),
        const SizedBox(width: 10),
        const Text(
          'Analyse IA',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.text,
          ),
        ),
      ],
    );
  }

  Widget _emptyNoSession(BuildContext context) {
    return EmptyState(
      icon: Icons.auto_awesome_outlined,
      title: 'Pas encore d\'analyse',
      subtitle:
          'Enregistrez une séance pour obtenir fatigue, risque blessure et surcharge.',
      actionLabel: 'Démarrer une séance',
      accentColor: AppColors.purple,
      onAction: () => MemberSessionLauncher.showStartChooser(
        context,
        memberId: memberId,
      ),
    );
  }
}
