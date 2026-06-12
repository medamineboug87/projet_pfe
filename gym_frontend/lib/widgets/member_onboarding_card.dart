import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/session_provider.dart';
import '../services/member_profile_service.dart';
import '../services/workout_plan_prefs.dart';
import '../theme/app_colors.dart';
import '../screens/unified_profile_screen.dart';
import '../screens/workout_plan_screen.dart';

class MemberOnboardingCard extends ConsumerStatefulWidget {
  final int memberId;
  final VoidCallback? onStartSession;

  const MemberOnboardingCard({
    super.key,
    required this.memberId,
    this.onStartSession,
  });

  @override
  ConsumerState<MemberOnboardingCard> createState() =>
      _MemberOnboardingCardState();
}

class _MemberOnboardingCardState extends ConsumerState<MemberOnboardingCard> {
  late Future<_OnboardingStatus> _statusFuture;

  @override
  void initState() {
    super.initState();
    _statusFuture = _loadStatus();
  }

  @override
  void didUpdateWidget(MemberOnboardingCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.memberId != widget.memberId) {
      _statusFuture = _loadStatus();
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_OnboardingStatus>(
      future: _statusFuture,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const SizedBox.shrink();
        }
        if (!snap.hasData || snap.data!.isComplete) return const SizedBox.shrink();

        final s = snap.data!;
        final done = [
          s.profileComplete,
          s.hasSession,
          s.hasPlan,
        ];
        final progress = done.where((x) => x).length / done.length;

        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.08),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.rocket_launch_rounded, color: AppColors.primary, size: 22),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Bienvenue — premiers pas',
                      style: TextStyle(
                        color: AppColors.text,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 6,
                  backgroundColor: AppColors.surface2,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 14),
              _step(
                context,
                done: s.profileComplete,
                title: 'Objectif & antécédents',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        UnifiedProfileScreen(memberId: widget.memberId),
                  ),
                ),
              ),
              _step(
                context,
                done: s.hasSession,
                title: 'Première séance',
                onTap: widget.onStartSession,
              ),
              _step(
                context,
                done: s.hasPlan,
                title: 'Choisir un plan (optionnel)',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const WorkoutPlanScreen()),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<_OnboardingStatus> _loadStatus() async {
    final profile =
        await MemberProfileService.isProfileComplete(widget.memberId);
    final sessions =
        await ref.read(sessionsProvider(widget.memberId).future);
    final plan = await WorkoutPlanPrefs.hasAdoptedPlan();
    return _OnboardingStatus(
      profileComplete: profile,
      hasSession: sessions.isNotEmpty,
      hasPlan: plan,
    );
  }

  Widget _step(
    BuildContext context, {
    required bool done,
    required String title,
    VoidCallback? onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: done ? null : onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              Icon(
                done ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
                color: done ? AppColors.primary : AppColors.textSub,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: done ? AppColors.textSub : AppColors.text,
                    fontWeight: done ? FontWeight.w500 : FontWeight.w600,
                    decoration: done ? TextDecoration.lineThrough : null,
                  ),
                ),
              ),
              if (!done)
                const Icon(Icons.chevron_right_rounded, color: AppColors.textSub, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class _OnboardingStatus {
  final bool profileComplete;
  final bool hasSession;
  final bool hasPlan;

  _OnboardingStatus({
    required this.profileComplete,
    required this.hasSession,
    required this.hasPlan,
  });

  bool get isComplete => profileComplete && hasSession;
}
