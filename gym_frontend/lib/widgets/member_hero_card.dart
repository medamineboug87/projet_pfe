import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/member_provider.dart';
import '../providers/session_provider.dart';
import '../providers/subscription_provider.dart';
import '../services/workout_plan_prefs.dart';
import '../theme/app_colors.dart';
import '../utils/member_session_launcher.dart';
import '../utils/session_date_helper.dart';
import '../utils/subscription_status.dart';
import '../screens/workout_plan_screen.dart';
import '../screens/subscription_screen.dart';
import '../data/workout_plan_data.dart';

/// Carte d'accueil unifiée :
/// - Salutation membre + jour
/// - Pastille abonnement
/// - Plan d'entraînement du jour (ou bouton "adopter un plan")
/// - CTA principal "Commencer la séance" (ou variante repos)
class MemberHeroCard extends ConsumerStatefulWidget {
  final int memberId;
  final VoidCallback? onSessionFinished;

  const MemberHeroCard({
    super.key,
    required this.memberId,
    this.onSessionFinished,
  });

  @override
  ConsumerState<MemberHeroCard> createState() => _MemberHeroCardState();
}

class _MemberHeroCardState extends ConsumerState<MemberHeroCard> {
  TodayPlanSuggestion? _plan;
  TodayPlanSuggestion? _nextPlan;
  bool _planLoading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadHeroState());
  }

  Future<void> _loadHeroState() async {
    final plan = await WorkoutPlanPrefs.getTodaySuggestion(
      memberId: widget.memberId,
    );
    final sessions =
        ref.read(sessionsProvider(widget.memberId)).valueOrNull ?? [];
    final doneToday = SessionDateHelper.hasSessionToday(sessions);
    TodayPlanSuggestion? next;
    if (doneToday && plan != null) {
      next = await WorkoutPlanPrefs.getNextTrainingSuggestion(
        memberId: widget.memberId,
      );
    }
    if (mounted) {
      setState(() {
        _plan = plan;
        _nextPlan = next;
        _planLoading = false;
      });
    }
  }

  Future<void> _startSession({bool allowOnRestDay = false}) async {
    await MemberSessionLauncher.showStartChooser(
      context,
      memberId: widget.memberId,
      allowOnRestDay: allowOnRestDay,
      onSessionFinished: (saved) {
        if (saved == true) {
          widget.onSessionFinished?.call();
          _loadHeroState();
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(sessionsProvider(widget.memberId), (prev, next) {
      if (next.hasValue && mounted) _loadHeroState();
    });

    final memberAsync = ref.watch(memberProvider(widget.memberId));
    final subAsync = ref.watch(activeSubscriptionProvider(widget.memberId));
    final sessions =
        ref.watch(sessionsProvider(widget.memberId)).valueOrNull ?? [];
    final sessionDoneToday = SessionDateHelper.hasSessionToday(sessions);

    final member = memberAsync.valueOrNull;
    final firstName = (member?['fullName'] as String?)?.split(' ').first ?? 'Membre';

    final subData = subAsync.valueOrNull;
    final subType = subData?['subscription']?['type']?.toString();
    final isExpiring = subData?['isExpiring'] == true;
    final daysRemaining = (subData?['daysRemaining'] as num?)?.toInt() ?? 0;

    final isRest = _plan?.isRestDay == true;
    final greetingColors = isRest
        ? const [AppColors.orange, Color(0xFFE65100)]
        : const [AppColors.primary, AppColors.primaryDark];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: greetingColors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppColors.radiusLg),
        boxShadow: [
          BoxShadow(
            color: greetingColors.first.withValues(alpha: 0.28),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeaderRow(subType, isExpiring),
          const SizedBox(height: 14),
          Text(
            'Bonjour $firstName 👋',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            _greetingSubtitle(),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.85),
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 16),
          _buildPlanInset(sessionDoneToday),
          const SizedBox(height: 12),
          _buildPrimaryCta(sessionDoneToday),
          if (isExpiring && daysRemaining > 0) ...[
            const SizedBox(height: 10),
            _buildExpiringBanner(daysRemaining),
          ],
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────
  // SUB-WIDGETS
  // ─────────────────────────────────────────────

  Widget _buildHeaderRow(String? subType, bool isExpiring) {
    return Row(
      children: [
        const Icon(Icons.wb_sunny_rounded, color: Colors.white, size: 24),
        const Spacer(),
        if (subType != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isExpiring
                      ? Icons.warning_amber_rounded
                      : Icons.check_circle_rounded,
                  color: Colors.white,
                  size: 13,
                ),
                const SizedBox(width: 5),
                Text(
                  subType,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildPlanInset(bool sessionDoneToday) {
    if (_planLoading) {
      return _restingInset(
        icon: Icons.hourglass_top_rounded,
        title: 'Chargement…',
        subtitle: 'Vérification de votre programme',
      );
    }

    if (_plan == null) {
      if (sessionDoneToday) {
        return _completedTodayInset(
          subtitle: 'Revenez demain ou enregistrez une autre séance',
        );
      }
      return _NoPlanInset(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const WorkoutPlanScreen()),
        ),
      );
    }

    if (sessionDoneToday) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _completedTodayInset(
            subtitle: _plan!.isRestDay
                ? 'Entraînement enregistré malgré le repos planifié'
                : 'Programme du jour respecté',
          ),
          if (_nextPlan != null) ...[
            const SizedBox(height: 8),
            _nextSessionInset(_nextPlan!),
          ],
        ],
      );
    }

    if (_plan!.isRestDay) {
      return _restingInset(
        icon: Icons.nightlight_round,
        title: 'Jour de repos planifié',
        subtitle: 'Selon votre programme — étirements ou marche légère',
      );
    }

    final muscles = _plan!.muscles.isEmpty
        ? WorkoutPlanStatus.sessionTypeLabel(_plan!.sessionType)
        : _plan!.muscles.join(' · ');

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.fitness_center_rounded,
              color: Colors.white,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'AUJOURD\'HUI · ${_plan!.dayLabel}',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.75),
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  muscles,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _completedTodayInset({required String subtitle}) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.28),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.check_circle_rounded,
              color: Colors.white,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Séance du jour terminée',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.88),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _nextSessionInset(TodayPlanSuggestion next) {
    final dayPrefix = _upcomingDayPrefix(next.dayLabel);
    final muscles = next.muscles.isEmpty
        ? WorkoutPlanStatus.sessionTypeLabel(next.sessionType)
        : next.muscles.join(' · ');

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.event_available_rounded,
              color: Colors.white,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'PROCHAINE · $dayPrefix',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.72),
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  muscles,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _upcomingDayPrefix(String dayLabel) {
    for (var offset = 1; offset <= 7; offset++) {
      if (WorkoutPlanData.dayAtOffset(offset) == dayLabel) {
        if (offset == 1) return 'Demain · $dayLabel';
        return dayLabel;
      }
    }
    return dayLabel;
  }

  Widget _restingInset({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrimaryCta(bool sessionDoneToday) {
    if (sessionDoneToday) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.check_circle_rounded, color: AppColors.primary, size: 22),
                SizedBox(width: 8),
                Text(
                  'Séance du jour terminée ✓',
                  style: TextStyle(
                    color: AppColors.primaryDark,
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.2,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () => _startSession(allowOnRestDay: true),
            icon: Icon(
              Icons.add_circle_outline_rounded,
              color: Colors.white.withValues(alpha: 0.95),
              size: 18,
            ),
            label: Text(
              'Ajouter une autre séance',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.95),
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
        ],
      );
    }

    final isRest = _plan?.isRestDay == true;
    final label = isRest ? 'S\'ENTRAÎNER QUAND MÊME' : 'COMMENCER LA SÉANCE';

    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: () => _startSession(allowOnRestDay: isRest),
        icon: const Icon(Icons.play_arrow_rounded, size: 24),
        label: Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.4,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: isRest ? AppColors.orange : AppColors.primaryDark,
          padding: const EdgeInsets.symmetric(vertical: 15),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          elevation: 0,
        ),
      ),
    );
  }

  Widget _buildExpiringBanner(int daysRemaining) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => SubscriptionScreen(memberId: widget.memberId),
          ),
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.hourglass_empty_rounded,
                color: Colors.white,
                size: 16,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Abonnement expire dans $daysRemaining j',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Icon(Icons.chevron_right, color: Colors.white70, size: 18),
            ],
          ),
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────
  // HELPERS
  // ─────────────────────────────────────────────

  String _greetingSubtitle() {
    const days = [
      'Bon lundi !',
      'Bon mardi !',
      'Bon mercredi !',
      'Bon jeudi !',
      'Bon vendredi !',
      'Bon samedi !',
      'Bon dimanche !',
    ];
    return days[DateTime.now().weekday - 1];
  }
}

// ─────────────────────────────────────────────
// SOUS-WIDGET : carte "pas de plan"
// ─────────────────────────────────────────────

class _NoPlanInset extends StatelessWidget {
  final VoidCallback onTap;
  const _NoPlanInset({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.add_circle_outline_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Aucun plan actif',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Choisir un programme d\'entraînement',
                      style: TextStyle(color: Colors.white70, fontSize: 11),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: Colors.white70, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}
