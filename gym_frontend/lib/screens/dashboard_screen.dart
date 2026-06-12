// lib/screens/dashboard_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/member_provider.dart';
import '../providers/session_provider.dart';
import '../providers/prediction_provider.dart';
import '../providers/subscription_provider.dart';
import '../theme/app_colors.dart';
import '../widgets/skeleton_loader.dart';
import '../widgets/empty_state.dart';
import '../widgets/member_onboarding_card.dart';
import '../widgets/member_hero_card.dart';
import '../widgets/member_mini_stats_row.dart';
import '../widgets/member_ai_compact_card.dart';
import '../utils/member_session_launcher.dart';
import 'sessions_history_screen.dart';
import '../services/cache_service.dart';
import '../services/workout_plan_prefs.dart';
import '../providers/member_notifications_provider.dart';

class DashboardScreen extends ConsumerWidget {
  final int memberId;
  const DashboardScreen({super.key, required this.memberId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final memberAsync = ref.watch(memberProvider(memberId));
    final recentSessionsAsync = ref.watch(recentSessionsProvider(memberId));

    if (memberAsync.isLoading && !memberAsync.hasValue) {
      return const DashboardSkeleton();
    }

    if (memberAsync.hasError) {
      return _buildErrorScreen(context, ref);
    }

    final recentSessions = recentSessionsAsync.valueOrNull ?? [];
    final sessionsLoading =
        recentSessionsAsync.isLoading && !recentSessionsAsync.hasValue;

    return RefreshIndicator(
      onRefresh: () => _refreshData(ref),
      color: AppColors.primary,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          // ── Onboarding (auto-masqué si profil complet) ──
          MemberOnboardingCard(
            memberId: memberId,
            onStartSession: () => MemberSessionLauncher.showStartChooser(
              context,
              memberId: memberId,
              onSessionFinished: (saved) {
                if (saved == true) _refreshData(ref);
              },
            ),
          ),

          // ── 1. Hero card (salutation + plan du jour + CTA) ──
          MemberHeroCard(
            memberId: memberId,
            onSessionFinished: () => _refreshData(ref),
          ),
          const SizedBox(height: 16),

          // ── 2. Mini-stats horizontales ──
          MemberMiniStatsRow(memberId: memberId),
          const SizedBox(height: 16),

          // ── 3. Analyse IA compacte ──
          MemberAiCompactCard(memberId: memberId),
          const SizedBox(height: 20),

          // ── 4. Dernières séances ──
          if (sessionsLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: CircularProgressIndicator(
                  color: AppColors.primary,
                  strokeWidth: 2,
                ),
              ),
            )
          else
            _buildRecentSessionsSection(context, ref, recentSessions),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // DERNIÈRES SÉANCES
  // ═══════════════════════════════════════════════════════════════

  Widget _buildRecentSessionsSection(
    BuildContext context,
    WidgetRef ref,
    List<dynamic> sessions,
  ) {
    final visible = sessions.take(3).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Expanded(
              child: Text(
                'Dernières séances',
                style: TextStyle(
                  color: AppColors.text,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (sessions.isNotEmpty)
              TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => SessionsHistoryScreen(memberId: memberId),
                  ),
                ),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Voir tout', style: TextStyle(fontSize: 13)),
                    SizedBox(width: 2),
                    Icon(Icons.arrow_forward_rounded, size: 14),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (visible.isEmpty)
          _buildEmptySessions(context, ref)
        else
          ...visible.map(
            (session) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _buildSessionCard(session as Map<String, dynamic>),
            ),
          ),
      ],
    );
  }

  Widget _buildSessionCard(Map<String, dynamic> session) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppColors.radiusMd),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.primaryLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.fitness_center_rounded,
              color: AppColors.primary,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _formatDate(session['date']),
                  style: const TextStyle(
                    color: AppColors.text,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    _buildSessionStat(
                      '${session['duration']} min',
                      Icons.timer_outlined,
                    ),
                    const SizedBox(width: 10),
                    _buildSessionStat(
                      '${session['weightLifted']} kg',
                      Icons.scale_rounded,
                    ),
                    if (session['hasCardio'] == true) ...[
                      const SizedBox(width: 10),
                      _buildSessionStat('Cardio', Icons.favorite_rounded),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const Icon(
            Icons.chevron_right_rounded,
            color: AppColors.textSub,
            size: 20,
          ),
        ],
      ),
    );
  }

  Widget _buildSessionStat(String label, IconData icon) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: AppColors.textSub),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(color: AppColors.textSub, fontSize: 11),
        ),
      ],
    );
  }

  Widget _buildEmptySessions(BuildContext context, WidgetRef ref) {
    return EmptyState(
      icon: Icons.fitness_center_outlined,
      title: 'Aucune séance enregistrée',
      subtitle: 'Enregistrez votre première séance pour débloquer l\'analyse IA.',
      actionLabel: 'Commencer',
      accentColor: AppColors.primary,
      onAction: () => MemberSessionLauncher.showStartChooser(
        context,
        memberId: memberId,
        onSessionFinished: (saved) {
          if (saved == true) _refreshData(ref);
        },
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // ERROR SCREEN
  // ═══════════════════════════════════════════════════════════════

  Widget _buildErrorScreen(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: AppColors.redLight,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: const Icon(
                  Icons.error_outline_rounded,
                  size: 42,
                  color: AppColors.red,
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Impossible de charger les données',
                style: TextStyle(
                  color: AppColors.text,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Vérifiez votre connexion et réessayez',
                style: TextStyle(color: AppColors.textSub, fontSize: 14),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: () => _refreshData(ref),
                icon: const Icon(Icons.refresh_rounded, color: Colors.white),
                label: const Text('Réessayer'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // HELPERS
  // ═══════════════════════════════════════════════════════════════

  Future<void> _refreshData(WidgetRef ref) async {
    await CacheService().invalidateMember(memberId);
    ref.invalidate(memberProvider(memberId));
    ref.invalidate(sessionsProvider(memberId));
    ref.invalidate(recentSessionsProvider(memberId));
    ref.invalidate(lastPredictionProvider(memberId));
    ref.invalidate(activeSubscriptionProvider(memberId));
    ref.invalidate(memberNotificationsProvider(memberId));
    await WorkoutPlanPrefs.syncFromServer(memberId);
  }

  String _formatDate(String? dateStr) {
    if (dateStr == null) return '';
    try {
      final date = DateTime.parse(dateStr);
      const months = [
        'janv.', 'févr.', 'mars', 'avril', 'mai', 'juin',
        'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.',
      ];
      return '${date.day} ${months[date.month - 1]}';
    } catch (_) {
      return dateStr;
    }
  }
}
