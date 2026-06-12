import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/workout_plan_prefs.dart';
import '../services/workout_plan_service.dart';
import '../providers/auth_provider.dart';
import '../providers/session_provider.dart';
import '../utils/subscription_status.dart';
import '../widgets/index.dart';

// ─── Design tokens light ───
const Color _kGreen = Color(0xFF00897B);
const Color _kGreenDark = Color(0xFF00695C);
const Color _kOrange = Color(0xFFF57C00);
const Color _kRed = Color(0xFFE53935);
const Color _kText = Color(0xFF1A2340);

class WorkoutPlanScreen extends ConsumerStatefulWidget {
  const WorkoutPlanScreen({super.key});

  @override
  ConsumerState<WorkoutPlanScreen> createState() => _WorkoutPlanScreenState();
}

class _WorkoutPlanScreenState extends ConsumerState<WorkoutPlanScreen> {
  String? _selectedPlan;
  bool _showDetails = false;
  List<Map<String, dynamic>> _plans = [];
  bool _loadingPlans = true;
  Map<String, dynamic>? _currentAssignment;
  List<Map<String, dynamic>> _pendingProposals = [];

  @override
  void initState() {
    super.initState();
    _loadCatalog();
  }

  Future<void> _loadCatalog() async {
    final templates = await WorkoutPlanService.fetchTemplates(forceRefresh: true);
    final memberId = await ref.read(memberIdProvider.future);
    final assignment = await WorkoutPlanService.fetchAssignment(memberId);
    final proposals = await WorkoutPlanService.fetchPendingProposals(memberId);
    if (mounted) {
      setState(() {
        _plans = templates;
        _currentAssignment = assignment;
        _pendingProposals = proposals;
        _loadingPlans = false;
      });
    }
  }

  Future<void> _respondProposal(int proposalId, bool accept) async {
    final memberId = await ref.read(memberIdProvider.future);
    final ok = await WorkoutPlanService.respondToProposal(
      memberId: memberId,
      proposalId: proposalId,
      accept: accept,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? (accept ? 'Plan accepté' : 'Proposition refusée')
              : 'Erreur — réessayez',
        ),
      ),
    );
    if (ok) _loadCatalog();
  }

  String _planDisplayName(Map<String, dynamic> plan) =>
      plan['displayName']?.toString() ?? plan['name']?.toString() ?? '';

  String _planKey(Map<String, dynamic> plan) =>
      plan['planKey']?.toString() ?? _planDisplayName(plan);

  String _getRecommendedPlan(int sessionsThisWeek) {
    if (sessionsThisWeek < 3) return 'Upper/Lower';
    if (sessionsThisWeek <= 5) return 'Push/Pull/Legs';
    return '4-Day Split';
  }

  Future<void> _adoptPlan(Map<String, dynamic> plan) async {
    final memberId = await ref.read(memberIdProvider.future);
    final ok = await WorkoutPlanPrefs.setAdoptedPlan(
      _planKey(plan),
      memberId: memberId,
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? 'Plan enregistré sur votre compte'
                : 'Erreur — vérifiez la connexion au serveur',
          ),
        ),
      );
      if (ok) _loadCatalog();
    }
  }

  @override
  Widget build(BuildContext context) {
    final memberIdAsync = ref.watch(memberIdProvider);
    final sessionsAsync = memberIdAsync.maybeWhen(
      data: (memberId) => ref.watch(sessionsProvider(memberId)),
      orElse: () => null,
    );

    int sessionsThisWeek = 0;
    if (sessionsAsync?.hasValue == true) {
      final now = DateTime.now();
      final weekAgo = now.subtract(const Duration(days: 7));
      sessionsThisWeek = sessionsAsync!.value!.where((session) {
        final sessionDate =
            DateTime.tryParse(session['date'] ?? '') ?? DateTime.now();
        return sessionDate.isAfter(weekAgo);
      }).length;
    }

    final recommendedPlan = _getRecommendedPlan(sessionsThisWeek);

    if (_loadingPlans) {
      return Scaffold(
        backgroundColor: const Color(0xFFF4F6FA),
        appBar: AppBar(
          title: const Text('Plans d\'entraînement'),
          backgroundColor: const Color(0xFFEEF1F8),
          actions: [
            AppRefreshButton(onPressed: _loadCatalog),
          ],
        ),
        body: const Center(child: CircularProgressIndicator(color: _kGreen)),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FA),
      appBar: AppBar(
        title: const Text('Plans d\'entraînement'),
        backgroundColor: const Color(0xFFEEF1F8),
        actions: [
          AppRefreshButton(onPressed: _loadCatalog),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadCatalog,
          color: _kGreen,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_pendingProposals.isNotEmpty) ...[
                  const Text(
                    'Propositions de votre coach',
                    style: TextStyle(
                      color: _kText,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ..._pendingProposals.map(_buildProposalCard),
                  const SizedBox(height: 20),
                ],
                if (_currentAssignment != null)
                  CustomCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _currentAssignment!['source'] == 'COACH'
                              ? 'Plan assigné par votre coach'
                              : _currentAssignment!['planType'] == 'CUSTOM'
                              ? 'Plan personnalisé actif'
                              : 'Votre plan actuel',
                          style: const TextStyle(
                            color: _kGreen,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _currentAssignment!['displayName']?.toString() ?? '',
                          style: const TextStyle(
                            color: _kText,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (_currentAssignment!['coachNotes'] != null &&
                            _currentAssignment!['coachNotes']
                                .toString()
                                .isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            _currentAssignment!['coachNotes'].toString(),
                            style: const TextStyle(
                              color: _kText,
                              fontSize: 13,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                if (_currentAssignment != null) const SizedBox(height: 16),
              CustomCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Recommandation personnalisée',
                      style: TextStyle(
                        color: _kText,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Basé sur vos $sessionsThisWeek séances cette semaine, nous vous recommandons le Plan $recommendedPlan',
                      style: const TextStyle(color: _kText),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Catalogue — plans standards',
                style: TextStyle(
                  color: _kText,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Choisissez librement un plan de la salle (acceptation immédiate).',
                style: TextStyle(color: _kText, fontSize: 13),
              ),
              const SizedBox(height: 12),
              ..._plans.map(
                (plan) => _buildPlanCard(
                  plan,
                  recommendedPlan == _planDisplayName(plan),
                ),
              ),
            ],
          ),
        ),
        ),
      ),
    );
  }

  Widget _buildProposalCard(Map<String, dynamic> proposal) {
    final id = (proposal['proposalId'] as num).toInt();
    final isCustom = proposal['planType'] == 'CUSTOM';
    final name = proposal['displayName']?.toString() ?? 'Plan';

    return CustomCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  name,
                  style: const TextStyle(
                    color: _kText,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: isCustom ? _kOrange.withValues(alpha: 0.2) : _kGreen.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  isCustom ? 'Personnalisé' : 'Standard',
                  style: TextStyle(
                    color: isCustom ? _kOrange : _kGreenDark,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (proposal['coachNotes'] != null &&
              proposal['coachNotes'].toString().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              proposal['coachNotes'].toString(),
              style: const TextStyle(
                color: _kText,
                fontSize: 13,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _respondProposal(id, false),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _kRed,
                    side: const BorderSide(color: _kRed),
                  ),
                  child: const Text('Refuser'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  onPressed: () => _respondProposal(id, true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _kGreen,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Accepter'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPlanCard(Map<String, dynamic> plan, bool isRecommended) {
    final name = _planDisplayName(plan);
    final isSelected = _selectedPlan == name;
    final isExpanded = isSelected && _showDetails;

    return CustomCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          name,
                          style: const TextStyle(
                            color: _kText,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (isRecommended) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: _kGreen,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Text(
                              'Recommandé',
                              style: TextStyle(
                                color: Colors.black,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: plan['level'] == 'Avancé'
                            ? _kRed
                            : plan['level'] == 'Intermédiaire'
                            ? _kOrange
                            : _kGreenDark,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        plan['level'],
                        style: const TextStyle(
                          color: _kText,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${plan['days']} jours/semaine',
                      style: const TextStyle(color: _kText),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      plan['description'],
                      style: const TextStyle(color: _kText, fontSize: 14),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () {
                  setState(() {
                    if (_selectedPlan == name) {
                      _showDetails = !_showDetails;
                    } else {
                      _selectedPlan = name;
                      _showDetails = true;
                    }
                  });
                },
                icon: Icon(
                  isExpanded ? Icons.expand_less : Icons.expand_more,
                  color: _kGreen,
                ),
              ),
            ],
          ),
          if (isExpanded) ...[
            const SizedBox(height: 16),
            const Text(
              'Programme hebdomadaire',
              style: TextStyle(
                color: _kText,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            _buildWeeklySchedule(plan['schedule']),
            const SizedBox(height: 16),
            Text(
              'Bénéfices: ${plan['benefits']}',
              style: const TextStyle(color: _kText, fontSize: 14),
            ),
            const SizedBox(height: 16),
            CustomButton(
              text: 'Choisir ce plan',
              onPressed: () => _adoptPlan(plan),
              iconPath: 'assets/icons/check.svg',
            ),
          ],
        ],
      ),
    );
  }

  // ✅ Correction: Widget statique sans animation inutile
  Widget _buildWeeklySchedule(Map<String, dynamic> schedule) {
    final days = [
      'Lundi',
      'Mardi',
      'Mercredi',
      'Jeudi',
      'Vendredi',
      'Samedi',
      'Dimanche',
    ];

    return Column(
      children: days.map((day) {
        final dayData = schedule[day];
        final isRest = dayData['type'] == 'REPOS';
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFEEF1F8),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isRest ? Colors.grey : _kGreen.withValues(alpha: 0.3),
            ),
          ),
          child: Row(
            children: [
              Text(
                day,
                style: const TextStyle(
                  color: _kText,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  isRest
                      ? '🔴 Repos'
                      : '🟢 ${WorkoutPlanStatus.sessionTypeLabel(dayData['type']?.toString())} — ${dayData['muscles']}',
                  style: TextStyle(color: isRest ? Colors.grey : _kText),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}
