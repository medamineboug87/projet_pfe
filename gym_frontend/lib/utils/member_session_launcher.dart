import 'package:flutter/material.dart';
import '../screens/new_session_screen.dart';
import '../services/workout_plan_prefs.dart';
import '../theme/app_colors.dart';
import 'subscription_status.dart';

/// Point d'entrée unique : démarrage de séance, muscles pré-remplis si plan actif.
abstract final class MemberSessionLauncher {
  static Future<bool?> openSession(
    BuildContext context, {
    required int memberId,
    List<String>? initialMuscles,
    bool skipMuscleStep = false,
  }) {
    return Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => NewSessionScreen(
          memberId: memberId,
          initialMuscles: initialMuscles,
          skipMuscleStep: skipMuscleStep,
        ),
      ),
    );
  }

  static Future<void> showStartChooser(
    BuildContext context, {
    required int memberId,
    bool allowOnRestDay = true,
    void Function(bool? sessionSaved)? onSessionFinished,
  }) async {
    final plan = await WorkoutPlanPrefs.getTodaySuggestion();
    final isRest = plan?.isRestDay == true;

    if (!context.mounted) return;

    if (isRest && !allowOnRestDay) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Jour de repos prévu dans votre plan.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _StartSheet(
        isRestDay: isRest,
        planLabel: plan != null && !plan.isRestDay
            ? '${WorkoutPlanStatus.sessionTypeLabel(plan.sessionType)} — ${plan.muscles.join(', ')}'
            : null,
        onStartWithPlan: () {
          Navigator.pop(ctx);
          final muscles =
              plan != null && !plan.isRestDay ? plan.muscles : null;
          _openAfterSheet(
            context,
            openSession(
              context,
              memberId: memberId,
              initialMuscles: muscles,
              skipMuscleStep: muscles != null && muscles.isNotEmpty,
            ),
            onSessionFinished,
          );
        },
        onStartManual: () {
          Navigator.pop(ctx);
          _openAfterSheet(
            context,
            openSession(context, memberId: memberId),
            onSessionFinished,
          );
        },
        onStartDespiteRest: isRest
            ? () {
                Navigator.pop(ctx);
                _openAfterSheet(
                  context,
                  openSession(context, memberId: memberId),
                  onSessionFinished,
                );
              }
            : null,
      ),
    );
  }

  static Future<bool?> openSimilarToLast(
    BuildContext context, {
    required int memberId,
    required String? targetMuscles,
  }) {
    final muscles = _parseMuscles(targetMuscles);
    return openSession(
      context,
      memberId: memberId,
      initialMuscles: muscles.isNotEmpty ? muscles : null,
      skipMuscleStep: muscles.isNotEmpty,
    );
  }

  static void _openAfterSheet(
    BuildContext context,
    Future<bool?> sessionFuture,
    void Function(bool? sessionSaved)? onSessionFinished,
  ) {
    sessionFuture.then((saved) {
      if (context.mounted) onSessionFinished?.call(saved);
    });
  }

  static List<String> _parseMuscles(String? raw) {
    if (raw == null || raw.trim().isEmpty) return [];
    return raw
        .split(RegExp(r'[,;]'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }
}

class _StartSheet extends StatelessWidget {
  final bool isRestDay;
  final String? planLabel;
  final VoidCallback onStartWithPlan;
  final VoidCallback onStartManual;
  final VoidCallback? onStartDespiteRest;

  const _StartSheet({
    required this.isRestDay,
    this.planLabel,
    required this.onStartWithPlan,
    required this.onStartManual,
    this.onStartDespiteRest,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Démarrer une séance',
            style: TextStyle(
              color: AppColors.text,
              fontWeight: FontWeight.w800,
              fontSize: 18,
            ),
          ),
          if (isRestDay) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.orangeLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'Votre plan prévoit un jour de repos aujourd\'hui.',
                style: TextStyle(color: AppColors.orange, fontSize: 13),
              ),
            ),
          ] else if (planLabel != null) ...[
            const SizedBox(height: 8),
            Text(
              'Plan du jour : $planLabel',
              style: const TextStyle(color: AppColors.textSub, fontSize: 12),
            ),
          ],
          const SizedBox(height: 20),
          _OptionTile(
            icon: Icons.fitness_center_rounded,
            color: AppColors.primary,
            title: 'Nouvelle séance',
            subtitle: planLabel != null && !isRestDay
                ? 'Muscles du plan déjà sélectionnés — exercices et analyse IA'
                : 'Muscles, exercices du catalogue, analyse IA',
            onTap: planLabel != null && !isRestDay
                ? onStartWithPlan
                : onStartManual,
          ),
          if (planLabel != null && !isRestDay) ...[
            const SizedBox(height: 10),
            TextButton(
              onPressed: onStartManual,
              child: const Text('Autre séance (choisir les muscles)'),
            ),
          ],
          if (onStartDespiteRest != null) ...[
            const SizedBox(height: 4),
            TextButton(
              onPressed: onStartDespiteRest,
              child: const Text('S\'entraîner quand même'),
            ),
          ],
        ],
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _OptionTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(icon, color: color, size: 28),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: AppColors.text,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: AppColors.textSub,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: color),
            ],
          ),
        ),
      ),
    );
  }
}
